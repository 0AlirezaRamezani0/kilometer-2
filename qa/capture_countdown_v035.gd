extends SceneTree

## Focused v0.3.5 countdown evidence: polls the HUD countdown label and
## captures the first frame it shows a numeral (software rendered, Xvfb).
## Run like capture_race_v035.gd with --out=/abs/dir.

var _out := ""


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.substr(6)
	if _out.is_empty():
		push_error("Pass -- --out=/absolute/directory")
		quit(2)
		return
	DirAccess.make_dir_recursive_absolute(_out)
	await _run()


func _frames(n: int) -> void:
	for _i in range(n):
		await process_frame


func _run() -> void:
	Engine.time_scale = 1.0
	SettingsManager.load_settings()
	root.size = Vector2i(1280, 720)
	var race := (load("res://scenes/race/gauntlet_race.tscn") as PackedScene).instantiate() as GauntletRace
	race.test_mode = true
	root.add_child(race)
	var waited := 0
	while not race.built and waited < 2400:
		await process_frame
		waited += 1
	if not race.built:
		push_error("COUNTDOWN CAPTURE FAIL: race never built")
		quit(1)
		return
	var rig := race.get_node_or_null("VehicleCameraRig")
	if rig != null:
		rig.set_process(false)
		rig.set_physics_process(false)
	var cam := Camera3D.new()
	cam.name = "CaptureCamera"
	cam.fov = 62.0
	cam.far = 3000.0
	root.add_child(cam)
	cam.current = true
	var player_car := race.racers[race.get("_player_slot")]["vehicle"] as Node3D
	race.reset_race()
	race.debug_jump_to_countdown()
	var label := race.get("_countdown_label") as Label
	var guard := 0
	var shown_text := ""
	while guard < 3600:
		await process_frame
		guard += 1
		var fwd := player_car.global_transform.basis.z.normalized()
		fwd.y = 0.0
		fwd = fwd.normalized()
		cam.global_position = player_car.global_position - fwd * 10.0 + Vector3.UP * 3.2
		cam.look_at(player_car.global_position + fwd * 8.0 + Vector3.UP, Vector3.UP)
		cam.current = true
		if label != null and label.visible and label.text != "":
			shown_text = label.text
			break
	print("COUNTDOWN label shown: '", shown_text, "' after frames=", guard)
	await _frames(3)
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var path := _out.path_join("02b_race_countdown_number.png")
	var err := image.save_png(path)
	print("SHOT ", path, " err=", err)
	quit(0 if shown_text != "" and err == OK else 1)
