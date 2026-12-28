extends SceneTree

## v0.3.5 menu/customization evidence captures (real Godot frames, software rendered).
## Run: xvfb-run -a -s "-screen 0 1920x1080x24" godot --path . --rendering-driver opengl3 \
##   --resolution 1280x720 --script res://qa/capture_menu_v035.gd -- --out=/abs/dir

var _out := ""
var _veh := 0
var _errors := 0

func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.substr(6)
		elif a.begins_with("--veh="):
			_veh = int(a.substr(6))
	if _out.is_empty():
		push_error("Pass -- --out=/absolute/directory")
		quit(2)
		return
	DirAccess.make_dir_recursive_absolute(_out)
	await _run()
	print("MENU CAPTURE COMPLETE; checks failed: ", _errors)
	quit(1 if _errors > 0 else 0)

func _frames(n: int) -> void:
	for _i in range(n):
		await process_frame

func _check(ok: bool, what: String) -> void:
	if not ok:
		_errors += 1
		push_error("capture check failed: " + what)
	else:
		print("CHECK ", what)

func _shot(file_name: String) -> void:
	await _frames(4)
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var path := _out.path_join(file_name + ".png")
	var err := image.save_png(path)
	print("SHOT ", path, " ", image.get_width(), "x", image.get_height(), " err=", err)
	_check(err == OK and image.get_width() > 0, "saved " + file_name)

func _run() -> void:
	SettingsManager.load_settings()
	SettingsManager.set_selected_vehicle(_veh)
	SettingsManager.reset_vehicle_customization(_veh, false)
	root.size = Vector2i(1280, 720)
	var menu := (load("res://scenes/ui/main_menu.tscn") as PackedScene).instantiate() as MainMenu
	root.add_child(menu)
	await _frames(12)
	# 01 main menu: both separate entries visible.
	var custom_entry := menu.find_child("MainCustomButton", true, false) as Button
	var select_entry := menu.find_child("GarageButton", true, false) as Button
	_check(custom_entry != null and custom_entry.is_visible_in_tree() and custom_entry.text == "شخصی‌سازی", "main_menu_customization_entry")
	_check(select_entry != null and select_entry.is_visible_in_tree() and select_entry.text == "انتخاب خودرو", "main_menu_selection_entry")
	await _shot("01_main_menu_v035")
	# 02 vehicle selection: no customization shortcut or coupled tabs anywhere.
	menu.open_garage(0)
	await _frames(10)
	_check(menu.find_child("GarageOpenCustomButton", true, false) == null, "no_customization_shortcut_in_selection")
	_check(menu.find_child("GarageTabs", true, false) == null, "no_coupled_tabs_in_selection")
	await _shot("02_vehicle_selection_v035")
	# 03 customization appearance bottom sheet over the live preview.
	menu.open_customization("menu")
	await _frames(12)
	var panel := menu.find_child("VehicleCustomizationPanel", true, false) as VehicleCustomizationPanel
	_check(panel != null and panel.is_visible_in_tree(), "customization_panel_visible")
	await _shot("03_customization_appearance_v035")
	# 04 paint editor (first appearance category).
	if panel != null:
		panel.open_editor(0, 0)
	await _frames(8)
	await _shot("04_paint_editor_v035")
	# 05 tuning page.
	if panel != null:
		panel.show_category_gallery(false)
		panel.select_sub_tab(1)
	await _frames(8)
	await _shot("05_customization_tuning_v035")
	# 06 origin-aware back: opened from menu, back returns to the main menu.
	var back := menu.find_child("StudioBackButton", true, false) as Button
	_check(back != null and menu.get_customization_origin() == "menu", "studio_back_origin_menu")
	if back != null:
		back.pressed.emit()
	await _frames(8)
	_check(not menu.is_garage_open(), "studio_back_returned_to_main_menu")
	await _shot("06_back_to_main_menu_v035")
