extends SceneTree

## Main-menu settings: compact rendered sizes, all tabs, scrolling, safe reset
## cancellation and restoration after resizing. Uses an isolated user:// profile.
var passed := 0
var failed := 0

func _initialize() -> void:
	_run.call_deferred()

func check(ok: bool, label: String, detail: String = "") -> void:
	if ok:
		passed += 1
		print("  [PASS] %s %s" % [label, detail])
	else:
		failed += 1
		push_error("  [FAIL] %s %s" % [label, detail])

func frames(n: int) -> void:
	for _i in range(n):
		await process_frame

func inside(rect: Rect2, canvas: Vector2, tol: float = 2.0) -> bool:
	return rect.position.x >= -tol and rect.position.y >= -tol and rect.end.x <= canvas.x + tol and rect.end.y <= canvas.y + tol

func within(child: Rect2, parent: Rect2, tol: float = 2.0) -> bool:
	return child.position.x >= parent.position.x - tol and child.position.y >= parent.position.y - tol and child.end.x <= parent.end.x + tol and child.end.y <= parent.end.y + tol

func _run() -> void:
	await frames(1)
	SettingsManager.load_settings()
	var old_scale := SettingsManager.ui_scale
	var old_motion := SettingsManager.reduce_motion
	SettingsManager.ui_scale = 1.0
	SettingsManager.reduce_motion = true
	SettingsManager.apply_ui_scale()
	SettingsManager.save_settings()
	root.size = Vector2i(1280, 720)
	await frames(3)
	var menu := (load("res://scenes/ui/main_menu.tscn") as PackedScene).instantiate() as MainMenu
	root.add_child(menu)
	await frames(7)
	var panel := menu._settings_panel
	var entry := menu.find_child("MenuSettingsButton", true, false) as Button
	var row_text := panel.find_child("Row_ui_scale", true, false).get_node("RowText") as Control
	var base_min := row_text.custom_minimum_size
	var base_flag := row_text.size_flags_horizontal
	var base_value_size := panel._scale_value.get_theme_font_size("font_size")
	var base_slider_min := panel._scale_slider.custom_minimum_size
	check(not panel._menu_readability_short, "desktop_starts_with_shared_default_settings")

	for spec in [
		[Vector2i(1280, 720), 1.0],
		[Vector2i(844, 390), 0.85],
		[Vector2i(844, 390), 1.2],
		[Vector2i(480, 216), 0.85],
		[Vector2i(480, 216), 1.2],
		[Vector2i(480, 216), 1.5],
	]:
		var wh: Vector2i = spec[0]
		var s: float = spec[1]
		root.size = wh
		SettingsManager.ui_scale = s
		SettingsManager.apply_ui_scale()
		await frames(4)
		menu.apply_layout(root.get_visible_rect().size)
		entry.pressed.emit()
		await frames(5)
		var canvas := root.get_visible_rect().size
		var factor := absf(root.get_final_transform().get_scale().y)
		var tag := "%dx%d_s%d" % [wh.x, wh.y, int(round(s * 100))]
		print("  ROW METRIC ", tag, " min=", row_text.custom_minimum_size, " flags=", row_text.size_flags_horizontal, " saved=", row_text.get_parent().get_meta("k2_menu_saved_text_min", "unset"))
		if wh == Vector2i(1280, 720):
			# Compare against the settled, visible desktop layout, not the
			# unlaid-out hidden component from before its first open.
			base_min = row_text.custom_minimum_size
			base_flag = row_text.size_flags_horizontal
		var rect := panel.get_global_rect()
		check(panel.is_visible_in_tree() and inside(rect, canvas), "panel_inside_" + tag, str(rect))
		var scroll := panel.find_child("SettingsScroll", true, false) as ScrollContainer
		check(scroll != null and scroll.size.y > 0.0 and inside(scroll.get_global_rect(), canvas), "scroll_has_space_" + tag, str(scroll.get_global_rect() if scroll != null else Rect2()))
		for tab in panel._tab_buttons:
			check(tab.is_visible_in_tree() and inside(tab.get_global_rect(), canvas), "tab_inside_" + tag + "_" + str(tab.name))
			if wh.y <= 390:
				check(tab.size.y * factor >= 43.9 and tab.size.x * factor >= 43.9, "tab_target_44px_" + tag + "_" + str(tab.name))
		for button in [panel.close_button, panel.reset_button]:
			check(button.is_visible_in_tree() and inside(button.get_global_rect(), canvas), "footer_inside_" + tag + "_" + str(button.name))
			if wh.y <= 390:
				check(button.size.y * factor >= 43.9, "footer_target_44px_" + tag + "_" + str(button.name))
		for i in range(panel.tab_count()):
			panel.call("_select_tab", i)
			await frames(2)
			check(panel._tab_pages[i].visible, "tab_page_switch_" + tag + "_" + str(i))
		panel.call("_select_tab", 4)
		await frames(2)
		var row_desc := panel.find_child("Row_ui_scale", true, false).find_child("RowDesc", true, false) as Label
		var headings := panel._pages_host.find_children("Heading*", "HBoxContainer", true, false)
		check(not headings.is_empty(), "section_headings_found_" + tag)
		for heading in headings:
			check((heading as Control).visible == (wh.y >= 300), "section_heading_density_" + tag + "_" + str(heading.get_path()))
		if wh == Vector2i(480, 216):
			check(not row_desc.visible and not panel._scale_slider.accessibility_description.is_empty(), "tiny_hides_secondary_copy_but_retains_accessibility_description")
		else:
			check(row_desc.visible, "setting_description_visible_" + tag)
		panel._scale_slider.grab_focus()
		await frames(4)
		check(root.gui_get_focus_owner() == panel._scale_slider, "scale_slider_focusable_" + tag)
		check(within(panel._scale_slider.get_global_rect(), scroll.get_global_rect()), "focused_slider_fully_scrolls_into_view_" + tag, str(panel._scale_slider.get_global_rect()))
		panel._motion_check.grab_focus()
		await frames(4)
		check(root.gui_get_focus_owner() == panel._motion_check, "motion_toggle_focusable_" + tag)
		check(within(panel._motion_check.get_global_rect(), scroll.get_global_rect()), "focused_toggle_fully_scrolls_into_view_" + tag, str(panel._motion_check.get_global_rect()))
		panel.reset_button.pressed.emit()
		await frames(4)
		var confirm := panel._confirm
		var card := panel._confirm_card
		var cancel := panel.find_child("ResetCancelButton", true, false) as Button
		var accept := panel.find_child("ResetConfirmButton", true, false) as Button
		check(confirm.visible and root.gui_get_focus_owner() == cancel, "reset_focuses_safe_cancel_" + tag)
		check(inside(card.get_global_rect(), canvas) and inside(cancel.get_global_rect(), canvas) and inside(accept.get_global_rect(), canvas), "reset_controls_inside_" + tag, str(card.get_global_rect()))
		if wh.y <= 390:
			check(cancel.size.y * factor >= 43.9 and accept.size.y * factor >= 43.9, "reset_targets_44px_" + tag)
		cancel.pressed.emit()
		await frames(3)
		check(not confirm.visible and root.gui_get_focus_owner() == panel.reset_button, "reset_cancel_restores_focus_" + tag)
		panel.close_button.pressed.emit()
		await frames(3)

	# Return to a desktop window with the same component and verify compact
	# overrides, hidden descriptions and original minimum sizes are restored.
	root.size = Vector2i(1280, 720)
	SettingsManager.ui_scale = 1.0
	SettingsManager.apply_ui_scale()
	await frames(4)
	menu.apply_layout(root.get_visible_rect().size)
	await frames(4)
	check(not panel._menu_readability_short, "resize_restores_desktop_settings_mode")
	check(panel._scale_value.get_theme_font_size("font_size") == base_value_size, "resize_restores_desktop_value_type")
	check(panel._scale_slider.custom_minimum_size == base_slider_min, "resize_restores_desktop_slider_minimum")
	check(row_text.custom_minimum_size == base_min and row_text.size_flags_horizontal == base_flag, "resize_restores_desktop_row_geometry", "before=%s after=%s" % [str(base_min), str(row_text.custom_minimum_size)])
	var description := panel.find_child("Row_ui_scale", true, false).find_child("RowDesc", true, false) as Label
	check(description.visible, "resize_restores_setting_descriptions")
	menu.queue_free()
	await frames(3)
	SettingsManager.ui_scale = old_scale
	SettingsManager.reduce_motion = old_motion
	SettingsManager.apply_ui_scale()
	SettingsManager.save_settings()
	print("RESULT: %d passed, %d failed" % [passed, failed])
	quit(1 if failed > 0 else 0)
