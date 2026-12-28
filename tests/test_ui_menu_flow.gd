extends SceneTree

## Real menu button -> async loader -> solo -> pause-confirmed return -> LAN
## lobby -> Back. This tests scene callbacks and persistence, not a physical
## network or a human device. Run with an isolated user:// profile.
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

func wait_scene(path: String, limit_ms: int = 30000) -> bool:
	var transition := root.get_node_or_null("SceneTransition")
	var end := Time.get_ticks_msec() + limit_ms
	while Time.get_ticks_msec() < end:
		if current_scene != null and current_scene.scene_file_path == path and transition != null and not transition.is_busy():
			return true
		await process_frame
	return false

func _run() -> void:
	await frames(1)
	SettingsManager.load_settings()
	var old_scale := SettingsManager.ui_scale
	var old_motion := SettingsManager.reduce_motion
	var old_vehicle := SettingsManager.selected_vehicle_index
	var old_config := SettingsManager.get_vehicle_customization(1).duplicate(true)
	SettingsManager.ui_scale = 1.0
	SettingsManager.reduce_motion = true
	SettingsManager.set_selected_vehicle(1)
	var custom := VehicleCustomization.default_config()
	custom["paint_index"] = 3
	SettingsManager.set_vehicle_customization(1, custom, true)
	SettingsManager.apply_ui_scale()
	root.size = Vector2i(1280, 720)
	await frames(2)
	var menu := (load("res://scenes/ui/main_menu.tscn") as PackedScene).instantiate() as MainMenu
	root.add_child(menu)
	current_scene = menu
	await frames(8)
	(menu.find_child("StartDriveButton", true, false) as Button).pressed.emit()
	await frames(3)
	check(menu.is_mode_select_open(), "start_reaches_mode_selector")
	var solo := menu.find_child("SoloModeButton", true, false) as Button
	check(solo != null and solo.is_visible_in_tree() and not solo.disabled, "real_solo_action_is_enabled")
	if solo == null:
		quit(1)
		return
	solo.pressed.emit()
	await frames(2)
	var transition := root.get_node_or_null("SceneTransition")
	check(transition != null and transition.get_active_request().get("path", "") == MainMenu.DRIVING_SCENE_PATH, "solo_uses_real_driving_destination")
	check(current_scene is LoadingScene, "solo_uses_existing_async_loading_scene")
	var ok := await wait_scene(MainMenu.DRIVING_SCENE_PATH)
	check(ok, "solo_reaches_driving_scene", str(current_scene.scene_file_path if current_scene != null else "null"))
	if not ok:
		quit(1)
		return
	check(current_scene.get_node_or_null("EngineeredTestTrack") is DepotMap, "solo_reaches_actual_depot")
	var vehicle := current_scene.get("vehicle") as SaipaVehicleController
	check(vehicle != null and vehicle.vehicle_id == "veh_01_ikco_tara", "selected_vehicle_survives_solo_transition")
	check(int(SettingsManager.get_vehicle_customization(1).get("paint_index", -1)) == 3, "customization_survives_solo_transition")

	# Real pause return asks for confirmation and respects cancellation.
	var hud := current_scene.get_node_or_null("VehicleHud") as VehicleHud
	check(hud != null, "driving_hud_available")
	if hud == null:
		quit(1)
		return
	hud.set_game_paused(true)
	await frames(2)
	var return_button := hud.find_child("PauseMainMenuButton", true, false) as Button
	check(return_button != null and return_button.is_visible_in_tree(), "pause_shows_return_action")
	if return_button == null:
		quit(1)
		return
	return_button.pressed.emit()
	await frames(2)
	var confirm := hud.find_child("PauseConfirmBox", true, false) as Control
	var no := hud.find_child("ConfirmNoButton", true, false) as Button
	var yes := hud.find_child("ConfirmYesButton", true, false) as Button
	check(confirm != null and confirm.visible and root.gui_get_focus_owner() == no, "return_confirmation_focuses_safe_cancel")
	no.pressed.emit()
	await frames(2)
	check(not confirm.visible and hud.is_game_paused, "cancel_return_stays_in_paused_drive")
	return_button.pressed.emit()
	await frames(2)
	yes.pressed.emit()
	ok = await wait_scene("res://scenes/ui/main_menu.tscn")
	check(ok, "confirmed_pause_return_reaches_menu")
	if not ok:
		quit(1)
		return
	check(SettingsManager.selected_vehicle_index == 1 and int(SettingsManager.get_vehicle_customization(1).get("paint_index", -1)) == 3, "menu_return_preserves_vehicle_and_customization")

	menu = current_scene as MainMenu
	(menu.find_child("StartDriveButton", true, false) as Button).pressed.emit()
	await frames(2)
	var race_btn := menu.find_child("RaceModeButton", true, false) as Button
	check(race_btn != null and race_btn.is_visible_in_tree() and not race_btn.disabled, "real_race_action_is_enabled")
	if race_btn == null:
		quit(1)
		return
	race_btn.pressed.emit()
	await frames(2)
	check(transition.get_active_request().get("path", "") == MainMenu.RACE_SCENE_PATH, "race_uses_real_race_destination")
	ok = await wait_scene(MainMenu.RACE_SCENE_PATH)
	check(ok, "race_button_reaches_race_scene", str(current_scene.scene_file_path if current_scene != null else "null"))
	if not ok:
		quit(1)
		return
	var race_scene := current_scene as Node3D
	var waited := 0
	while race_scene != null and not race_scene.get("built") and waited < 1200:
		await process_frame
		waited += 1
	check(race_scene != null and race_scene.get("built") and race_scene.get("racers").size() == 6, "race_scene_builds_six_racers")
	SceneTransitionLayer.go(self, "res://scenes/ui/main_menu.tscn", "بازگشت به منوی اصلی")
	ok = await wait_scene("res://scenes/ui/main_menu.tscn")
	check(ok, "race_return_reaches_menu")
	check(SettingsManager.selected_vehicle_index == 1 and int(SettingsManager.get_vehicle_customization(1).get("paint_index", -1)) == 3, "race_roundtrip_preserves_selection_and_data")

	SettingsManager.set_vehicle_customization(1, old_config, false)
	SettingsManager.selected_vehicle_index = old_vehicle
	SettingsManager.ui_scale = old_scale
	SettingsManager.reduce_motion = old_motion
	SettingsManager.apply_ui_scale()
	SettingsManager.save_settings()
	print("RESULT: %d passed, %d failed" % [passed, failed])
	quit(1 if failed > 0 else 0)
