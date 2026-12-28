extends SceneTree

## Rio race evidence captures (real Godot frames, software rendered under
## Xvfb/llvmpipe — diagnostic proof only, never GPU/phone evidence).
## Run: xvfb-run -a -s "-screen 0 1920x1080x24" godot --path . \
##   --rendering-driver opengl3 --resolution 1280x720 \
##   --script res://qa/capture_rio_race.gd -- --out=/abs/dir

var _out := ""
var _errors := 0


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
	print("RIO RACE CAPTURE COMPLETE; checks failed: ", _errors)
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


func _chase(cam: Camera3D, car: Node3D, back_m: float, up_m: float, ahead_m: float) -> void:
	var fwd := car.global_transform.basis.z.normalized()
	fwd.y = 0.0
	if fwd.length() < 0.001:
		fwd = Vector3.FORWARD
	fwd = fwd.normalized()
	cam.global_position = car.global_position - fwd * back_m + Vector3.UP * up_m
	cam.look_at(car.global_position + fwd * ahead_m + Vector3.UP * 1.0, Vector3.UP)
	cam.current = true


func _find_direct(node: Node, target: String) -> Node:
	for c in node.get_children():
		if str(c.name) == target:
			return c
	return null


func _run() -> void:
	Engine.time_scale = 3.0
	SettingsManager.load_settings()
	root.size = Vector2i(1280, 720)
	var packed := load("res://scenes/race/rio_race.tscn") as PackedScene
	_check(packed != null, "race_scene_loads")
	if packed == null:
		return
	var race := packed.instantiate() as RioRace
	race.test_mode = true
	race.debug_enabled = true
	root.add_child(race)
	var waited := 0
	while not race.built and waited < 2400:
		await process_frame
		waited += 1
	_check(race.built and race.racers.size() == 6, "race_built_six_racers")
	if not race.built:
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
	_check(player_car != null, "player_car_found")

	# 01 grid + debug overlay (ribbon, centreline, lanes, walls).
	race.reset_race()
	_chase(cam, player_car, 12.0, 4.5, 8.0)
	await _shot("01_race_grid_debug")

	# 02 countdown number over the grid.
	race.debug_jump_to_countdown()
	_chase(cam, player_car, 10.0, 3.2, 8.0)
	await _frames(24)
	_chase(cam, player_car, 10.0, 3.2, 8.0)
	await _shot("02_race_countdown")

	# 03 racing HUD + minimap while the test driver laps.
	var guard := 0
	while race.phase != RioRace.Phase.RACING and guard < 3600:
		await process_frame
		guard += 1
	guard = 0
	while race.race_clock < 10.0 and guard < 4800:
		await process_frame
		_chase(cam, player_car, 9.5, 3.0, 7.0)
		guard += 1
	_check(race.phase == RioRace.Phase.RACING, "racing_phase_reached")
	_chase(cam, player_car, 9.5, 3.0, 7.0)
	await _shot("03_race_hud_minimap")

	# 05 collision inspector: top-down over the whole loop, HUD + debug off.
	var acc := Vector3.ZERO
	for pt in RioTrackData.centreline_points():
		acc += pt
	acc /= float(maxi(RioTrackData.centreline_points().size(), 1))
	# freeze the race so the HUD keeps the hidden state (no refresh overwrite)
	race.set_process(false)
	race.set_physics_process(false)
	var hud := _find_direct(race, "RaceHud") as CanvasLayer
	var vh := _find_direct(race, "VehicleHud") as CanvasLayer
	if hud != null:
		hud.visible = false
	if vh != null:
		vh.visible = false
	# hide debug lines (centreline + wall overlays)
	for c in race.get_children():
		if c is MeshInstance3D and str(c.name) == "RaceDebugLines":
			c.visible = false
	await _frames(8)
	cam.fov = 46.0
	cam.far = 1600.0
	cam.global_position = Vector3(acc.x, 640.0, acc.z)
	cam.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	await _shot("05_collision_topdown")

	print("RIO RACE CAPTURE DONE")
