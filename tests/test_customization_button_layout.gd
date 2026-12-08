extends SceneTree

## Regression for Persian button labels, icon gaps, hover/pressed padding and
## overlap in the existing Custom Studio. Window sizes are simulations; this
## does not substitute for testing physical touch, DPI or device safe areas.
var passed := 0
var failed := 0

func _init() -> void:
	call_deferred("_run")

func frames(n: int) -> void:
	for _i in range(n):
		await process_frame

func check(ok: bool, name: String, info: String = "") -> void:
	if ok:
		passed += 1
		print("  [PASS] ", name, " ", info)
	else:
		failed += 1
		push_error("  [FAIL] " + name + " " + info)

func inside(inner: Rect2, outer: Rect2, tol: float = 1.1) -> bool:
	return inner.position.x >= outer.position.x - tol and inner.position.y >= outer.position.y - tol and inner.end.x <= outer.end.x + tol and inner.end.y <= outer.end.y + tol

func content_required(button: Button) -> Vector2:
	var fs := button.get_theme_font_size("font_size")
	var font := button.get_theme_font("font")
	var text := font.get_string_size(button.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
	var max_style := Vector2.ZERO
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		var style := button.get_theme_stylebox(state)
		if style != null:
			var v := style.get_minimum_size()
			max_style.x = maxf(max_style.x, v.x)
			max_style.y = maxf(max_style.y, v.y)
	var icon_w := float(button.icon.get_width()) if button.icon != null else 0.0
	var icon_h := float(button.icon.get_height()) if button.icon != null else 0.0
	var cap := button.get_theme_constant("icon_max_width")
	if icon_w > 0.0 and cap > 0:
		icon_w = minf(icon_w, float(cap))
	var gap := float(button.get_theme_constant("h_separation")) if icon_w > 0.0 and not button.text.is_empty() else 0.0
	return Vector2(text.x + icon_w + gap + max_style.x, maxf(font.get_height(fs), icon_h) + max_style.y)

func check_button(button: Button, px: float, tag: String) -> void:
	check(button != null and button.is_visible_in_tree(), tag + "_visible")
	if button == null or not button.is_visible_in_tree():
		return
	check(button.size.x * px >= 43.9 and button.size.y * px >= 43.9, tag + "_target", str(button.size * px))
	check(not button.accessibility_name.is_empty(), tag + "_accessible_name")
	if not button.text.is_empty():
		var needed := content_required(button)
		check(button.size.x + 1.0 >= needed.x and button.size.y + 1.0 >= needed.y, tag + "_all_state_text_and_icon_fit", "size=%s required=%s" % [button.size, needed])
		check(button.get_theme_font_size("font_size") * px >= 13.9, tag + "_text_size")

func audit_group(seg: SettingsPanel.Segmented, outer: Rect2, px: float, tag: String, scroll: ScrollContainer = null) -> void:
	check(seg != null and seg.is_visible_in_tree(), tag + "_exists")
	if seg == null or not seg.is_visible_in_tree():
		return
	for i in range(seg.item_count):
		var b := seg.get_button(i)
		if scroll != null:
			scroll.ensure_control_visible(b)
			await frames(2)
		var bounds := b.get_global_rect()
		var usable := scroll.get_global_rect() if scroll != null else outer
		check(inside(bounds, usable), tag + "_fully_reachable_" + str(i), "button=%s viewport=%s" % [bounds, usable])
		check_button(b, px, tag + "_" + str(i))
		for j in range(i):
			var other := seg.get_button(j).get_global_rect()
			check(not bounds.intersects(other), tag + "_no_button_overlap_%d_%d" % [j, i])
			if j == i - 1:
				# The next item may wrap onto a new row. Check the separating
				# axis rather than incorrectly demanding a horizontal-only gap.
				var horizontal_gap := maxf(bounds.position.x - other.end.x, other.position.x - bounds.end.x)
				var vertical_gap := maxf(bounds.position.y - other.end.y, other.position.y - bounds.end.y)
				var visible_gap := maxf(horizontal_gap, vertical_gap) * px
				check(visible_gap >= 7.9, tag + "_visible_gap_%d_%d" % [j, i], "gap_px=%.1f" % visible_gap)

func audit_swatches(buttons: Array, scroll: ScrollContainer, px: float, tag: String) -> void:
	for i in range(buttons.size()):
		var button := buttons[i] as Button
		scroll.ensure_control_visible(button)
		await frames(2)
		var r := button.get_global_rect()
		check(inside(r, scroll.get_global_rect()), tag + "_fully_reachable_" + str(i))
		check_button(button, px, tag + "_" + str(i))
		for j in range(i):
			check(not r.intersects((buttons[j] as Button).get_global_rect()), tag + "_no_overlap_%d_%d" % [j, i])

func check_header_label(label: Label, header: Control, tag: String) -> void:
	if label == null or not label.is_visible_in_tree() or label.text.is_empty():
		return
	var w := label.get_theme_font("font").get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, label.get_theme_font_size("font_size")).x
	check(w <= label.size.x + 1.0 and inside(label.get_global_rect(), header.get_global_rect()), tag + "_entire_label_inside_header", "text=%.1f width=%.1f" % [w, label.size.x])


func click(button: BaseButton) -> void:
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

func _run() -> void:
	print("=== CUSTOM STUDIO BUTTON LAYOUT ===")
	SettingsManager.load_settings()
	var old_cfg: Dictionary = SettingsManager.vehicle_customizations.duplicate(true)
	var old_scale := SettingsManager.ui_scale
	var old_motion := SettingsManager.reduce_motion
	var old_vehicle := SettingsManager.selected_vehicle_index
	SettingsManager.reduce_motion = true
	SettingsManager.set_selected_vehicle(0)
	SettingsManager.reset_vehicle_customization(0, false)
	root.size = Vector2i(1280, 720)
	await frames(3)
	var menu := (load("res://scenes/ui/main_menu.tscn") as PackedScene).instantiate() as MainMenu
	root.add_child(menu)
	await frames(7)
	menu.open_garage(1)
	await frames(7)
	var panel := menu.find_child("VehicleCustomizationPanel", true, false) as VehicleCustomizationPanel
	panel.call("_set_field", "paint_index", 7)
	await frames(3)
	var header := menu.find_child("StudioTopNav", true, false) as Control
	var back := menu.find_child("StudioBackButton", true, false) as Button
	var reset := panel.find_child("CustomResetButton", true, false) as Button
	var cases := [
		[1280, 720, 0.85], [1280, 720, 1.0], [1280, 720, 1.5],
		[844, 390, 1.2], [844, 390, 1.5], [720, 320, 1.5],
		[640, 360, 1.5], [512, 320, 1.5], [480, 320, 1.5],
		[480, 270, 1.0], [480, 270, 1.5], [480, 216, 1.5],
		[400, 225, 1.5], [360, 240, 1.5], [1280, 720, 1.0],
	]
	for c in cases:
		root.size = Vector2i(c[0], c[1])
		SettingsManager.ui_scale = c[2]
		SettingsManager.apply_ui_scale()
		await frames(3)
		menu.apply_layout(root.get_visible_rect().size)
		panel.show_category_gallery(false)
		await frames(8)
		var canvas := root.get_visible_rect().size
		var px := float(root.size.y) / canvas.y
		var screen := Rect2(Vector2.ZERO, canvas)
		var panel_r := panel.get_global_rect()
		var tag := "%dx%d_%d" % [c[0], c[1], roundi(float(c[2]) * 100.0)]
		check(inside(panel_r, screen) and inside(header.get_global_rect(), screen), tag + "_shells_inside_screen")
		check(not panel_r.intersects(header.get_global_rect()), tag + "_header_and_dock_do_not_overlap")
		check(inside(back.get_global_rect(), header.get_global_rect()), tag + "_back_inside_header")
		check_button(back, px, tag + "_back")
		var title := menu.get("_studio_title") as Label
		var subtitle := menu.get("_studio_subtitle") as Label
		var brand := menu.get("_studio_brand") as Label
		for label in [title, subtitle, brand]:
			check_header_label(label, header, tag + "_header_" + str(label.name))
			if label.is_visible_in_tree():
				check(not back.get_global_rect().intersects(label.get_global_rect()), tag + "_back_not_on_" + str(label.name))
		check(not title.get_global_rect().intersects(brand.get_global_rect()), tag + "_title_not_on_brand")
		check(inside(reset.get_global_rect(), panel_r), tag + "_reset_inside_panel")
		check_button(reset, px, tag + "_reset")
		var modes := panel.find_child("CustomizationSubTabs", true, false) as SettingsPanel.Segmented
		await audit_group(modes, panel_r, px, tag + "_mode")
		for t in range(2):
			panel.select_sub_tab(t)
			await frames(2)
			var categories := panel.find_child("AppearanceCategoryTabs" if t == 0 else "TuningCategoryTabs", true, false) as SettingsPanel.Segmented
			var gallery_scroll := panel.find_child("StudioCategoryRail", true, false) as ScrollContainer
			await audit_group(categories, panel_r, px, tag + "_category" + str(t), gallery_scroll)
			for button in categories._buttons:
				var card_title := button.find_child("CardTitle", true, false) as Label
				var needed_title := card_title.get_theme_font("font").get_string_size(card_title.text, HORIZONTAL_ALIGNMENT_LEFT, -1, card_title.get_theme_font_size("font_size")).x
				check(needed_title <= card_title.size.x + 1.0 and inside(card_title.get_global_rect(), button.get_global_rect()), tag + "_card_title_fits_" + str(button.name), "text=%.1f width=%.1f" % [needed_title, card_title.size.x])
			check(not modes.get_global_rect().intersects(categories.get_global_rect()), tag + "_mode_and_categories_separate" + str(t))
			check(not reset.get_global_rect().intersects(categories.get_global_rect()), tag + "_reset_and_categories_separate" + str(t))
			if bool(panel.get("_split_navigation")):
				var vertical_gap := (categories.get_global_rect().position.y - modes.get_global_rect().end.y) * px
				check(vertical_gap >= 2.5, tag + "_visible_navigation_row_gap" + str(t), "gap_px=%.1f" % vertical_gap)
			for cat in range(4):
				panel.open_editor(t, cat)
				await frames(2)
				var views: Array = panel.get("_visual_views") if t == 0 else panel.get("_tuning_views")
				var view := views[cat] as Control
				var editor_heading := panel.find_child("StudioEditorHeading", true, false) as Label
				var editor_back := panel.find_child("StudioCardsBackButton", true, false) as Button
				if editor_heading.is_visible_in_tree():
					var needed := editor_heading.get_theme_font("font").get_string_size(editor_heading.text, HORIZONTAL_ALIGNMENT_LEFT, -1, editor_heading.get_theme_font_size("font_size")).x
					check(inside(editor_heading.get_global_rect(), panel_r) and needed <= editor_heading.size.x + 1.0 and not editor_heading.get_global_rect().intersects(editor_back.get_global_rect()) and not editor_heading.get_global_rect().intersects(reset.get_global_rect()), tag + "_editor_heading_fits_%d_%d" % [t, cat])
				var scroll := view.find_child(str(view.name) + "Scroll", true, false) as ScrollContainer
				if t == 0 and cat == 0:
					await audit_swatches(panel.get("_paint_buttons") as Array, scroll, px, tag + "_paint")
				if t == 0 and cat == 2:
					await audit_swatches(panel.get("_rim_buttons") as Array, scroll, px, tag + "_rim")
				var segnames: Array = []
				if t == 0 and cat == 1: segnames = ["FinishSegmented", "TintSegmented"]
				if t == 0 and cat == 3: segnames = ["RideHeightSegmented"]
				if t == 1: segnames = [["EngineTuneSegmented", "BrakeTuneSegmented", "SuspensionTuneSegmented", "GripTuneSegmented"][cat]]
				for n in segnames:
					var seg := panel.find_child(n, true, false) as SettingsPanel.Segmented
					await audit_group(seg, panel_r, px, tag + "_" + n, scroll)
		panel.select_sub_tab(0)
		panel.open_editor(0, 0)
		await frames(2)
		click(reset)
		await frames(3)
		var confirm := panel.find_child("ResetConfirmation", true, false) as Control
		var cancel := panel.find_child("CustomResetCancel", true, false) as Button
		var yes := panel.find_child("CustomResetConfirm", true, false) as Button
		check(confirm.visible, tag + "_reset_confirmation_shown")
		check_button(cancel, px, tag + "_cancel")
		check_button(yes, px, tag + "_confirm")
		check(inside(cancel.get_global_rect(), panel_r) and inside(yes.get_global_rect(), panel_r) and not cancel.get_global_rect().intersects(yes.get_global_rect()), tag + "_confirmation_buttons_separate")
		var cancel_rect := cancel.get_global_rect()
		var yes_rect := yes.get_global_rect()
		var confirm_gap := maxf(cancel_rect.position.x - yes_rect.end.x, yes_rect.position.x - cancel_rect.end.x) * px
		check(confirm_gap >= 4.0, tag + "_confirmation_visible_button_gap", "gap_px=%.1f" % confirm_gap)
		var question := panel.get("_reset_question") as Label
		check_header_label(question, confirm, tag + "_confirmation_question")
		check(not question.get_global_rect().intersects(cancel_rect) and not question.get_global_rect().intersects(yes_rect), tag + "_confirmation_question_not_on_buttons")
		var editor_row := panel.find_child("StudioEditorRow", true, false) as Control
		var compact_note := panel.find_child("CompactResetNote", true, false) as Label
		check(not editor_row.visible and compact_note.visible, tag + "_confirmation_hides_editor_until_resolved")
		check_header_label(compact_note, panel, tag + "_reset_note")
		click(cancel)
		await frames(3)
		check(not confirm.visible and int(SettingsManager.get_vehicle_customization(0)["paint_index"]) == 7, tag + "_cancel_preserves_paint")
		check(editor_row.visible and not compact_note.visible, tag + "_cancel_restores_editor")

	# Simulate a reduced usable height (e.g. safe-area insets) independently of
	# the physical window. The compact decision must use the remaining area.
	root.size = Vector2i(720, 320)
	SettingsManager.ui_scale = 1.5
	SettingsManager.apply_ui_scale()
	await frames(4)
	menu.apply_layout(root.get_visible_rect().size)
	await frames(3)
	var physical_scale := float(root.size.y) / root.get_visible_rect().size.y
	panel.configure_for_available_space(panel.size.x, 260.0 / physical_scale)
	check(bool(panel.get("_tight_vertical")), "short_safe_area_enables_vertical_compaction")
	panel.configure_for_available_space(panel.size.x, root.get_visible_rect().size.y)
	check(not bool(panel.get("_tight_vertical")), "usable_height_restores_normal_padding")

	# A genuine pointer choice after scrolling the cramped editor remains usable.
	root.size = Vector2i(480, 216)
	SettingsManager.ui_scale = 1.5
	SettingsManager.apply_ui_scale()
	await frames(3)
	menu.apply_layout(root.get_visible_rect().size)
	panel.select_sub_tab(0)
	panel.open_editor(0, 1)
	await frames(4)
	var tint := panel.find_child("TintSegmented", true, false) as SettingsPanel.Segmented
	var scroll := panel.find_child("AppearanceFinishCardScroll", true, false) as ScrollContainer
	scroll.ensure_control_visible(tint.get_button(3))
	await frames(4)
	click(tint.get_button(3))
	await frames(3)
	check(int(SettingsManager.get_vehicle_customization(0)["tint_index"]) == 3, "short_window_scrolled_tint_pointer_applies")
	var scroll_before_reset := scroll.scroll_vertical
	click(reset)
	await frames(3)
	var editor_after_scroll := panel.find_child("StudioEditorRow", true, false) as Control
	var note_after_scroll := panel.find_child("CompactResetNote", true, false) as Label
	check(not editor_after_scroll.visible and note_after_scroll.visible, "short_scrolled_reset_has_no_partial_background_buttons")
	click(panel.find_child("CustomResetCancel", true, false) as Button)
	await frames(3)
	check(editor_after_scroll.visible and not note_after_scroll.visible and int(SettingsManager.get_vehicle_customization(0)["tint_index"]) == 3, "short_scrolled_cancel_restores_editor_and_tint")
	check(scroll.scroll_vertical == scroll_before_reset, "short_scrolled_cancel_preserves_scroll", "before=%d after=%d" % [scroll_before_reset, scroll.scroll_vertical])

	menu.queue_free()
	await frames(2)
	SettingsManager.vehicle_customizations = old_cfg
	SettingsManager.ui_scale = old_scale
	SettingsManager.reduce_motion = old_motion
	SettingsManager.set_selected_vehicle(old_vehicle)
	SettingsManager.apply_ui_scale()
	print("=== BUTTON LAYOUT SUMMARY: %d passed, %d failed ===" % [passed, failed])
	quit(0 if failed == 0 else 1)
