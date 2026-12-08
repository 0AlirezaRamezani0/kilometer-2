extends SceneTree

## Targeted, source-rendered evidence for Studio button/text layout.
## Use isolated XDG data/config/cache directories; this script changes settings.
## xvfb-run -a -s '-screen 0 1920x1080x24' godot --path . --audio-driver Dummy \
##   --rendering-method gl_compatibility --script res://qa/capture_button_fix.gd -- --out=/tmp/k2-buttons
var _out := ""
var _errors := 0
var _menu: MainMenu
var _panel: VehicleCustomizationPanel

func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out = arg.substr(6)
	if _out.is_empty():
		push_error("Pass -- --out=/absolute/directory")
		quit(2)
		return
	DirAccess.make_dir_recursive_absolute(_out)
	await _run()
	print("BUTTON CAPTURE COMPLETE; checks failed: ", _errors)
	quit(1 if _errors > 0 else 0)

func frames(n: int) -> void:
	for _i in range(n):
		await process_frame

func verify(ok: bool, label: String) -> void:
	if ok:
		print("CHECK ", label)
	else:
		_errors += 1
		push_error("capture check failed: " + label)

func shot(name: String) -> void:
	await frames(3)
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var path := _out.path_join(name + ".png")
	var err := image.save_png(path)
	verify(err == OK, "saved " + name)
	print("SHOT ", path, " ", image.get_width(), "x", image.get_height(), " err=", err)

func size_window(w: int, h: int, scale: float) -> void:
	SettingsManager.ui_scale = scale
	SettingsManager.apply_ui_scale()
	DisplayServer.window_set_size(Vector2i(w, h))
	root.size = Vector2i(w, h)
	await frames(8)
	_menu.apply_layout(root.get_visible_rect().size)
	await frames(5)

func hover(button: BaseButton) -> void:
	var pos := root.get_final_transform() * button.get_global_rect().get_center()
	var e := InputEventMouseMotion.new()
	e.position = pos
	e.global_position = pos
	Input.parse_input_event(e)

func click(button: BaseButton) -> void:
	if button == null or not button.is_visible_in_tree() or button.disabled:
		verify(false, "pointer target exists and is enabled")
		return
	var pos := root.get_final_transform() * button.get_global_rect().get_center()
	hover(button)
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

func inside(inner: Rect2, outer: Rect2) -> bool:
	return inner.position.x >= outer.position.x - 1.0 and inner.position.y >= outer.position.y - 1.0 and inner.end.x <= outer.end.x + 1.0 and inner.end.y <= outer.end.y + 1.0

func blue_vehicle(label: String) -> void:
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var header := _menu.find_child("StudioTopNav", true, false) as Control
	var t := root.get_final_transform()
	var top := clampi(roundi((t * Vector2(0, header.get_global_rect().end.y)).y), 0, image.get_height())
	var bottom := clampi(roundi((t * Vector2(0, _panel.get_global_rect().position.y)).y), top, image.get_height())
	var count := 0
	for y in range(top, bottom):
		for x in range(roundi(image.get_width() * 0.2), roundi(image.get_width() * 0.8)):
			var c := image.get_pixel(x, y)
			if c.b > 0.255 and c.b > c.r * 1.4 and c.b > c.g * 1.2:
				count += 1
	verify(count >= 100, label + " rendered blue pixels=" + str(count))

func _run() -> void:
	SettingsManager.load_settings()
	SettingsManager.reduce_motion = true
	SettingsManager.graphics_tier = 1
	SettingsManager.set_selected_vehicle(0)
	SettingsManager.reset_vehicle_customization(0, false)
	await size_window_initial()
	_menu = (load("res://scenes/ui/main_menu.tscn") as PackedScene).instantiate() as MainMenu
	root.add_child(_menu)
	await frames(35)
	_menu.open_garage(1)
	await frames(16)
	_panel = _menu.find_child("VehicleCustomizationPanel", true, false) as VehicleCustomizationPanel
	verify(_panel != null and _panel.is_visible_in_tree(), "studio open")
	await size_window(1280, 720, 1.0)
	click(_panel.find_child("PaintSwatch7", true, false) as Button)
	await frames(5)
	verify(int(SettingsManager.get_vehicle_customization(0)["paint_index"]) == 7, "paint applies by pointer")
	await shot("01_1280x720_paint")
	var back := _menu.find_child("StudioBackButton", true, false) as Button
	SettingsManager.reduce_motion = false
	hover(back)
	await create_timer(0.3).timeout
	await frames(5)
	verify(back.is_hovered() and back.offset_transform_scale.x > 1.005, "back button receives animated hover")
	await shot("02_1280x720_back_hover")
	SettingsManager.reduce_motion = true
	var visual := _panel.find_child("AppearanceCategoryTabs", true, false) as SettingsPanel.Segmented
	click(visual.get_button(1))
	await frames(4)
	await shot("03_1280x720_finish_buttons")

	await size_window(844, 390, 1.2)
	_panel.select_sub_tab(1)
	_panel.call("_select_tuning_category", 0)
	await frames(4)
	var engine := _panel.find_child("EngineTuneSegmented", true, false) as SettingsPanel.Segmented
	click(engine.get_button(2))
	await frames(4)
	verify(int(SettingsManager.get_vehicle_customization(0)["engine_level"]) == 2, "engine applies by pointer")
	await shot("04_844x390_120_engine")
	click(_panel.find_child("CustomResetButton", true, false) as Button)
	await frames(3)
	verify((_panel.find_child("ResetConfirmation", true, false) as Control).visible, "reset confirmation visible")
	await shot("05_844x390_120_reset")
	click(_panel.find_child("CustomResetCancel", true, false) as Button)
	await frames(3)
	verify(int(SettingsManager.get_vehicle_customization(0)["engine_level"]) == 2, "reset cancel keeps changes")

	await size_window(640, 360, 1.5)
	_panel.select_sub_tab(0)
	_panel.call("_select_visual_category", 3)
	await frames(4)
	var height := _panel.find_child("RideHeightSegmented", true, false) as SettingsPanel.Segmented
	var height_scroll := _panel.find_child("AppearanceHeightCardScroll", true, false) as ScrollContainer
	height_scroll.ensure_control_visible(height.get_button(2))
	await frames(3)
	click(height.get_button(2))
	await frames(3)
	verify(int(SettingsManager.get_vehicle_customization(0)["ride_height_index"]) == 2, "height applies by pointer")
	await shot("06_640x360_150_height")

	await size_window(512, 320, 1.5)
	_panel.call("_select_visual_category", 1)
	await frames(4)
	var finish := _panel.find_child("FinishSegmented", true, false) as SettingsPanel.Segmented
	var finish_scroll := _panel.find_child("AppearanceFinishCardScroll", true, false) as ScrollContainer
	finish_scroll.ensure_control_visible(finish.get_button(0))
	await frames(3)
	await shot("07_512x320_150_finish")
	await blue_vehicle("compact preview")

	await size_window(480, 270, 1.5)
	_panel.call("_select_visual_category", 3)
	await frames(4)
	height_scroll.ensure_control_visible(height.get_button(1))
	await frames(3)
	verify(inside(height.get_button(1).get_global_rect(), height_scroll.get_global_rect()), "short window height button fully visible")
	await shot("08_480x270_150_height")

	await size_window(480, 216, 1.5)
	_panel.call("_select_visual_category", 1)
	await frames(4)
	var tint := _panel.find_child("TintSegmented", true, false) as SettingsPanel.Segmented
	finish_scroll.ensure_control_visible(tint.get_button(3))
	await frames(3)
	verify(inside(tint.get_button(3).get_global_rect(), finish_scroll.get_global_rect()), "very short window scrolled button fully visible")
	click(tint.get_button(3))
	await frames(3)
	verify(int(SettingsManager.get_vehicle_customization(0)["tint_index"]) == 3, "very short window pointer sets tint")
	await shot("09_480x216_150_scrolled_tint")

	click(_panel.find_child("CustomResetButton", true, false) as Button)
	await frames(3)
	var short_confirm := _panel.find_child("ResetConfirmation", true, false) as Control
	var short_cancel := _panel.find_child("CustomResetCancel", true, false) as Button
	var short_yes := _panel.find_child("CustomResetConfirm", true, false) as Button
	verify(short_confirm.visible and inside(short_cancel.get_global_rect(), _panel.get_global_rect()) and inside(short_yes.get_global_rect(), _panel.get_global_rect()) and not short_cancel.get_global_rect().intersects(short_yes.get_global_rect()), "very short reset controls separate and inside dock")
	var short_editor := _panel.find_child("StudioEditorRow", true, false) as Control
	var short_note := _panel.find_child("CompactResetNote", true, false) as Label
	verify(not short_editor.visible and short_note.visible, "very short reset hides partly scrolled background")
	await shot("10_480x216_150_reset")
	click(short_cancel)
	await frames(3)
	verify(not short_confirm.visible and short_editor.visible and int(SettingsManager.get_vehicle_customization(0)["tint_index"]) == 3, "very short reset cancel preserves tint and restores editor")

func size_window_initial() -> void:
	SettingsManager.ui_scale = 1.0
	SettingsManager.apply_ui_scale()
	DisplayServer.window_set_size(Vector2i(1280, 720))
	root.size = Vector2i(1280, 720)
	await frames(8)
