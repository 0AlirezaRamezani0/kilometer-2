extends SceneTree

## Menu refinement regression: real theme roles, truthful mode copy, modal
## interruption/focus, scale readout and landscape geometry. Run only with an
## isolated user:// profile, as the real settings component saves preferences.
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

func inside(rect: Rect2, canvas: Vector2) -> bool:
	return rect.position.x >= -2.0 and rect.position.y >= -2.0 and rect.end.x <= canvas.x + 2.0 and rect.end.y <= canvas.y + 2.0

func has_callback(sig: Signal, method: StringName) -> bool:
	for entry in sig.get_connections():
		var cb: Callable = entry["callable"]
		if cb.get_method() == method:
			return true
	return false

func key(action: String) -> void:
	var down := InputEventAction.new()
	down.action = action
	down.pressed = true
	Input.parse_input_event(down)
	var up := InputEventAction.new()
	up.action = action
	up.pressed = false
	Input.parse_input_event(up)

func _run() -> void:
	await frames(1)
	SettingsManager.load_settings()
	var old_scale := SettingsManager.ui_scale
	var old_motion := SettingsManager.reduce_motion
	var old_vehicle := SettingsManager.selected_vehicle_index
	SettingsManager.ui_scale = 1.0
	SettingsManager.reduce_motion = true
	SettingsManager.apply_ui_scale()
	SettingsManager.save_settings()
	root.size = Vector2i(1280, 720)
	await frames(3)

	var body := UiTheme.font_body()
	var th := UiTheme.get_theme()
	check(body != null and body.resource_path == UiTheme.FONT_BODY_PATH, "bundled_vazirmatn_body_loaded", str(body.resource_path if body != null else "null"))
	check(th.get_font("font", "BodyLabel") == body and th.get_font("font", "CaptionLabel") == body, "body_and_caption_share_intentional_persian_font")
	check(th.get_font("font", "HeadlineLabel") == UiTheme.font_black() and th.get_font("font", "PrimaryButton") == UiTheme.font_black(), "display_and_primary_retain_estedad")
	check(th.get_font("font", "NumericLabel") == UiTheme.font_changa_xbold(), "technical_numerals_retain_changa")
	for ch in ["پ", "چ", "ژ", "گ", "ی", "ک", "۰", "۹", "A", "9"]:
		check(body != null and body.has_char(ch.unicode_at(0)), "body_glyph_" + ch)
	var rtl := UiTheme.label("Nissan GT-R — مشخصات خودرو", "BodyLabel", true)
	var ltr := UiTheme.ltr_label("192.168.1.2", "CaptionLabel")
	check(rtl.text_direction == Control.TEXT_DIRECTION_RTL and rtl.layout_direction == Control.LAYOUT_DIRECTION_RTL, "mixed_persian_run_has_real_rtl_direction")
	check(ltr.text_direction == Control.TEXT_DIRECTION_LTR and ltr.layout_direction == Control.LAYOUT_DIRECTION_LTR, "ip_run_is_explicit_ltr")
	rtl.free()
	ltr.free()

	var menu := (load("res://scenes/ui/main_menu.tscn") as PackedScene).instantiate() as MainMenu
	root.add_child(menu)
	await frames(8)
	var start := menu.find_child("StartDriveButton", true, false) as Button
	var solo := menu.find_child("SoloModeButton", true, false) as Button
	var race := menu.find_child("RaceModeButton", true, false) as Button
	var back := menu.find_child("ModeCancelButton", true, false) as Button
	var overlay := menu.find_child("ModeSelectOverlay", true, false) as Control
	var dialog := menu.find_child("ModeSelectDialog", true, false) as Control
	check(start != null and solo != null and race != null and back != null and overlay != null and dialog != null, "real_mode_nodes_present")
	if start == null or solo == null or race == null or back == null or overlay == null or dialog == null:
		menu.queue_free()
		print("RESULT: %d passed, %d failed" % [passed, failed])
		quit(1)
		return
	check(has_callback(solo.pressed, &"start_solo_drive"), "solo_button_keeps_real_callback")
	check(has_callback(race.pressed, &"start_race_mode"), "race_button_keeps_real_callback")
	check(has_callback(back.pressed, &"close_mode_select"), "back_button_keeps_real_callback")
	var dialog_text := ""
	for n in dialog.find_children("*", "Label", true, false):
		dialog_text += (n as Label).text + "\n"
	check(dialog_text.contains("محوطهٔ صنعتی") and dialog_text.contains("مسابقه"), "mode_copy_names_actual_map_and_race")
	check(not dialog_text.contains("رکورد") and not dialog_text.contains("بیابان") and not dialog_text.contains("شبکهٔ محلی"), "mode_copy_does_not_advertise_retired_lan")

	# Fast repeated open/close/reopen: no detached tweens, translation or lost focus.
	SettingsManager.reduce_motion = false
	start.grab_focus()
	for i in range(8):
		menu.open_mode_select()
		var first := overlay.get_meta("k2_open_tween") as Tween
		check(menu.is_mode_select_open() and root.gui_get_focus_owner() == solo, "rapid_open_%d_focus" % i)
		menu.open_mode_select()
		check(first != null and not first.is_valid(), "rapid_reopen_%d_replaces_tween" % i)
		menu.close_mode_select()
		check(not overlay.visible and not overlay.has_meta("k2_open_tween") and dialog.offset_transform_position == Vector2.ZERO, "rapid_close_%d_settles" % i)
		check(root.gui_get_focus_owner() == start, "rapid_close_%d_returns_focus" % i)

	# Enable reduced motion during an interrupted entrance, not only beforehand.
	menu.open_mode_select()
	var moving := overlay.get_meta("k2_open_tween") as Tween
	check(dialog.offset_transform_position.y > 0.0, "normal_entrance_has_short_translation")
	SettingsManager.reduce_motion = true
	menu.open_mode_select()
	check(moving != null and not moving.is_valid(), "reduce_motion_interrupt_kills_prior_translation")
	check(dialog.offset_transform_position == Vector2.ZERO and UiTheme.fade_sec(180.0) <= 0.09, "reduced_motion_only_short_fade")
	check(root.gui_get_focus_owner() == solo and not solo.disabled, "reduced_motion_action_immediately_usable")
	SettingsManager.reduce_motion = false
	solo.button_down.emit()
	var press_tween := solo.get_meta("k2_btn_motion_tween") as Tween
	solo.button_up.emit()
	check(press_tween != null and not press_tween.is_valid(), "rapid_button_feedback_replaces_prior_tween")
	SettingsManager.reduce_motion = true
	solo.button_down.emit()
	check(solo.offset_transform_scale == Vector2.ONE, "reduced_motion_button_returns_to_unit_scale")
	menu.close_mode_select()

	# The same interruption handling applies to existing settings, help and quit.
	SettingsManager.reduce_motion = false
	menu._on_settings_pressed()
	var settings_overlay := menu.find_child("MenuSettingsOverlay", true, false) as Control
	check(settings_overlay.visible and settings_overlay.has_meta("k2_open_tween"), "settings_starts_entrance")
	menu._on_settings_back()
	check(not settings_overlay.visible and not settings_overlay.has_meta("k2_open_tween") and menu._settings_panel.offset_transform_position == Vector2.ZERO, "settings_interrupt_settles")
	menu._open_help()
	var info := menu.find_child("InfoOverlay", true, false) as Control
	menu._close_help()
	check(not info.visible and not info.has_meta("k2_open_tween") and menu._info_card.offset_transform_position == Vector2.ZERO, "help_interrupt_settles")
	menu.request_quit()
	var quit_overlay := menu.find_child("QuitConfirmOverlay", true, false) as Control
	(menu.find_child("QuitCancelButton", true, false) as Button).pressed.emit()
	check(not quit_overlay.visible and not quit_overlay.has_meta("k2_open_tween") and menu._quit_card.offset_transform_position == Vector2.ZERO, "quit_interrupt_settles")

	# Scale value is an unbounded percentage of UI scale, unlike 0..1 volume.
	var settings := menu._settings_panel
	for s in [0.85, 1.0, 1.2, 1.5]:
		settings._scale_slider.value = s
		settings.flush_pending()
		var expected := UiTheme.fa_int(int(round(s * 100.0))) + "٪"
		check(settings._scale_value.text == expected and is_equal_approx(SettingsManager.ui_scale, s), "scale_readout_%d" % int(s * 100), settings._scale_value.text)
		settings.refresh_from_settings()
		check(settings._scale_value.text == expected, "scale_refresh_%d" % int(s * 100), settings._scale_value.text)

	SettingsManager.reduce_motion = true
	# Geometry uses real native layout; final_transform converts logical units to
	# window pixels. This is not a physical-touch or safe-area certification.
	for spec in [
		[Vector2i(1280, 720), 0.85],
		[Vector2i(1280, 720), 1.0],
		[Vector2i(844, 390), 0.85],
		[Vector2i(844, 390), 1.2],
		[Vector2i(640, 360), 0.85],
		[Vector2i(640, 360), 1.5],
		[Vector2i(480, 270), 1.5],
		[Vector2i(480, 216), 0.85],
		[Vector2i(480, 216), 1.2],
		[Vector2i(480, 216), 1.5],
		[Vector2i(1024, 768), 1.5],
	]:
		var wh: Vector2i = spec[0]
		var scale: float = spec[1]
		root.size = wh
		SettingsManager.ui_scale = scale
		SettingsManager.apply_ui_scale()
		await frames(4)
		var canvas := root.get_visible_rect().size
		menu.apply_layout(canvas)
		menu.open_mode_select()
		await frames(4)
		var tag := "%dx%d_s%d" % [wh.x, wh.y, int(round(scale * 100))]
		check(inside(dialog.get_global_rect(), canvas), "dialog_inside_" + tag, str(dialog.get_global_rect()) + " canvas=" + str(canvas))
		for b in [solo, race, back]:
			check(b.is_visible_in_tree() and inside(b.get_global_rect(), canvas), "action_inside_" + str(b.name) + "_" + tag, str(b.get_global_rect()))
		var factor := absf(root.get_final_transform().get_scale().y)
		print("  METRIC %s logical=%s factor=%.3f action_px=%.1f" % [tag, str(canvas), factor, solo.size.y * factor])
		if wh.y <= 390:
			check(solo.size.y * factor >= 43.9 and race.size.y * factor >= 43.9 and back.size.y * factor >= 43.9, "actions_at_least_44_rendered_px_" + tag)
			check(dialog.get_global_rect().position.y * factor >= 8.0, "dialog_top_margin_at_least_8_px_" + tag)
		if canvas.y * factor < 540.0:
			var all_hidden := true
			for feature in menu._mode_feature_boxes:
				all_hidden = all_hidden and not feature.visible
			check(all_hidden, "optional_features_hidden_" + tag)
		menu.close_mode_select()
		await frames(2)

	# Resize while the dialog is open: compact affordances must disappear and
	# then return; focus and both real actions remain intact throughout.
	root.size = Vector2i(480, 216)
	SettingsManager.ui_scale = 1.5
	SettingsManager.apply_ui_scale()
	await frames(3)
	menu.apply_layout(root.get_visible_rect().size)
	menu.open_mode_select()
	await frames(3)
	check(not menu._mode_top_rows[0].visible and root.gui_get_focus_owner() == solo, "tiny_open_hides_optional_badges_not_focus")
	root.size = Vector2i(1280, 720)
	SettingsManager.ui_scale = 1.0
	SettingsManager.apply_ui_scale()
	await frames(4)
	menu.apply_layout(root.get_visible_rect().size)
	await frames(3)
	check(menu._mode_top_rows[0].visible and menu._mode_feature_boxes[0].visible, "resize_restores_optional_details")
	check(inside(dialog.get_global_rect(), root.get_visible_rect().size) and root.gui_get_focus_owner() == solo, "resize_keeps_dialog_and_focus")
	check(menu._mode_description_labels[0].get_theme_font_size("font_size") == UiTheme.TYPE_BODY, "resize_restores_desktop_type_size")
	menu.close_mode_select()

	# Exercise GUI's actual directional action dispatch at a representative size.
	root.size = Vector2i(1280, 720)
	SettingsManager.ui_scale = 1.0
	SettingsManager.apply_ui_scale()
	await frames(3)
	menu.apply_layout(root.get_visible_rect().size)
	start.grab_focus()
	menu.open_mode_select()
	await frames(3)
	key("ui_left")
	await frames(3)
	check(root.gui_get_focus_owner() == race, "keyboard_left_reaches_race", str(root.gui_get_focus_owner()))
	key("ui_right")
	await frames(3)
	check(root.gui_get_focus_owner() == solo, "keyboard_right_returns_to_solo", str(root.gui_get_focus_owner()))
	key("ui_cancel")
	await frames(3)
	check(not menu.is_mode_select_open() and root.gui_get_focus_owner() == start, "keyboard_cancel_closes_and_restores_focus")

	menu.queue_free()
	await frames(4)
	SettingsManager.ui_scale = old_scale
	SettingsManager.reduce_motion = old_motion
	SettingsManager.selected_vehicle_index = old_vehicle
	SettingsManager.apply_ui_scale()
	SettingsManager.save_settings()
	print("RESULT: %d passed, %d failed" % [passed, failed])
	quit(1 if failed > 0 else 0)
