extends SceneTree

## Kilometer 2 — V6 UI/UX redesign evidence harness (dev-only, export-excluded).
## Runs the REAL scenes under Xvfb + OpenGL3 with deterministic settings so the
## untouched baseline and the redesigned build produce matched before/after pairs.
##
## Usage:
##   xvfb-run -a -s "-screen 0 2560x1440x24" godot --path . --audio-driver Dummy \
##     --script res://tools/capture_v6_evidence.gd --rendering-driver opengl3 -- \
##     --out=/abs/dir --profile=full [--res=1280x720] [--scale=1.0] [--device=keyboard]
##
## Also writes geometry_audit.json with off-screen / text-overflow measurements.

var out_dir := ""
var profile := "full"
var res_filter: PackedStringArray = []
var only: PackedStringArray = []
var ui_scale := 1.0
var device := "keyboard"
var audit: Array = []
var shot_count := 0


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_dir = a.substr(6)
		elif a.begins_with("--profile="):
			profile = a.substr(10)
		elif a.begins_with("--res="):
			res_filter = a.substr(6).split(",")
		elif a.begins_with("--only="):
			only = a.substr(7).split(",")
		elif a.begins_with("--scale="):
			ui_scale = float(a.substr(8))
		elif a.begins_with("--device="):
			device = a.substr(9)
	if out_dir.is_empty():
		push_error("capture_v6_evidence: pass -- --out=/abs/dir")
		quit(2)
		return
	DirAccess.make_dir_recursive_absolute(out_dir)
	call_deferred("_run")


func _want(group: String) -> bool:
	return only.is_empty() or only.has(group)


func _step(frames: int, render: bool = false) -> void:
	if not render:
		RenderingServer.viewport_set_update_mode(root.get_viewport_rid(), RenderingServer.VIEWPORT_UPDATE_DISABLED)
	for _i in range(frames):
		await physics_frame
	RenderingServer.viewport_set_update_mode(root.get_viewport_rid(), RenderingServer.VIEWPORT_UPDATE_ALWAYS)
	await process_frame
	await process_frame


func _set_size(res: Vector2i, scale: float) -> void:
	DisplayServer.window_set_size(res)
	root.size = res
	SettingsManager.ui_scale = scale
	SettingsManager.apply_ui_scale()
	await _step(6, true)


func _press(node: Node, child_name: String) -> bool:
	var b := node.find_child(child_name, true, false) as BaseButton
	if b == null or not b.is_visible_in_tree():
		print("  (skip missing: %s)" % child_name)
		return false
	b.pressed.emit()
	return true


func _audit_tree(tag: String, res: Vector2i) -> void:
	var vp_rect := Rect2(Vector2.ZERO, root.get_visible_rect().size)
	var offscreen: Array = []
	var overflow: Array = []
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		for c in n.get_children():
			stack.push_back(c)
		if not (n is Control):
			continue
		var c := n as Control
		if not c.is_visible_in_tree():
			continue
		var r := c.get_global_rect()
		if (c is BaseButton or c is LineEdit or c is HSlider) and r.size.x > 2.0 and r.size.y > 2.0:
			# Ignore cards inside a horizontal carousel/scroll where clipping by the scroll viewport is intentional.
			var in_scroll := false
			var p := c.get_parent()
			while p != null:
				if p is ScrollContainer or p.name == "VehicleCarousel":
					in_scroll = true
					break
				p = p.get_parent()
			if not in_scroll:
				if r.position.x < -1.5 or r.position.y < -1.5 or r.end.x > vp_rect.end.x + 1.5 or r.end.y > vp_rect.end.y + 1.5:
					offscreen.append({"path": str(root.get_path_to(c)), "rect": [r.position.x, r.position.y, r.size.x, r.size.y]})
		if c is Label:
			var l := c as Label
			if not l.text.is_empty() and l.autowrap_mode == TextServer.AUTOWRAP_OFF and not l.clip_text:
				var min_w := l.get_minimum_size().x
				if min_w > l.size.x + 2.0:
					overflow.append({"path": str(root.get_path_to(l)), "text": l.text.left(48), "min_w": snappedf(min_w, 0.1), "w": snappedf(l.size.x, 0.1)})
	if not offscreen.is_empty() or not overflow.is_empty():
		audit.append({
			"shot": tag,
			"res": [res.x, res.y],
			"scale": ui_scale,
			"offscreen_controls": offscreen,
			"label_overflow": overflow,
		})


func _shot(res: Vector2i, name: String, clear_focus: bool = true) -> void:
	if clear_focus:
		root.gui_release_focus()
	await _step(3, true)
	RenderingServer.viewport_set_update_mode(root.get_viewport_rid(), RenderingServer.VIEWPORT_UPDATE_ALWAYS)
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	var scale_tag := "" if is_equal_approx(ui_scale, 1.0) else ("_s%d" % int(round(ui_scale * 100.0)))
	var dev_tag := "" if device == "keyboard" else ("_" + device)
	var fname := "%dx%d%s%s_%s.png" % [res.x, res.y, scale_tag, dev_tag, name]
	var path := out_dir.path_join(fname)
	var err := img.save_png(path)
	shot_count += 1
	_audit_tree(fname, res)
	print("SHOT %s err=%d (%dx%d)" % [fname, err, img.get_width(), img.get_height()])


func _configure_settings() -> void:
	SettingsManager.reset_to_defaults()
	for i in range(VehicleCatalog.get_count()):
		SettingsManager.reset_vehicle_customization(i, false)
	SettingsManager.reduce_motion = true
	SettingsManager.graphics_tier = 1
	SettingsManager.steer_mode = 0
	SettingsManager.show_touch_controls = true
	SettingsManager.show_perf = false
	SettingsManager.fullscreen = false
	SettingsManager.ui_scale = ui_scale
	SettingsManager.set_selected_vehicle(0)
	match device:
		"gamepad":
			InputDeviceManager.current_mode = InputDeviceManager.Mode.GAMEPAD
		"touch":
			InputDeviceManager.current_mode = InputDeviceManager.Mode.TOUCH
		_:
			InputDeviceManager.current_mode = InputDeviceManager.Mode.KEYBOARD_MOUSE
	SettingsManager.apply_ui_scale()


func _capture_menu_flow(res: Vector2i, full: bool) -> void:
	SettingsManager.set_selected_vehicle(0)
	var menu := (load("res://scenes/ui/main_menu.tscn") as PackedScene).instantiate() as MainMenu
	root.add_child(menu)
	await _step(30, true)
	await _shot(res, "01_showroom", false)
	if full:
		await _shot(res, "01b_showroom_unfocused", true)
		menu._show_vehicle(2, false)
		await _step(12, true)
		await _shot(res, "02_showroom_megan")
		menu._show_vehicle(0, false)
		await _step(8, true)

	# Mode selection modal
	menu.open_mode_select()
	await _step(10, true)
	await _shot(res, "03_mode_select")
	menu.close_mode_select()
	await _step(4, true)

	# Unified garage: vehicle rail + customization studio
	menu.open_garage(0)
	await _step(14, true)
	await _shot(res, "04_garage_rail")
	if full:
		menu._carousel.scroll_to_index(3, false)
		await _step(8, true)
		await _shot(res, "04b_garage_rail_scrolled")
		menu._carousel.scroll_to_index(0, false)
		await _step(6, true)

	menu.open_garage(1)
	await _step(14, true)
	await _shot(res, "05_studio_gallery_visual")
	var panel := menu.find_child("VehicleCustomizationPanel", true, false) as VehicleCustomizationPanel
	if panel != null:
		if full:
			panel.open_editor(0, 0)
			await _step(8, true)
			await _shot(res, "06_studio_paint")
			panel.open_editor(0, 1)
			await _step(8, true)
			await _shot(res, "07_studio_material")
			panel.open_editor(0, 2)
			await _step(8, true)
			await _shot(res, "08_studio_rims")
			panel.open_editor(0, 3)
			await _step(8, true)
			await _shot(res, "09_studio_stance")
			panel.select_sub_tab(1)
			panel.show_category_gallery(false)
			await _step(8, true)
			await _shot(res, "10_studio_gallery_tuning")
			panel.open_editor(1, 0)
			await _step(8, true)
			await _shot(res, "11_studio_tuning_engine")
			var saved_cfg: Dictionary = (panel.get("_config") as Dictionary).duplicate(true)
			var veh_idx := int(panel.get("_vehicle_index"))
			# Reset is disabled until the build differs from factory: dirty paint first
			# so shot 12 captures the real guarded confirmation, then restore factory.
			panel.call("_set_field", "paint_index", 5)
			await _step(4, true)
			panel._request_reset()
			await _step(6, true)
			await _shot(res, "12_studio_reset_confirm")
			panel._cancel_reset()
			SettingsManager.reset_vehicle_customization(veh_idx, false)
			panel.bind_vehicle(veh_idx, saved_cfg)
			panel.select_sub_tab(0)
			panel.show_category_gallery(false)
			await _step(6, true)
		else:
			panel.open_editor(0, 1)
			await _step(8, true)
			await _shot(res, "05b_studio_material")
			panel.show_category_gallery(false)
			await _step(4, true)
	menu.close_garage()
	await _step(6, true)

	# Settings modal (5 tabs + reset confirmation)
	if _press(menu, "MenuSettingsButton"):
		await _step(10, true)
		await _shot(res, "13_settings_display")
		var sp := menu.find_child("MenuSettingsPanel", true, false) as SettingsPanel
		if sp != null:
			if full:
				for t in range(1, sp.tab_count()):
					sp._select_tab(t)
					await _step(6, true)
					await _shot(res, "13_settings_tab%d" % t)
			else:
				sp._select_tab(1)
				await _step(6, true)
				await _shot(res, "13b_settings_audio")
				sp._select_tab(0)
				await _step(4, true)
			_press(sp, "SettingsResetButton")
			await _step(6, true)
			await _shot(res, "13c_settings_reset_confirm")
			_press(sp, "ResetCancelButton")
			await _step(4, true)
		_press(menu, "MenuSettingsBackButton")
		await _step(4, true)

	# Help modal (3 device tabs + scrolled credits)
	if _press(menu, "HelpButton"):
		await _step(8, true)
		await _shot(res, "14_help_keyboard")
		var tabs := menu.find_child("HelpDeviceTabs", true, false) as SettingsPanel.Segmented
		if full and tabs != null:
			tabs.select(1)
			menu._fill_help(1)
			await _step(6, true)
			await _shot(res, "14b_help_gamepad")
			tabs.select(2)
			menu._fill_help(2)
			await _step(6, true)
			await _shot(res, "14c_help_touch")
			var hscroll := menu.find_child("HelpScroll", true, false) as ScrollContainer
			if hscroll != null:
				hscroll.scroll_vertical = 10000
				await _step(6, true)
				await _shot(res, "14d_help_credits")
		_press(menu, "CloseInfoButton")
		await _step(4, true)

	# Quit confirmation
	if _press(menu, "QuitButton"):
		await _step(8, true)
		await _shot(res, "15_quit_confirm")
		_press(menu, "QuitCancelButton")
		await _step(4, true)

	menu.queue_free()
	await _step(4, true)


func _capture_lan(res: Vector2i, full: bool) -> void:
	var lobby := (load("res://scenes/multiplayer/lan_lobby.tscn") as PackedScene).instantiate()
	root.add_child(lobby)
	await _step(20, true)
	await _shot(res, "16_lan_lobby")
	if full:
		var ip := lobby.find_child("IpField", true, false) as LineEdit
		if ip != null:
			ip.text = "999.abc"
			_press(lobby, "JoinRoom")
			await _step(6, true)
			await _shot(res, "16b_lan_ip_error")
	lobby.queue_free()
	await _step(4, true)


func _capture_hud(res: Vector2i, full: bool) -> void:
	SettingsManager.set_selected_vehicle(2)
	var main := (load("res://scenes/main/main_driving_template.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await _step(40)
	var hud: VehicleHud = main.hud
	var car: SaipaVehicleController = main.vehicle
	car.read_desktop_input = false
	await _shot(res, "17_hud_start")
	hud.btn_throttle.set_simulated_press(true)
	await _step(110)
	await _shot(res, "18_hud_speed")
	hud.btn_throttle.set_simulated_press(false)
	await _step(20)
	if full:
		hud.steer_ui_mode = VehicleHud.SteerUiMode.WHEEL
		await _step(6, true)
		await _shot(res, "19_hud_wheel")
		hud.steer_ui_mode = VehicleHud.SteerUiMode.ANALOG_BAR
		await _step(6, true)
		await _shot(res, "20_hud_analog")
		hud.steer_ui_mode = VehicleHud.SteerUiMode.BUTTONS
		await _step(4, true)
		if _press(hud, "UtilityTrayButton"):
			await _step(8, true)
			await _shot(res, "21_hud_tools")
			if _press(hud, "QuickSettingsButton"):
				await _step(8, true)
				await _shot(res, "22_hud_quick_settings")
				if not _press(hud, "QuickSettingsCloseButton"):
					_press(hud, "QuickSettingsButton")
				await _step(4, true)
			hud._close_tray()
			await _step(4, true)
		hud.show_toast("نمونهٔ پیام بازخورد")
		await _step(5, true)
		await _shot(res, "23_hud_toast")
		hud.enter_photo_mode()
		await _step(6, true)
		await _shot(res, "24_hud_photo_mode")
		hud.exit_photo_mode()
		await _step(4, true)
	hud.set_game_paused(true)
	await _step(10, true)
	await _shot(res, "25_pause_menu")
	if _press(hud, "PauseSettingsButton"):
		await _step(10, true)
		await _shot(res, "26_pause_settings")
		_press(hud, "PauseSettingsBackButton")
		await _step(4, true)
	if full and _press(hud, "PauseMainMenuButton"):
		await _step(8, true)
		await _shot(res, "27_pause_confirm_menu")
		_press(hud, "ConfirmNoButton")
		await _step(4, true)
	hud.set_game_paused(false)
	await _step(4, true)
	main.queue_free()
	await _step(4, true)


func _run() -> void:
	_configure_settings()
	var matrix: Array[Vector2i] = [Vector2i(1280, 720)]
	if not res_filter.is_empty() and profile != "responsive":
		matrix.clear()
		for rs in res_filter:
			var xy := rs.split("x")
			if xy.size() == 2:
				matrix.append(Vector2i(int(xy[0]), int(xy[1])))
	if profile == "responsive":
		matrix = [
			Vector2i(844, 390),   # ~19.5:9 small landscape phone
			Vector2i(1920, 1080), # FHD desktop 16:9
			Vector2i(2340, 1080), # 19.5:9 Android phone
			Vector2i(1024, 768),  # 4:3
			Vector2i(2560, 1080), # 21:9 ultrawide
			Vector2i(1280, 800),  # 16:10 tablet
		]
	for res in matrix:
		if not res_filter.is_empty() and not res_filter.has("%dx%d" % [res.x, res.y]):
			continue
		var full := profile == "full"
		var scale := ui_scale
		if profile == "responsive" and (res == Vector2i(2340, 1080)):
			scale = maxf(ui_scale, 1.2)
			ui_scale = scale
		await _set_size(res, scale)
		if _want("menu"):
			await _capture_menu_flow(res, full)
		if _want("lan") and (full or res == Vector2i(844, 390) or res == Vector2i(2340, 1080) or res == Vector2i(1920, 1080)):
			await _capture_lan(res, full)
		if _want("hud") and (full or res == Vector2i(844, 390) or res == Vector2i(2340, 1080) or res == Vector2i(1920, 1080)):
			await _capture_hud(res, full)
	var f := FileAccess.open(out_dir.path_join("geometry_audit.json"), FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify({"shots": shot_count, "issues": audit}, "  "))
		f.close()
	print("CAPTURE_V6 DONE: %d shots, %d geometry findings" % [shot_count, audit.size()])
	quit(0)
