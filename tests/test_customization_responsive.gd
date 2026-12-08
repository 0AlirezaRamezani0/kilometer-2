extends SceneTree

## Responsive Studio regression: real logical->rendered geometry, all controls,
## vertical scrolling, explicit RTL focus, brand contrast and car framing.
## The windows below are simulations, not physical device/DPI/safe-area tests.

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

func press_action(name: String) -> void:
	var e := InputEventAction.new()
	e.action = name
	e.pressed = true
	Input.parse_input_event(e)
	var release := InputEventAction.new()
	release.action = name
	release.pressed = false
	Input.parse_input_event(release)

func click_control(button: BaseButton) -> void:
	var pos := root.get_final_transform() * button.get_global_rect().get_center()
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

func check_button(button: Button, px: float, label: String) -> void:
	var rendered := button.size * px
	check(rendered.x >= 43.9 and rendered.y >= 43.9, label + "_target", str(rendered))
	check(not button.accessibility_name.is_empty(), label + "_accessibility_name")
	if not button.text.is_empty():
		var size := button.get_theme_font_size("font_size")
		var font := button.get_theme_font("font")
		var text_width := font.get_string_size(button.text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
		# Account for the widest/ tallest *state* padding, the actual icon limit
		# and the theme's full icon/text separation. Previously the test used
		# only normal padding and a guessed 4px gap, missing clipped labels.
		var style_min := Vector2.ZERO
		for state in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
			var style_size := button.get_theme_stylebox(state).get_minimum_size()
			style_min.x = maxf(style_min.x, style_size.x)
			style_min.y = maxf(style_min.y, style_size.y)
		var icon_width := float(button.icon.get_width()) if button.icon != null else 0.0
		var icon_height := float(button.icon.get_height()) if button.icon != null else 0.0
		var icon_limit := button.get_theme_constant("icon_max_width")
		if icon_width > 0.0 and icon_limit > 0:
			icon_width = minf(icon_width, float(icon_limit))
		var separation := float(button.get_theme_constant("h_separation")) if icon_width > 0.0 else 0.0
		var needed_w := text_width + style_min.x + icon_width + separation
		var needed_h := maxf(font.get_height(size), icon_height) + style_min.y
		check(needed_w <= button.size.x + 1.0, label + "_text_icon_and_states_fit", "need=%.1f actual=%.1f" % [needed_w, button.size.x])
		check(needed_h <= button.size.y + 1.0, label + "_text_height_and_states_fit", "need=%.1f actual=%.1f" % [needed_h, button.size.y])
		check(size * px >= 13.9, label + "_text_px", "%.2f" % (size * px))

func check_label(label: Label, px: float, name: String, minimum_px: float = 11.9) -> void:
	if label == null or not label.is_visible_in_tree() or label.text.is_empty():
		return
	var size := label.get_theme_font_size("font_size")
	var font := label.get_theme_font("font")
	var width := font.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	check(width <= label.size.x + 1.5, name + "_text_unclipped", "text=%.1f available=%.1f" % [width, label.size.x])
	check(size * px >= minimum_px, name + "_text_px", "%.2f" % (size * px))

func lin(c: float) -> float:
	return c / 12.92 if c <= 0.04045 else pow((c + 0.055) / 1.055, 2.4)

func luminance(c: Color) -> float:
	return 0.2126 * lin(c.r) + 0.7152 * lin(c.g) + 0.0722 * lin(c.b)

func contrast(a: Color, b: Color) -> float:
	var la := luminance(a)
	var lb := luminance(b)
	return (maxf(la, lb) + 0.05) / (minf(la, lb) + 0.05)

func mesh_bounds(holder: Node3D, camera: Camera3D) -> Rect2:
	var stack: Array[Node] = [holder]
	var rect := Rect2()
	var first := true
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		if node is MeshInstance3D:
			var mesh := node as MeshInstance3D
			if mesh.mesh != null and mesh.is_visible_in_tree():
				var aabb := mesh.get_aabb()
				for i in range(8):
					var point := aabb.position + Vector3(aabb.size.x if i & 1 else 0.0, aabb.size.y if i & 2 else 0.0, aabb.size.z if i & 4 else 0.0)
					var screen := camera.unproject_position(mesh.global_transform * point)
					if first:
						rect = Rect2(screen, Vector2.ZERO)
						first = false
					else:
						rect = rect.expand(screen)
		for child in node.get_children():
			stack.append(child)
	return rect

func _run() -> void:
	print("=== CUSTOMIZATION RESPONSIVE STUDIO ===")
	SettingsManager.load_settings()
	var old_cfg: Dictionary = SettingsManager.vehicle_customizations.duplicate(true)
	var old_scale := SettingsManager.ui_scale
	var old_motion := SettingsManager.reduce_motion
	var old_vehicle := SettingsManager.selected_vehicle_index
	SettingsManager.reduce_motion = true
	SettingsManager.ui_scale = 1.0
	SettingsManager.apply_ui_scale()
	SettingsManager.set_selected_vehicle(0)
	SettingsManager.reset_vehicle_customization(0, false)
	root.size = Vector2i(1280, 720)
	await frames(3)
	var menu := (load("res://scenes/ui/main_menu.tscn") as PackedScene).instantiate() as MainMenu
	root.add_child(menu)
	await frames(6)
	menu.open_garage(1)
	await frames(5)
	var panel := menu.find_child("VehicleCustomizationPanel", true, false) as VehicleCustomizationPanel
	var header := menu.find_child("StudioTopNav", true, false) as Control
	var back := menu.find_child("StudioBackButton", true, false) as Button
	var badge := menu.find_child("CustomPreviewBadge", true, false) as Control
	var brand := menu.find_child("StudioBrand", true, false) as Label
	var camera := menu.find_child("ShowroomCamera", true, false) as Camera3D
	var car := menu.find_child("ShowroomCar", true, false) as Node3D
	var modes := panel.find_child("CustomizationSubTabs", true, false) as SettingsPanel.Segmented
	var categories := panel.find_child("AppearanceCategoryTabs", true, false) as SettingsPanel.Segmented
	var tune_categories := panel.find_child("TuningCategoryTabs", true, false) as SettingsPanel.Segmented
	var reset := panel.find_child("CustomResetButton", true, false) as Button
	var cancel := panel.find_child("CustomResetCancel", true, false) as Button
	var confirm := panel.find_child("CustomResetConfirm", true, false) as Button
	check(not VersionInfo.BUILD.is_empty() and brand.text.contains(VersionInfo.BUILD), "brand_displays_current_build")
	check(VehicleCustomizationPanel.STUDIO_ACCENT == UiTheme.COLOR_PRIMARY, "signal_color_is_brand_vermilion")
	var mode_style := modes.get_button(0).get_theme_stylebox("pressed") as StyleBoxFlat
	var category_style := categories.get_button(0).get_theme_stylebox("pressed") as StyleBoxFlat
	var card := panel.find_child("AppearancePaintCard", true, false) as PanelContainer
	var card_style := card.get_theme_stylebox("panel") as StyleBoxFlat
	check(mode_style.bg_color == UiTheme.COLOR_PRIMARY_CONTAINER and category_style.border_color == UiTheme.COLOR_PRIMARY, "selected_states_use_semantic_brand_tokens")
	check(card_style.bg_color.is_equal_approx(Color(UiTheme.COLOR_SURFACE_LOW, 0.97)), "editor_surface_uses_original_graphite_token")
	check(contrast(UiTheme.COLOR_ON_SURFACE, mode_style.bg_color) >= 4.5, "selected_mode_label_contrast", "%.2f" % contrast(UiTheme.COLOR_ON_SURFACE, mode_style.bg_color))
	check(contrast(UiTheme.COLOR_ON_SURFACE, category_style.bg_color) >= 4.5, "selected_category_label_contrast", "%.2f" % contrast(UiTheme.COLOR_ON_SURFACE, category_style.bg_color))
	check(contrast(UiTheme.COLOR_PRIMARY, card_style.bg_color) >= 4.5, "brand_accent_text_contrast", "%.2f" % contrast(UiTheme.COLOR_PRIMARY, card_style.bg_color))
	check(contrast(UiTheme.COLOR_ON_SURFACE_VARIANT, UiTheme.COLOR_SURFACE_CONTAINER) >= 4.5, "muted_label_contrast")
	check(contrast(UiTheme.COLOR_FOCUS, category_style.bg_color) >= 3.0, "focus_ring_contrast")
	for i in range(VehicleCustomization.PAINT_PRESETS.size()):
		var sw := panel.find_child("PaintSwatch%d" % i, true, false) as VehicleCustomizationPanel.SwatchButton
		var expected: Color = VehicleCatalog.get_entry(0)["default_paint"] if i == 0 else VehicleCustomization.PAINT_PRESETS[i]["color"]
		check(sw.swatch_color.is_equal_approx(expected), "vehicle_paint_preset_unchanged_%d" % i)

	# Make reset available without making it destructive. Every matrix row then
	# verifies the guarded confirmation and a genuine rendered-coordinate click.
	panel.call("_set_field", "paint_index", 5)
	await frames(3)
	check(not reset.disabled, "modified_car_enables_reset")
	var cases := [
		[1280, 720, 0.85], [1280, 720, 1.0], [1280, 720, 1.2], [1280, 720, 1.5],
		[1920, 1080, 1.0], [1558, 720, 1.0], [960, 720, 1.0], [960, 540, 1.0],
		[844, 390, 1.0], [844, 390, 1.2], [844, 390, 1.5], [740, 360, 1.2],
		[640, 360, 1.0], [640, 360, 1.2], [640, 360, 1.5],
		[512, 320, 1.0], [512, 320, 1.2], [512, 320, 1.5],
		[480, 320, 1.0], [480, 320, 1.2], [480, 320, 1.5],
	]
	var saw_split := false
	var saw_grid_wrap := false
	var saw_stacked_material := false
	var saw_stacked_tuning := false
	for c in cases:
		var resolution := Vector2i(int(c[0]), int(c[1]))
		var scale: float = c[2]
		SettingsManager.ui_scale = scale
		SettingsManager.apply_ui_scale()
		root.size = resolution
		await frames(3)
		var canvas := root.get_visible_rect().size
		menu.apply_layout(canvas)
		panel.select_sub_tab(0)
		await frames(5)
		var px := float(root.size.y) / canvas.y
		var suffix := "%dx%d_%d" % [resolution.x, resolution.y, roundi(scale * 100.0)]
		var screen := Rect2(Vector2.ZERO, canvas)
		var panel_rect := panel.get_global_rect()
		check(inside(panel_rect, screen) and panel_rect.size.x >= canvas.x * 0.94, "bottom_dock_inside_" + suffix, str(panel_rect))
		check(inside(header.get_global_rect(), screen), "header_inside_" + suffix)
		check(inside(back.get_global_rect(), screen), "back_inside_" + suffix)
		check_button(back, px, "back_" + suffix)
		check_label(brand, px, "brand_" + suffix)
		check(brand.text.contains(VersionInfo.BUILD), "version_visible_" + suffix)
		check_label(menu.get("_studio_title") as Label, px, "title_" + suffix, 14.9)
		check_label(menu.get("_studio_subtitle") as Label, px, "subtitle_" + suffix)
		check_label(menu.get("_custom_preview_vehicle") as Label, px, "vehicle_badge_" + suffix, 15.9)
		check_label(menu.get("_studio_preview_overline") as Label, px, "preview_overline_" + suffix)
		check_label(menu.get("_studio_preview_detail") as Label, px, "preview_detail_" + suffix)
		check(not header.get_global_rect().intersects(panel_rect) and not badge.visible, "stage_chrome_separate_" + suffix)
		var projected := mesh_bounds(car, camera)
		var eye := camera.get_camera_transform().origin
		check(camera.projection == Camera3D.PROJECTION_FRUSTUM and absf(camera.h_offset) < 0.001 and absf(camera.v_offset) < 0.001, "studio_lens_shift_does_not_move_eye_" + suffix)
		check(eye.y >= 0.65 and eye.y <= 5.85 and Vector2(eye.x, eye.z).length() <= MainMenu.GARAGE_CAM_MAX_ORBIT_M + 0.02, "effective_camera_eye_inside_room_" + suffix, str(eye))
		check(inside(projected, screen) and projected.position.y >= header.get_global_rect().end.y - 1.5 and projected.end.y <= panel_rect.position.y + 1.5, "vehicle_mesh_clear_of_header_and_dock_" + suffix, str(projected))
		check(not badge.visible and (menu.get("_studio_subtitle") as Label).text.contains("ذخیره خودکار"), "vehicle_identity_in_header_" + suffix)
		var mode_rect := modes.get_global_rect()
		var reset_rect := reset.get_global_rect()
		check(inside(mode_rect, panel_rect) and inside(reset_rect, panel_rect) and not mode_rect.intersects(reset_rect), "mode_and_reset_fit_" + suffix)
		for i in range(modes.item_count):
			check_button(modes.get_button(i), px, "mode%d_%s" % [i, suffix])
		check_button(reset, px, "reset_" + suffix)
		var grid := panel.find_child("PaintSwatchGrid", true, false) as GridContainer
		var material := panel.find_child("MaterialColumns", true, false) as BoxContainer
		var tune_columns := panel.find_child("TuningColumns0", true, false) as BoxContainer
		saw_split = saw_split or bool(panel.get("_split_navigation"))
		saw_grid_wrap = saw_grid_wrap or grid.columns < VehicleCustomization.PAINT_PRESETS.size()
		saw_stacked_material = saw_stacked_material or material.vertical
		saw_stacked_tuning = saw_stacked_tuning or tune_columns.vertical
		if bool(panel.get("_split_navigation")):
			check(categories.get_global_rect().position.y >= mode_rect.end.y - 1.0, "split_categories_below_mode_" + suffix)
		else:
			check(not categories.get_global_rect().intersects(mode_rect), "single_row_nav_distinct_" + suffix)
		for tab in range(2):
			panel.select_sub_tab(tab)
			await frames(2)
			var nav := categories if tab == 0 else tune_categories
			var gallery_scroll := panel.find_child("StudioCategoryRail", true, false) as ScrollContainer
			check(inside(gallery_scroll.get_global_rect(), panel_rect) and gallery_scroll.follow_focus, "category_gallery_inside_%d_%s" % [tab, suffix])
			check(nav.get_button(0).get_global_rect().position.x > nav.get_button(nav.item_count - 1).get_global_rect().position.x, "category_rtl_order_%d_%s" % [tab, suffix])
			for i in range(nav.item_count):
				var b := nav.get_button(i)
				gallery_scroll.ensure_control_visible(b)
				await frames(2)
				check(inside(b.get_global_rect(), gallery_scroll.get_global_rect()), "category_reachable_%d_%d_%s" % [tab, i, suffix])
				check_button(b, px, "category%d_%d_%s" % [tab, i, suffix])
			for i in range(4):
				panel.open_editor(tab, i)
				await frames(2)
				var views: Array = panel.get("_visual_views") if tab == 0 else panel.get("_tuning_views")
				var view := views[i] as Control
				var scroll := view.find_child(str(view.name) + "Scroll", true, false) as ScrollContainer
				check(view.is_visible_in_tree() and inside(view.get_global_rect(), panel_rect) and scroll.follow_focus, "editor_inside_and_scrolls_%d_%d_%s" % [tab, i, suffix], "view=%s panel=%s visible=%s" % [view.get_global_rect(), panel_rect, view.is_visible_in_tree()])
				var buttons: Array = []
				if tab == 0:
					match i:
						0: buttons = panel.get("_paint_buttons")
						1: buttons = (panel.get("_finish_seg") as SettingsPanel.Segmented)._buttons + (panel.get("_tint_seg") as SettingsPanel.Segmented)._buttons
						2: buttons = panel.get("_rim_buttons")
						3: buttons = (panel.get("_height_seg") as SettingsPanel.Segmented)._buttons
				else:
					var segments: Array = [panel.get("_engine_seg"), panel.get("_brake_seg"), panel.get("_suspension_seg"), panel.get("_grip_seg")]
					buttons = (segments[i] as SettingsPanel.Segmented)._buttons
				for j in range(buttons.size()):
					var button := buttons[j] as Button
					scroll.ensure_control_visible(button)
					await frames(1)
					check(inside(button.get_global_rect(), scroll.get_global_rect()), "whole_choice_scroll_reachable_%d_%d_%d_%s" % [tab, i, j, suffix], "choice=%s scroll=%s" % [button.get_global_rect(), scroll.get_global_rect()])
					check_button(button, px, "choice%d_%d_%d_%s" % [tab, i, j, suffix])
		panel.select_sub_tab(0)
		panel.call("_select_visual_category", 0)
		await frames(2)
		click_control(reset)
		await frames(2)
		var confirmation := panel.find_child("ResetConfirmation", true, false) as Control
		check(confirmation.visible and inside(cancel.get_global_rect(), panel_rect) and inside(confirm.get_global_rect(), panel_rect) and not cancel.get_global_rect().intersects(confirm.get_global_rect()), "guarded_reset_visible_" + suffix)
		check_button(cancel, px, "cancel_" + suffix)
		check_button(confirm, px, "confirm_" + suffix)
		check_label(panel.get("_reset_question") as Label, px, "reset_question_" + suffix, 13.9)
		click_control(cancel)
		await frames(2)
		check(not confirmation.visible and int(SettingsManager.get_vehicle_customization(0)["paint_index"]) == 5, "cancel_preserves_config_" + suffix)
	check(saw_split, "gallery_cards_are_separate_from_group_navigation")
	check(saw_grid_wrap, "matrix_exercises_wrapped_swatches")
	check(saw_stacked_material, "matrix_exercises_stacked_finish_and_tint")
	check(saw_stacked_tuning, "matrix_exercises_stacked_tuning_insight")

	# RTL keyboard movement across the two desktop material columns.
	SettingsManager.ui_scale = 1.0
	SettingsManager.apply_ui_scale()
	root.size = Vector2i(1280, 720)
	await frames(3)
	menu.apply_layout(root.get_visible_rect().size)
	panel.select_sub_tab(0)
	panel.open_editor(0, 1)
	await frames(4)
	var finish := panel.find_child("FinishSegmented", true, false) as SettingsPanel.Segmented
	var tint := panel.find_child("TintSegmented", true, false) as SettingsPanel.Segmented
	var material := panel.find_child("MaterialColumns", true, false) as BoxContainer
	check(not material.vertical, "desktop_material_is_side_by_side")
	finish.get_button(finish.item_count - 1).grab_focus()
	press_action("ui_left")
	await frames(2)
	check(root.gui_get_focus_owner() == tint.get_button(0), "rtl_finish_to_tint_left")
	press_action("ui_right")
	await frames(2)
	check(root.gui_get_focus_owner() == finish.get_button(finish.item_count - 1), "rtl_tint_to_finish_right")
	press_action("ui_up")
	await frames(2)
	check(root.gui_get_focus_owner() == panel.find_child("StudioCardsBackButton", true, false), "desktop_material_up_to_editor_back")

	# Wrap and stacking are not just visual: down/up and left/right travel to the
	# correct nearby control, scrolling it fully into view where necessary.
	SettingsManager.ui_scale = 1.5
	SettingsManager.apply_ui_scale()
	root.size = Vector2i(512, 320)
	await frames(3)
	menu.apply_layout(root.get_visible_rect().size)
	panel.select_sub_tab(0)
	panel.call("_select_visual_category", 0)
	await frames(4)
	var paint_grid := panel.find_child("PaintSwatchGrid", true, false) as GridContainer
	var paint: Array = panel.get("_paint_buttons")
	check(paint_grid.columns < paint.size(), "small_window_swatch_grid_has_multiple_rows")
	modes.get_button(0).grab_focus()
	press_action("ui_left")
	await frames(2)
	check(root.gui_get_focus_owner() == modes.get_button(1), "split_nav_rtl_mode_left")
	press_action("ui_left")
	await frames(2)
	check(root.gui_get_focus_owner() == reset, "split_nav_mode_to_reset")
	press_action("ui_right")
	await frames(2)
	check(root.gui_get_focus_owner() == modes.get_button(1), "split_nav_reset_to_mode")
	modes.get_button(0).grab_focus()
	press_action("ui_down")
	await frames(2)
	check(root.gui_get_focus_owner() == categories.get_button(0), "split_nav_mode_down_to_category")
	press_action("ui_accept")
	await frames(2)
	check(not bool(panel.get("_is_gallery")) and (panel.get("_visual_views")[0] as Control).is_ancestor_of(root.gui_get_focus_owner()), "card_accept_opens_editor_and_focuses_choice")
	(paint[0] as Button).grab_focus()
	press_action("ui_left")
	await frames(2)
	check(root.gui_get_focus_owner() == paint[1], "rtl_swatch_left_moves_next")
	press_action("ui_right")
	await frames(2)
	check(root.gui_get_focus_owner() == paint[0], "rtl_swatch_right_moves_previous")
	press_action("ui_down")
	await frames(3)
	check(root.gui_get_focus_owner() == paint[paint_grid.columns], "swatch_down_moves_next_row")
	var paint_scroll := panel.find_child("AppearancePaintCardScroll", true, false) as ScrollContainer
	check(inside((paint[paint_grid.columns] as Button).get_global_rect(), paint_scroll.get_global_rect()), "keyboard_focus_scrolls_second_swatch_row")
	press_action("ui_up")
	await frames(2)
	check(root.gui_get_focus_owner() == paint[0], "swatch_up_moves_previous_row")
	press_action("ui_up")
	await frames(2)
	check(root.gui_get_focus_owner() == panel.find_child("StudioCardsBackButton", true, false), "swatch_top_row_returns_to_editor_back")
	paint_scroll.ensure_control_visible(paint.back() as Control)
	await frames(3)
	click_control(paint.back() as Button)
	await frames(3)
	check(int(SettingsManager.get_vehicle_customization(0)["paint_index"]) == paint.size() - 1, "compact_pointer_changes_second_row_swatch")
	panel.open_editor(0, 1)
	await frames(3)
	check(material.vertical, "small_material_is_stacked")
	finish.get_button(0).grab_focus()
	press_action("ui_down")
	await frames(3)
	check(root.gui_get_focus_owner() == tint.get_button(0), "stacked_finish_down_to_tint")
	var material_scroll := panel.find_child("AppearanceFinishCardScroll", true, false) as ScrollContainer
	check(inside(tint.get_button(0).get_global_rect(), material_scroll.get_global_rect()), "stacked_tint_focus_scrolls_fully_into_view")
	press_action("ui_up")
	await frames(3)
	check(root.gui_get_focus_owner() == finish.get_button(0), "stacked_tint_up_to_finish")
	press_action("ui_up")
	await frames(2)
	check(root.gui_get_focus_owner() == panel.find_child("StudioCardsBackButton", true, false), "stacked_finish_up_to_editor_back")
	material_scroll.ensure_control_visible(tint.get_button(tint.item_count - 1))
	await frames(3)
	click_control(tint.get_button(tint.item_count - 1))
	await frames(3)
	check(int(SettingsManager.get_vehicle_customization(0)["tint_index"]) == tint.item_count - 1, "compact_pointer_changes_scrolled_tint")
	panel.select_sub_tab(1)
	panel.open_editor(1, 0)
	await frames(3)
	var engine := panel.find_child("EngineTuneSegmented", true, false) as SettingsPanel.Segmented
	var engine_scroll := panel.find_child("TuningCard0Scroll", true, false) as ScrollContainer
	engine_scroll.ensure_control_visible(engine.get_button(engine.item_count - 1))
	await frames(3)
	click_control(engine.get_button(engine.item_count - 1))
	await frames(3)
	check(int(SettingsManager.get_vehicle_customization(0)["engine_level"]) == engine.item_count - 1, "compact_pointer_changes_tuning")

	# Every supported car is projected above the dock and outside the identity
	# plaque at desktop, simulated phone and the narrow two-row composition.
	var car_cases := [[1280, 720, 1.0], [960, 720, 1.0], [844, 390, 1.2], [512, 320, 1.2]]
	for c in car_cases:
		SettingsManager.ui_scale = c[2]
		SettingsManager.apply_ui_scale()
		root.size = Vector2i(c[0], c[1])
		await frames(3)
		menu.apply_layout(root.get_visible_rect().size)
		await frames(3)
		for i in range(VehicleCatalog.get_count()):
			menu.set_garage_tab(0)
			await frames(1)
			(menu.find_child("VehicleThumb%d" % i, true, false) as Button).pressed.emit()
			await frames(3)
			menu.set_garage_tab(1)
			await frames(4)
			var tag := "%dx%d_s%d_car%d" % [int(c[0]), int(c[1]), roundi(float(c[2]) * 100), i]
			var projected := mesh_bounds(car, camera)
			check(inside(projected, Rect2(Vector2.ZERO, root.get_visible_rect().size)) and projected.position.y >= header.get_global_rect().end.y - 1.5 and projected.end.y <= panel.get_global_rect().position.y + 1.5, "all_cars_above_dock_" + tag, str(projected))
			check(not badge.visible, "no_identity_overlay_on_car_" + tag)
			check_label(menu.get("_custom_preview_vehicle") as Label, float(root.size.y) / root.get_visible_rect().size.y, "all_car_names_" + tag, 15.9)
			var camera_pos := camera.get_camera_transform().origin
			check(Vector2(camera_pos.x, camera_pos.z).length() <= MainMenu.GARAGE_CAM_MAX_ORBIT_M + 0.02 and camera_pos.y >= 0.65 and camera_pos.y <= 5.85, "effective_camera_stays_inside_garage_" + tag)
			for angle in [0.0, 90.0, 180.0, 270.0]:
				car.rotation.y = deg_to_rad(angle)
				menu.call("_fit_camera_to_car")
				await frames(1)
				projected = mesh_bounds(car, camera)
				check(projected.position.y >= header.get_global_rect().end.y - 1.5 and projected.end.y <= panel.get_global_rect().position.y + 1.5, "rotated_car_clear_%s_%d" % [tag, roundi(angle)], str(projected))

	# Normal-motion auto-turn still runs in the Studio without translating the
	# effective camera below the floor; stability is tested by the camera suite.
	SettingsManager.reduce_motion = false
	var angle_before := car.rotation.y
	menu.call("_process", 0.36)
	var effective_eye := camera.get_camera_transform().origin
	check(not is_equal_approx(car.rotation.y, angle_before), "studio_auto_turn_kept_with_motion_enabled")
	check(effective_eye.y >= 0.65 and effective_eye.y <= 5.85, "auto_turn_keeps_effective_camera_eye_clear")
	SettingsManager.reduce_motion = true

	# Give all six cars distinct saved edits, reload from disk, rebind the UI,
	# and reset one car by pointer without changing any of the other five.
	for i in range(VehicleCatalog.get_count()):
		var config := VehicleCustomization.default_config()
		config["paint_index"] = i + 1
		config["engine_level"] = i % VehicleCustomization.ENGINE_PRESETS.size()
		SettingsManager.set_vehicle_customization(i, config, false)
	SettingsManager.save_settings()
	SettingsManager.vehicle_customizations.clear()
	SettingsManager.load_settings()
	for i in range(VehicleCatalog.get_count()):
		var loaded := SettingsManager.get_vehicle_customization(i)
		check(int(loaded["paint_index"]) == i + 1 and int(loaded["engine_level"]) == i % VehicleCustomization.ENGINE_PRESETS.size(), "saved_edits_reload_independently_car%d" % i)
		menu.set_garage_tab(0)
		await frames(1)
		(menu.find_child("VehicleThumb%d" % i, true, false) as Button).pressed.emit()
		await frames(2)
		menu.set_garage_tab(1)
		panel.select_sub_tab(0)
		panel.call("_select_visual_category", 0)
		await frames(3)
		var selected := panel.find_child("PaintSwatch%d" % (i + 1), true, false) as Button
		check(selected.button_pressed, "ui_rebinds_saved_paint_car%d" % i)
	menu.set_garage_tab(0)
	await frames(1)
	(menu.find_child("VehicleThumb3", true, false) as Button).pressed.emit()
	await frames(2)
	menu.set_garage_tab(1)
	await frames(3)
	click_control(reset)
	await frames(2)
	click_control(confirm)
	await frames(3)
	check(not VehicleCustomization.is_modified(SettingsManager.get_vehicle_customization(3)), "confirmed_compact_reset_only_selected_car")
	for i in range(VehicleCatalog.get_count()):
		if i != 3:
			var loaded := SettingsManager.get_vehicle_customization(i)
			check(int(loaded["paint_index"]) == i + 1 and int(loaded["engine_level"]) == i % VehicleCustomization.ENGINE_PRESETS.size(), "reset_preserves_other_car%d" % i)

	menu.queue_free()
	await frames(3)
	SettingsManager.vehicle_customizations = old_cfg
	SettingsManager.ui_scale = old_scale
	SettingsManager.reduce_motion = old_motion
	SettingsManager.set_selected_vehicle(old_vehicle)
	SettingsManager.apply_ui_scale()
	SettingsManager.save_settings()
	print("=== CUSTOMIZATION RESPONSIVE SUMMARY: %d passed, %d failed ===" % [passed, failed])
	quit(1 if failed > 0 else 0)
