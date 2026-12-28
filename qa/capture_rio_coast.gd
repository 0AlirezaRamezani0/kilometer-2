extends SceneTree

## Preview captures for the extended Rio coast and the new skybox.
## Run (windowed, opengl3):
##   godot --path . --rendering-driver opengl3 --resolution 1280x720 \
##     --script res://qa/capture_rio_coast.gd -- --out=/abs/dir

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
	quit(0)


func _frames(n: int) -> void:
	for _i in range(n):
		await process_frame


func _shot(cam: Camera3D, file_name: String) -> void:
	await _frames(4)
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var path := _out.path_join(file_name + ".png")
	var err := image.save_png(path)
	print("SHOT ", path, " err=", err)


func _run() -> void:
	Engine.time_scale = 3.0
	SettingsManager.load_settings()
	root.size = Vector2i(1280, 720)
	var race := (load("res://scenes/race/rio_race.tscn") as PackedScene).instantiate() as RioRace
	race.test_mode = true
	root.add_child(race)
	var waited := 0
	while not race.built and waited < 2400:
		await process_frame
		waited += 1
	var rig := race.get_node_or_null("VehicleCameraRig")
	if rig != null:
		rig.set_process(false)
		rig.set_physics_process(false)
	var cam := Camera3D.new()
	cam.name = "CoastCamera"
	cam.fov = 62.0
	cam.far = 4000.0
	root.add_child(cam)
	cam.current = true
	var player_car := race.racers[race.get("_player_slot")]["vehicle"] as Node3D
	# Hide HUD layers so the environment is unobstructed.
	race.set_process(false)
	for c in race.get_children():
		if c is CanvasLayer:
			(c as CanvasLayer).visible = false
	# 01: chase view on the coastal boulevard with the sea on the left.
	race.reset_race()
	var fwd := player_car.global_transform.basis.z.normalized()
	fwd.y = 0.0
	fwd = fwd.normalized()
	cam.global_position = player_car.global_position - fwd * 11.0 + Vector3.UP * 3.5
	cam.look_at(player_car.global_position + fwd * 30.0 + Vector3.UP * 1.0, Vector3.UP)
	await _shot(cam, "01_coast_boulevard")
	# 02: from the sea side looking back at the beach, road and city.
	var p := player_car.global_position
	cam.global_position = Vector3(200.0, 14.0, p.z - 40.0)
	cam.look_at(Vector3(90.0, 2.0, p.z - 40.0), Vector3.UP)
	await _shot(cam, "02_beach_from_sea")
	# 03: high wide shot over the coast: beach, sea, sky and horizon.
	cam.global_position = Vector3(230.0, 45.0, 40.0)
	cam.look_at(Vector3(80.0, 2.0, 0.0), Vector3.UP)
	await _shot(cam, "03_coast_wide")
	# 04: looking straight out to sea to show the sky horizon.
	cam.global_position = Vector3(130.0, 6.0, 60.0)
	cam.look_at(Vector3(400.0, 10.0, 60.0), Vector3.UP)
	await _shot(cam, "04_sea_horizon")
	print("RIO COAST CAPTURE DONE")
