extends SceneTree

## Customization redesign: geometry, screen-space car reservation, focus, real
## pointer input, live statistics and guarded reset. Run with isolated user://.
var passed := 0
var failed := 0

func _init() -> void:
	call_deferred("_run")

func check(ok: bool, label: String, detail: String = "") -> void:
	if ok:
		passed += 1
		print("  [PASS] %s %s" % [label, detail])
	else:
		failed += 1
		push_error("  [FAIL] %s %s" % [label, detail])

func frames(count: int) -> void:
	for _i in range(count):
		await process_frame

func inside(inner: Rect2, outer: Rect2, tolerance: float = 1.5) -> bool:
	return inner.position.x >= outer.position.x - tolerance and inner.position.y >= outer.position.y - tolerance and inner.end.x <= outer.end.x + tolerance and inner.end.y <= outer.end.y + tolerance

func overlap(a: Rect2, b: Rect2) -> bool:
	return a.intersects(b)

## Conservative projected bounds from each visible mesh's eight AABB corners.
## This catches a car roof or bumper hidden under chrome, not just its centre.
func vehicle_screen_bounds(holder: Node3D, camera: Camera3D) -> Rect2:
	var stack: Array[Node] = [holder]
	var bounds := Rect2()
	var first := true
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		if node is MeshInstance3D:
			var mesh := node as MeshInstance3D
			if mesh.mesh != null and mesh.is_visible_in_tree():
				var aabb := mesh.get_aabb()
				for i in range(8):
					var local_corner := aabb.position + Vector3(aabb.size.x if i & 1 else 0.0, aabb.size.y if i & 2 else 0.0, aabb.size.z if i & 4 else 0.0)
					var screen_corner := camera.unproject_position(mesh.global_transform * local_corner)
					if first:
						bounds = Rect2(screen_corner, Vector2.ZERO)
						first = false
					else:
						bounds = bounds.expand(screen_corner)
		for child in node.get_children():
			stack.append(child)
	return bounds

func action(name: String) -> void:
	var e := InputEventAction.new()
	e.action = name
	e.pressed = true
	Input.parse_input_event(e)
	var release := InputEventAction.new()
	release.action = name
	release.pressed = false
	Input.parse_input_event(release)

func click_at(pos: Vector2) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = pos
	motion.global_position = pos
	Input.parse_input_event(motion)
	var down := InputEventMouseButton.new()
	down.position = pos
	down.global_position = pos
	down.button_index = MOUSE_BUTTON_LEFT
	down.pressed = true
	Input.parse_input_event(down)
	var up := InputEventMouseButton.new()
	up.position = pos
	up.global_position = pos
	up.button_index = MOUSE_BUTTON_LEFT
	up.pressed = false
	Input.parse_input_event(up)

func click_control(button: Button) -> void:
	# InputEventMouseButton positions are physical viewport coordinates; Controls
	# report logical canvas coordinates when stretch / UI scale is active.
	click_at(root.get_final_transform() * button.get_global_rect().get_center())

func check_button_text(button: Button, label: String) -> void:
	var text_w := button.get_theme_font("font").get_string_size(button.text, HORIZONTAL_ALIGNMENT_LEFT, -1, button.get_theme_font_size("font_size")).x
	var icon_w := float(button.icon.get_width()) if button.icon != null else 0.0
	var available := button.size.x - button.get_theme_stylebox("normal").get_minimum_size().x - icon_w - (4.0 if icon_w > 0.0 else 0.0)
	check(text_w <= available + 2.0, label, "text=%.1f available=%.1f" % [text_w, available])

func _run() -> void:
	print("=== CUSTOMIZATION WORKBENCH ===")
	SettingsManager.load_settings()
	var old_cfg: Dictionary = SettingsManager.vehicle_customizations.duplicate(true)
	var old_scale := SettingsManager.ui_scale
	var old_motion := SettingsManager.reduce_motion
	var old_vehicle := SettingsManager.selected_vehicle_index
	SettingsManager.ui_scale = 1.0
	SettingsManager.apply_ui_scale()
	SettingsManager.reduce_motion = true
	SettingsManager.reset_vehicle_customization(0, false)
	SettingsManager.set_selected_vehicle(0)
	root.size = Vector2i(1280, 720)
	await frames(3)
	var menu := (load("res://scenes/ui/main_menu.tscn") as PackedScene).instantiate() as MainMenu
	root.add_child(menu)
	await frames(8)
	var panel := menu.find_child("VehicleCustomizationPanel", true, false) as VehicleCustomizationPanel
	check(panel != null and not bool(panel.get("_built")) and panel.find_child("CustomizationWorkbench", true, false) == null, "closed_workbench_is_lazily_allocated")
	var garage_button := menu.find_child("GarageButton", true, false) as Button
	click_at(garage_button.get_global_rect().get_center())
	await frames(5)
	check(menu.is_garage_open(), "garage_opens_by_pointer")
	check(menu.find_child("GarageOpenCustomButton", true, false) == null, "vehicle_selection_has_no_customization_shortcut")
	check(menu.find_child("GarageTabs", true, false) == null, "coupled_garage_tab_strip_removed")
	var customize_button := menu.find_child("MainCustomButton", true, false) as Button
	menu.close_garage()
	await frames(5)
	click_at(customize_button.get_global_rect().get_center())
	await frames(5)
	check(panel.visible, "customization_opens_by_pointer")
	check(menu.get_customization_origin() == "menu", "customization_origin_is_main_menu")
	check(bool(panel.get("_built")) and panel.find_child("CustomizationWorkbench", true, false) != null, "workbench_allocates_on_first_open")
	var studio_header := menu.find_child("StudioTopNav", true, false) as Control
	var garage_header := menu.find_child("GarageTopNav", true, false) as Control
	check(studio_header.visible and not garage_header.visible, "custom_studio_has_distinct_header")
	var studio_back := menu.find_child("StudioBackButton", true, false) as Button
	click_at(studio_back.get_global_rect().get_center())
	await frames(4)
	check(not menu.is_garage_open() and not panel.visible, "studio_back_returns_to_origin_main_menu")
	click_at(customize_button.get_global_rect().get_center())
	await frames(4)
	check(panel.visible and studio_header.visible, "custom_studio_reopens_after_back")
	var preview := menu.find_child("CustomPreviewBadge", true, false) as Control
	var camera := menu.find_child("ShowroomCamera", true, false) as Camera3D
	var car := menu.find_child("ShowroomCar", true, false) as Node3D
	check(panel != null and panel.visible, "workbench_opens")
	check(VersionInfo.BUILD.begins_with("v") and VersionInfo.CODE >= 20, "version_present_and_android_code_not_decreased")
	check(root.gui_get_focus_owner() == panel.default_focus(), "mode_has_initial_keyboard_focus")
	check(preview != null and not preview.visible and (menu.get("_studio_subtitle") as Label).text.contains("ذخیره خودکار"), "vehicle_identity_in_header_without_overlay")
	var studio_brand := menu.find_child("StudioBrand", true, false) as Label
	check(studio_brand != null and studio_brand.text.contains(VersionInfo.BUILD), "studio_displays_current_version")
	panel.open_editor(0, 0)
	await frames(3)
	click_control(panel.find_child("PaintSwatch7", true, false) as Button)
	await frames(3)
	check(int(SettingsManager.get_vehicle_customization(0)["paint_index"]) == 7, "setup_modification_for_reset_geometry")

	# Exercise window aspect AND real content_scale_factor. canvas_items/expand
	# maps physical pixels to a different logical canvas; always assert on that canvas.
	var cases := [
		[Vector2i(1280, 720), 1.0], [Vector2i(960, 540), 1.0], [Vector2i(1558, 720), 1.0],
		[Vector2i(960, 720), 1.0], [Vector2i(844, 390), 1.0],
		[Vector2i(1280, 720), 1.2], [Vector2i(844, 390), 1.2],
		[Vector2i(1280, 720), 1.5], [Vector2i(844, 390), 1.5],
	]
	for test_case in cases:
		var res: Vector2i = test_case[0]
		var scale: float = test_case[1]
		SettingsManager.ui_scale = scale
		SettingsManager.apply_ui_scale()
		root.size = res
		await frames(3)
		var canvas := root.get_visible_rect().size
		var pixels_per_unit := float(root.size.y) / canvas.y
		menu.apply_layout(canvas)
		panel.select_sub_tab(0)
		await frames(4)
		var panel_rect := panel.get_global_rect()
		var full := Rect2(Vector2.ZERO, canvas)
		var suffix := "%dx%d_s%d" % [res.x, res.y, int(round(scale * 100))]
		check(inside(panel_rect, full), "panel_inside_" + suffix, "panel=%s canvas=%s" % [panel_rect, canvas])
		check(panel_rect.size.x >= canvas.x * 0.90 and panel_rect.position.y >= canvas.y * 0.42, "gallery_stage_reservation_" + suffix, str(panel_rect))
		check(not preview.visible, "no_obscuring_identity_plaque_" + suffix)
		var car_point := camera.unproject_position(car.global_position + Vector3(0, 0.85, 0))
		check(car_point.x >= 0.0 and car_point.x <= canvas.x and car_point.y >= 0.0 and car_point.y < panel_rect.position.y - 10.0, "car_center_above_studio_dock_" + suffix, "car=%s panel=%s" % [car_point, panel_rect])
		var mode := panel.find_child("CustomizationSubTabs", true, false) as Control
		var footer := panel.find_child("CustomizationFooter", true, false) as Control
		check(inside(mode.get_global_rect(), panel_rect) and inside(footer.get_global_rect(), panel_rect), "pinned_controls_inside_" + suffix)
		check(not overlap(mode.get_global_rect(), footer.get_global_rect()), "pinned_controls_do_not_overlap_" + suffix)
		var mode_button := (mode as SettingsPanel.Segmented).get_button(0)
		for mode_index in range(2):
			var mode_item := (mode as SettingsPanel.Segmented).get_button(mode_index)
			var mode_text_w := mode_item.get_theme_font("font").get_string_size(mode_item.text, HORIZONTAL_ALIGNMENT_LEFT, -1, mode_item.get_theme_font_size("font_size")).x
			var mode_icon_w := float(mode_item.icon.get_width()) if mode_item.icon != null else 0.0
			var mode_available := mode_item.size.x - mode_item.get_theme_stylebox("normal").get_minimum_size().x - mode_icon_w - 4.0
			check(mode_text_w <= mode_available + 2.0, "mode_text_fits_%d_%s" % [mode_index, suffix], "text=%.1f available=%.1f" % [mode_text_w, mode_available])
		var reset_button := panel.find_child("CustomResetButton", true, false) as Button
		check(minf(mode_button.size.x, mode_button.size.y) * pixels_per_unit >= 43.9, "mode_rendered_target_" + suffix, str(mode_button.size * pixels_per_unit))
		check(minf(reset_button.size.x, reset_button.size.y) * pixels_per_unit >= 43.9, "reset_rendered_target_" + suffix, str(reset_button.size * pixels_per_unit))
		check(minf(studio_back.size.x, studio_back.size.y) * pixels_per_unit >= 43.9 and inside(studio_back.get_global_rect(), full), "studio_back_rendered_target_" + suffix, str(studio_back.size * pixels_per_unit))
		check_button_text(studio_back, "studio_back_text_fits_" + suffix)
		check_button_text(reset_button, "reset_text_fits_" + suffix)
		check(mode_button.get_theme_font_size("font_size") * pixels_per_unit >= 13.9, "mode_font_rendered_readable_" + suffix, str(mode_button.get_theme_font_size("font_size") * pixels_per_unit))
		# At each actual pixel scale, the reset expands into its own guarded row.
		click_control(reset_button)
		await frames(2)
		var confirm_row := panel.find_child("ResetConfirmation", true, false) as Control
		var cancel_reset := panel.find_child("CustomResetCancel", true, false) as Button
		var confirm_reset := panel.find_child("CustomResetConfirm", true, false) as Button
		check(confirm_row.visible and not mode.visible, "reset_confirmation_pointer_opens_" + suffix)
		check(inside(cancel_reset.get_global_rect(), panel_rect) and inside(confirm_reset.get_global_rect(), panel_rect) and not overlap(cancel_reset.get_global_rect(), confirm_reset.get_global_rect()), "reset_choices_inside_and_distinct_" + suffix)
		check(minf(cancel_reset.size.x, cancel_reset.size.y) * pixels_per_unit >= 43.9 and minf(confirm_reset.size.x, confirm_reset.size.y) * pixels_per_unit >= 43.9, "reset_confirmation_rendered_targets_" + suffix)
		check_button_text(cancel_reset, "reset_cancel_text_fits_" + suffix)
		check_button_text(confirm_reset, "reset_confirm_text_fits_" + suffix)
		click_control(cancel_reset)
		await frames(2)
		check(not confirm_row.visible and int(SettingsManager.get_vehicle_customization(0)["paint_index"]) == 7, "reset_cancel_pointer_preserves_" + suffix)
		for category in range(4):
			panel.select_sub_tab(0)
			await frames(2)
			var nav := panel.find_child("AppearanceCategoryTabs", true, false) as SettingsPanel.Segmented
			var category_button := nav.get_button(category)
			category_button.grab_focus()
			action("ui_accept")
			await frames(2)
			var card: Control = panel.get("_visual_views")[category]
			check(card.is_visible_in_tree() and inside(card.get_global_rect(), panel_rect) and card.size.y >= 65.0, "visual_editor_%d_fits_%s" % [category, suffix], str(card.get_global_rect()))
			check(not nav.is_visible_in_tree(), "gallery_replaced_by_visual_editor_%d_%s" % [category, suffix])
			var editor_focus := root.gui_get_focus_owner()
			check(editor_focus != null and card.is_ancestor_of(editor_focus), "visual_keyboard_enters_editor_%d_%s" % [category, suffix])
			action("ui_up")
			await frames(1)
			check(root.gui_get_focus_owner() == panel.find_child("StudioCardsBackButton", true, false), "visual_keyboard_reaches_back_%d_%s" % [category, suffix])
			action("ui_accept")
			await frames(1)
			check(bool(panel.get("_is_gallery")) and root.gui_get_focus_owner() == category_button, "visual_back_restores_same_card_%d_%s" % [category, suffix])
			panel.open_editor(0, category)
			await frames(2)
			var visible_segments: Array = []
			if category == 1:
				visible_segments = ["FinishSegmented", "TintSegmented"]
			elif category == 3:
				visible_segments = ["RideHeightSegmented"]
			for seg_name in visible_segments:
				var choice_seg := panel.find_child(seg_name, true, false) as SettingsPanel.Segmented
				for choice in choice_seg._buttons:
					check_button_text(choice, "choice_text_fits_%s_%s_%s" % [seg_name, choice.name, suffix])
					check(minf(choice.size.x, choice.size.y) * pixels_per_unit >= 43.9, "choice_rendered_target_%s_%s_%s" % [seg_name, choice.name, suffix])
			var scroll := card.find_child(str(card.name) + "Scroll", true, false) as ScrollContainer
			var target: Button
			match category:
				0: target = panel.find_child("PaintSwatch11", true, false) as Button
				1: target = (panel.find_child("TintSegmented", true, false) as SettingsPanel.Segmented).get_button(4)
				2: target = panel.find_child("RimSwatch7", true, false) as Button
				3: target = (panel.find_child("RideHeightSegmented", true, false) as SettingsPanel.Segmented).get_button(3)
			scroll.ensure_control_visible(target)
			await frames(2)
			check(scroll.follow_focus and scroll.get_global_rect().has_point(target.get_global_rect().get_center()), "visual_last_choice_reachable_%d_%s" % [category, suffix])
			check(target.size.x >= 44.0 and target.size.y >= 42.0, "visual_last_choice_touch_%d_%s" % [category, suffix], str(target.size))
			check(minf(target.size.x, target.size.y) * pixels_per_unit >= 43.9, "visual_rendered_target_%d_%s" % [category, suffix], str(target.size * pixels_per_unit))
			for b in (nav as SettingsPanel.Segmented)._buttons:
				check(b.size.x >= 44.0 and b.size.y >= 42.0, "visual_nav_touch_%d_%s_%s" % [category, suffix, b.name], str(b.size))
				var text_width := b.get_theme_font("font").get_string_size(b.text, HORIZONTAL_ALIGNMENT_LEFT, -1, b.get_theme_font_size("font_size")).x
				var available_width := b.size.x - b.get_theme_stylebox("normal").get_minimum_size().x
				check(text_width <= available_width + 2.0, "visual_nav_text_fits_%d_%s_%s" % [category, suffix, b.name], "text=%.1f available=%.1f" % [text_width, available_width])
		for category in range(4):
			panel.select_sub_tab(1)
			await frames(2)
			var tuning_nav := panel.find_child("TuningCategoryTabs", true, false) as SettingsPanel.Segmented
			var tuning_category := tuning_nav.get_button(category)
			check_button_text(tuning_category, "tuning_nav_text_fits_%d_%s" % [category, suffix])
			check(minf(tuning_category.size.x, tuning_category.size.y) * pixels_per_unit >= 43.9, "tuning_nav_rendered_target_%d_%s" % [category, suffix])
			tuning_category.grab_focus()
			action("ui_accept")
			await frames(2)
			var card: Control = panel.get("_tuning_views")[category]
			check(card.is_visible_in_tree() and inside(card.get_global_rect(), panel_rect) and card.size.y >= 65.0, "tuning_editor_%d_fits_%s" % [category, suffix], str(card.get_global_rect()))
			check(not tuning_nav.is_visible_in_tree(), "gallery_replaced_by_tuning_editor_%d_%s" % [category, suffix])
			var editor_focus := root.gui_get_focus_owner()
			check(editor_focus != null and card.is_ancestor_of(editor_focus), "tuning_keyboard_enters_editor_%d_%s" % [category, suffix])
			action("ui_up")
			await frames(1)
			check(root.gui_get_focus_owner() == panel.find_child("StudioCardsBackButton", true, false), "tuning_keyboard_reaches_back_%d_%s" % [category, suffix])
			action("ui_accept")
			await frames(1)
			check(bool(panel.get("_is_gallery")) and root.gui_get_focus_owner() == tuning_category, "tuning_back_restores_same_card_%d_%s" % [category, suffix])
			panel.open_editor(1, category)
			await frames(2)
			var seg_names := ["EngineTuneSegmented", "BrakeTuneSegmented", "SuspensionTuneSegmented", "GripTuneSegmented"]
			var seg := panel.find_child(seg_names[category], true, false) as SettingsPanel.Segmented
			for choice in seg._buttons:
				check_button_text(choice, "choice_text_fits_%s_%s_%s" % [seg_names[category], choice.name, suffix])
				check(minf(choice.size.x, choice.size.y) * pixels_per_unit >= 43.9, "choice_rendered_target_%s_%s_%s" % [seg_names[category], choice.name, suffix])
			var target := seg.get_button(seg.item_count - 1)
			var scroll := card.find_child(str(card.name) + "Scroll", true, false) as ScrollContainer
			scroll.ensure_control_visible(target)
			await frames(2)
			check(scroll.follow_focus and scroll.get_global_rect().has_point(target.get_global_rect().get_center()), "tuning_last_choice_reachable_%d_%s" % [category, suffix])
			check(target.size.x >= 44.0 and target.size.y >= 42.0, "tuning_last_choice_touch_%d_%s" % [category, suffix], str(target.size))
			check(minf(target.size.x, target.size.y) * pixels_per_unit >= 43.9, "tuning_rendered_target_%d_%s" % [category, suffix], str(target.size * pixels_per_unit))
		panel.select_sub_tab(0)
		panel.open_editor(0, 0)
		await frames(2)
		var paint_scroll := panel.find_child("AppearancePaintCardScroll", true, false) as ScrollContainer
		var first_swatch := panel.find_child("PaintSwatch0", true, false) as Button
		var last_swatch := panel.find_child("PaintSwatch11", true, false) as Button
		paint_scroll.ensure_control_visible(last_swatch)
		await frames(3)
		check(last_swatch.size.x >= 44.0 and last_swatch.size.y >= 44.0, "swatch_tappable_" + suffix, str(last_swatch.size))
		check(minf(last_swatch.size.x, last_swatch.size.y) * pixels_per_unit >= 43.9, "swatch_rendered_target_" + suffix, str(last_swatch.size * pixels_per_unit))
		var category_button := (panel.find_child("AppearanceCategoryTabs", true, false) as SettingsPanel.Segmented).get_button(0)
		check(category_button.size.y * pixels_per_unit >= 43.9, "nav_rendered_height_" + suffix, "%.1f px" % (category_button.size.y * pixels_per_unit))
		check(paint_scroll.get_global_rect().has_point(last_swatch.get_global_rect().get_center()), "last_swatch_scroll_reachable_" + suffix)
		paint_scroll.ensure_control_visible(first_swatch)
		await frames(3)
		check(paint_scroll.get_global_rect().has_point(first_swatch.get_global_rect().get_center()), "first_swatch_scroll_reachable_" + suffix)

	SettingsManager.ui_scale = 1.0
	SettingsManager.apply_ui_scale()
	root.size = Vector2i(1280, 720)
	await frames(3)
	menu.apply_layout(root.get_visible_rect().size)
	# Follow the real garage selection/tab routes and rebind every supported car.
	# No current catalog vehicle has unsupported rims; compare the disabled state
	# with the capability instead of pretending a disabled example exists.
	for vehicle_index in range(VehicleCatalog.get_count()):
		menu.set_garage_tab(0)
		await frames(1)
		(menu.find_child("VehicleThumb%d" % vehicle_index, true, false) as Button).pressed.emit()
		await frames(2)
		menu.set_garage_tab(1)
		await frames(2)
		var entry := VehicleCatalog.get_entry(vehicle_index)
		var label := panel.find_child("CustomizationVehicleName", true, false) as Label
		var rim_button := (panel.find_child("AppearanceCategoryTabs", true, false) as SettingsPanel.Segmented).get_button(2)
		check(SettingsManager.selected_vehicle_index == vehicle_index and label.text == str(entry["name_fa"]), "garage_rebind_vehicle_%d" % vehicle_index)
		check(rim_button.disabled == not VehicleCustomization.has_tunable_rims(str(entry["id"])), "rim_capability_matches_vehicle_%d" % vehicle_index)
		var projected := vehicle_screen_bounds(car, camera)
		check(inside(projected, Rect2(Vector2.ZERO, root.get_visible_rect().size)) and projected.end.y < panel.get_global_rect().position.y and projected.position.y >= studio_header.get_global_rect().end.y, "vehicle_mesh_above_dock_desktop_%d" % vehicle_index, str(projected))
	menu.set_garage_tab(0)
	(menu.find_child("VehicleThumb0", true, false) as Button).pressed.emit()
	await frames(3)
	menu.set_garage_tab(1)
	await frames(3)
	check(SettingsManager.selected_vehicle_index == 0, "garage_returns_to_original_vehicle")
	panel.select_sub_tab(0)
	await frames(4)
	var top := panel.default_focus()
	top.grab_focus()
	action("ui_down")
	await frames(3)
	var next_focus := root.gui_get_focus_owner()
	check(next_focus != null and panel.is_ancestor_of(next_focus) and next_focus != top, "keyboard_moves_into_workbench", str(next_focus.get_path()) if next_focus != null else "null")
	action("ui_accept")
	await frames(3)
	check(not bool(panel.get("_is_gallery")), "keyboard_opens_paint_card")
	var red := panel.find_child("PaintSwatch5", true, false) as K2StatefulButton
	click_at(red.get_global_rect().get_center())
	await frames(4)
	check(int(SettingsManager.get_vehicle_customization(0)["paint_index"]) == 5, "pointer_click_applies_red_paint")
	check(red.button_pressed and red.state == K2StatefulButton.State.PRESSED, "stateful_swatch_shows_selection")
	var live_model := VehicleCustomization._find_visual_model(menu.get_node("ShowroomCar"))
	check(live_model != null and live_model.body_paint_color.is_equal_approx(VehicleCustomization.PAINT_PRESETS[5]["color"] as Color), "pointer_paint_updates_3d_preview")
	var paint_name := panel.get("_paint_name_label") as Label
	check(paint_name.text == str(VehicleCustomization.PAINT_PRESETS[5]["name_fa"]), "selected_colour_has_text_not_just_colour")
	var reset := panel.find_child("CustomResetButton", true, false) as Button
	check(not reset.disabled, "reset_enabled_after_change")
	reset.pressed.emit()
	await frames(2)
	var confirm := panel.find_child("ResetConfirmation", true, false) as Control
	check(confirm.visible and int(SettingsManager.get_vehicle_customization(0)["paint_index"]) == 5, "reset_asks_before_destroying_changes")
	var cancel_event := InputEventAction.new()
	cancel_event.action = "ui_cancel"
	cancel_event.pressed = true
	menu._unhandled_input(cancel_event)
	await frames(2)
	check(menu.is_garage_open() and not confirm.visible and int(SettingsManager.get_vehicle_customization(0)["paint_index"]) == 5, "escape_cancels_confirmation_not_garage")
	reset.pressed.emit()
	await frames(1)
	(panel.find_child("CustomResetConfirm", true, false) as Button).pressed.emit()
	await frames(3)
	check(not VehicleCustomization.is_modified(SettingsManager.get_vehicle_customization(0)) and reset.disabled, "confirm_resets_this_car")

	# Click through each real editor, not just their signals, and check saved data.
	var appearance_nav := panel.find_child("AppearanceCategoryTabs", true, false) as SettingsPanel.Segmented
	var appearances := [
		[0, "PaintSwatch5", -1, "paint_index", 5],
		[1, "FinishSegmented", 2, "finish_index", 2],
		[1, "TintSegmented", 3, "tint_index", 3],
		[2, "RimSwatch4", -1, "rim_index", 4],
		[3, "RideHeightSegmented", 1, "ride_height_index", 1],
	]
	for spec in appearances:
		panel.select_sub_tab(0)
		await frames(2)
		click_control(appearance_nav.get_button(int(spec[0])))
		await frames(2)
		var choice: Button = panel.find_child(str(spec[1]), true, false) as Button if int(spec[2]) < 0 else (panel.find_child(str(spec[1]), true, false) as SettingsPanel.Segmented).get_button(int(spec[2]))
		click_control(choice)
		await frames(3)
		check(int(SettingsManager.get_vehicle_customization(0)[str(spec[3])]) == int(spec[4]), "pointer_changes_" + str(spec[3]))
	panel.show_category_gallery(false)
	await frames(2)
	click_control((panel.find_child("CustomizationSubTabs", true, false) as SettingsPanel.Segmented).get_button(1))
	await frames(2)
	var tuning_nav := panel.find_child("TuningCategoryTabs", true, false) as SettingsPanel.Segmented
	var tunings := [
		[0, "EngineTuneSegmented", "engine_level", 2],
		[1, "BrakeTuneSegmented", "brake_level", 2],
		[2, "SuspensionTuneSegmented", "suspension_level", 2],
		[3, "GripTuneSegmented", "grip_level", 2],
	]
	for spec in tunings:
		panel.select_sub_tab(1)
		await frames(2)
		click_control(tuning_nav.get_button(int(spec[0])))
		await frames(2)
		var seg := panel.find_child(str(spec[1]), true, false) as SettingsPanel.Segmented
		click_control(seg.get_button(int(spec[3])))
		await frames(3)
		check(int(SettingsManager.get_vehicle_customization(0)[str(spec[2])]) == int(spec[3]), "pointer_changes_" + str(spec[2]))
	var speed_display := panel.get("_speed_display") as K2IconValueDisplay
	var expected_speed := float(VehicleCatalog.get_entry(0)["top_speed_kmh"]) * float(VehicleCustomization.ENGINE_PRESETS[2]["speed_mult"])
	check(is_equal_approx(speed_display.get_value(), expected_speed), "icon_value_component_tracks_effective_speed", str(speed_display.get_value()))
	var force_bar := panel.find_child("MetricBar_force_mult", true, false) as ProgressBar
	check(is_equal_approx(force_bar.value, 1.20), "insight_matches_engine_preset", str(force_bar.value))
	check(speed_display.value_node.text.contains("km/h"), "value_display_formats_units")
	var speed_label := speed_display.value_node
	var speed_text_w := speed_label.get_theme_font("font").get_string_size(speed_label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, speed_label.get_theme_font_size("font_size")).x
	check(speed_label.size.x >= speed_text_w - 1.0, "live_speed_not_clipped", "text=%.1f available=%.1f" % [speed_text_w, speed_label.size.x])
	var force_display := panel.get("_force_display") as K2IconValueDisplay
	var force_label := force_display.value_node
	var force_text_w := force_label.get_theme_font("font").get_string_size(force_label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, force_label.get_theme_font_size("font_size")).x
	check(force_label.size.x >= force_text_w - 1.0, "live_force_not_clipped", "text=%.1f available=%.1f" % [force_text_w, force_label.size.x])

	# Another vehicle gets its own saved edit; confirming its reset must leave
	# the first vehicle's appearance and tuning untouched.
	SettingsManager.reset_vehicle_customization(1, false)
	menu.set_garage_tab(0)
	await frames(2)
	(menu.find_child("VehicleThumb1", true, false) as Button).pressed.emit()
	await frames(2)
	menu.set_garage_tab(1)
	panel.select_sub_tab(0)
	panel.open_editor(0, 0)
	await frames(3)
	click_control(panel.find_child("PaintSwatch7", true, false) as Button)
	await frames(3)
	check(int(SettingsManager.get_vehicle_customization(1)["paint_index"]) == 7 and int(SettingsManager.get_vehicle_customization(0)["paint_index"]) == 5, "pointer_edits_are_independent_per_car")
	click_control(panel.find_child("CustomResetButton", true, false) as Button)
	await frames(2)
	click_control(panel.find_child("CustomResetConfirm", true, false) as Button)
	await frames(3)
	check(not VehicleCustomization.is_modified(SettingsManager.get_vehicle_customization(1)) and int(SettingsManager.get_vehicle_customization(0)["engine_level"]) == 2 and int(SettingsManager.get_vehicle_customization(0)["paint_index"]) == 5, "confirm_resets_only_selected_car")
	menu.set_garage_tab(0)
	await frames(2)
	(menu.find_child("VehicleThumb0", true, false) as Button).pressed.emit()
	await frames(2)
	menu.set_garage_tab(1)
	panel.select_sub_tab(0)
	panel.open_editor(0, 0)
	await frames(3)
	check((panel.find_child("PaintSwatch5", true, false) as Button).button_pressed, "returning_car_rebinds_saved_selection")

	# Pointer events use rendered coordinates on a small stretched viewport too.
	SettingsManager.ui_scale = 1.2
	SettingsManager.apply_ui_scale()
	root.size = Vector2i(844, 390)
	await frames(4)
	menu.apply_layout(root.get_visible_rect().size)
	await frames(4)
	click_control(panel.find_child("PaintSwatch9", true, false) as Button)
	await frames(3)
	check(int(SettingsManager.get_vehicle_customization(0)["paint_index"]) == 9, "phone_scaled_pointer_paint")
	panel.show_category_gallery(false)
	await frames(2)
	click_control((panel.find_child("CustomizationSubTabs", true, false) as SettingsPanel.Segmented).get_button(1))
	await frames(2)
	click_control((panel.find_child("TuningCategoryTabs", true, false) as SettingsPanel.Segmented).get_button(1))
	await frames(2)
	click_control((panel.find_child("BrakeTuneSegmented", true, false) as SettingsPanel.Segmented).get_button(1))
	await frames(3)
	check(int(SettingsManager.get_vehicle_customization(0)["brake_level"]) == 1, "phone_scaled_pointer_tuning")
	for vehicle_index in range(VehicleCatalog.get_count()):
		menu.set_garage_tab(0)
		await frames(1)
		(menu.find_child("VehicleThumb%d" % vehicle_index, true, false) as Button).pressed.emit()
		await frames(2)
		menu.set_garage_tab(1)
		await frames(2)
		var projected := vehicle_screen_bounds(car, camera)
		check(inside(projected, Rect2(Vector2.ZERO, root.get_visible_rect().size)) and projected.end.y < panel.get_global_rect().position.y and projected.position.y >= studio_header.get_global_rect().end.y, "vehicle_mesh_above_dock_phone_%d" % vehicle_index, str(projected))

	menu.queue_free()
	await frames(3)
	SettingsManager.vehicle_customizations = old_cfg
	SettingsManager.ui_scale = old_scale
	SettingsManager.reduce_motion = old_motion
	SettingsManager.set_selected_vehicle(old_vehicle)
	SettingsManager.apply_ui_scale()
	SettingsManager.save_settings()
	print("=== CUSTOMIZATION WORKBENCH SUMMARY: %d passed, %d failed ===" % [passed, failed])
	quit(1 if failed > 0 else 0)
