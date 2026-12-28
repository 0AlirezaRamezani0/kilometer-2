extends SceneTree

## Round-3 verification frames. Deliberately small: this sandbox has 2 GB of RAM
## and renders with Mesa llvmpipe in software, so six fully modelled catalog cars
## on the whole Rio package cannot be rendered at 1080p here without swapping.
## The frames are therefore 960x540 with the game's low graphics tier, and they
## exist to prove *composition* (start line, grid behind the banner, lighting
## balance, collider/hull alignment), not to be beauty shots.
##
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --path . \
##     --rendering-driver opengl3 --resolution 960x540 \
##     --script res://qa/k2g_caps_r3.gd -- --out=/abs/dir [--only=grid]

var _out := ""
var _only := ""
var _full := false   ## --full: real quality (shadows/SSAO/adjustment) for look checks
var _errors := 0
var _race: Node3D


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.substr(6)
		elif a.begins_with("--only="):
			_only = a.substr(7)
		elif a == "--full":
			_full = true
	if _out.is_empty():
		push_error("pass -- --out=/absolute/dir")
		quit(2)
		return
	DirAccess.make_dir_recursive_absolute(_out)
	await _run()
	print("K2G_CAPS_DONE errors=", _errors)
	quit(1 if _errors > 0 else 0)


func _t() -> int:
	return Time.get_ticks_msec()


func _shot(file_name: String) -> void:
	for i in range(2):
		await process_frame
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	var path := _out.path_join(file_name + ".png")
	var err := img.save_png(path)
	print("SHOT ", path, " ", img.get_width(), "x", img.get_height(), " err=", err, " t=", _t())
	if err != OK or img.get_width() == 0:
		_errors += 1


func _cam(pos: Vector3, look: Vector3, fov: float) -> Camera3D:
	var c := Camera3D.new()
	c.fov = fov
	c.near = 0.05
	c.far = 6000.0
	root.add_child(c)
	c.global_position = pos
	c.look_at(look, Vector3.UP)
	c.current = true
	return c


func _want(tag: String) -> bool:
	if _only == "look":
		return tag in ["grid", "banner", "car", "run"]
	return _only.is_empty() or _only == tag


func _run() -> void:
	print("CAPS start t=", _t())
	var packed := load("res://scenes/race/rio_race.tscn") as PackedScene
	_race = packed.instantiate() as Node3D
	_race.set("test_mode", not _full)
	root.add_child(_race)
	var waited := 0
	while not bool(_race.get("built")) and waited < 2400:
		await process_frame
		waited += 1
	print("CAPS built=", _race.get("built"), " t=", _t())
	# The chase frame must keep the real game camera rig alive.
	if _only != "chase":
		var rig := _race.get("_camera_rig") as Node
		if rig != null:
			rig.queue_free()
			_race.set("_camera_rig", null)
	var hud := _race.get("_hud") as CanvasLayer
	if hud != null:
		hud.visible = false
	for i in range(4):
		await process_frame

	var start := float(_race.get("_start_progress"))
	# Freeze the field on the grid: in test_mode the AI launches immediately, so
	# an unfrozen frame is a frame of a moving race, not of the grid.
	for r in (_race.get("racers") as Array):
		var v := r["vehicle"] as SaipaVehicleController
		if v != null:
			v.freeze = true
	_race.call("reset_race")
	for i in range(4):
		await process_frame
	var racers: Array = _race.get("racers")
	var player: Node3D = null
	var player_prog := -1.0
	for r in racers:
		if bool(r["is_player"]):
			player = r["vehicle"] as Node3D
			player_prog = float(r["slot_progress"])
	print("CAPS grid: player_slot_progress=", player_prog, " start=", start)

	# 1. the grid, seen from behind the field: the START/FINISH banner must be
	#    the first thing in front of the cars.
	if _want("grid"):
		var pose := RioTrackData.pose_at(start - 42.0, 0.0)
		var fwd := -pose.basis.z
		fwd.y = 0.0
		fwd = fwd.normalized()
		var aim := RioTrackData.pose_at(start - 4.0, 0.0)
		var c := _cam(pose.origin + Vector3.UP * 5.0, aim.origin + Vector3.UP * 2.2, 64.0)
		await _shot("01_grid_behind_field")
		c.queue_free()
	# 2. the banner itself, from the road
	if _want("banner"):
		var pose2 := RioTrackData.pose_at(start - 26.0, 0.0)
		var f2 := -pose2.basis.z
		f2.y = 0.0
		f2 = f2.normalized()
		var aim2 := RioTrackData.pose_at(start + 3.0, 0.0)
		var c2 := _cam(pose2.origin + Vector3.UP * 3.2, aim2.origin + Vector3.UP * 2.6, 58.0)
		await _shot("02_start_banner")
		c2.queue_free()
	# 3. player car close-up: hull coverage + wheel contact
	if _want("car") and player != null:
		var prog: float = player_prog
		var pose3 := RioTrackData.pose_at(prog - 7.0, 2.6)
		var c3 := _cam(pose3.origin + Vector3.UP * 2.0, player.global_position + Vector3.UP * 0.6, 50.0)
		await _shot("03_player_car")
		c3.queue_free()
	# 3c. ride height, ground level: the tyres must sit ON the paint. A camera
	# 5 m to the side, 0.55 m off the deck, aimed at the player's contact patch.
	if _want("ride") and player != null:
		var prow: Dictionary = RioTrackData.nearest_on_track(player.global_position, player_prog)
		var pright: Vector3 = prow["right"]
		var prot: Vector3 = prow["point"]
		var eye: Vector3 = player.global_position + pright * 5.0
		eye.y = prot.y + 0.75
		var c5 := _cam(eye, player.global_position + Vector3.UP * 0.35, 32.0)
		await _shot("06_ride_height_side")
		# and a front-quarter frame at eye level for the same contact patch
		var pfwd: Vector3 = -player.global_transform.basis.z
		pfwd.y = 0.0
		pfwd = pfwd.normalized()
		var eye2: Vector3 = player.global_position + pfwd * 7.0 + pright * 3.0
		eye2.y = prot.y + 0.55
		c5.global_position = eye2
		c5.look_at(player.global_position + Vector3.UP * 0.30, Vector3.UP)
		c5.fov = 40.0
		await _shot("07_ride_height_quarter")
		c5.queue_free()
	# 3b. the REAL game camera, mid-race: proves the per-map framing
	if _want("chase"):
		for r2 in racers:
			var v2 := r2["vehicle"] as SaipaVehicleController
			if v2 != null:
				v2.freeze = false
		_race.call("reset_race")
		for i in range(45):
			await physics_frame
		await _shot("05_chase_camera")
	# 4. the boulevard run, wide: lighting balance over the whole map
	if _want("run"):
		var pose4 := RioTrackData.pose_at(1290.0, 0.0)
		var f4 := -pose4.basis.z
		f4.y = 0.0
		f4 = f4.normalized()
		var c4 := _cam(pose4.origin - f4 * 9.0 + Vector3.UP * 3.2, pose4.origin + f4 * 30.0 + Vector3.UP * 2.0, 64.0)
		await _shot("04_boulevard")
		c4.queue_free()
	quit(0)
