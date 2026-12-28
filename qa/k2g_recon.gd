extends SceneTree

## Round-3 reconnaissance renders: what does the map actually look like at the
## grid, at the start line, and at every billboard cluster? Also a top-down of
## the whole loop so the start line can be seen against the art.
##
##   xvfb-run -a -s "-screen 0 1920x1080x24" godot --path . \
##     --rendering-driver opengl3 --resolution 1280x720 \
##     --script res://qa/k2g_recon.gd -- --out=/abs/dir

var _out := ""
var _errors := 0
var _race: Node3D


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.substr(6)
	if _out.is_empty():
		push_error("pass -- --out=/absolute/dir")
		quit(2)
		return
	DirAccess.make_dir_recursive_absolute(_out)
	await _run()
	print("K2G_RECON_DONE errors=", _errors)
	quit(1 if _errors > 0 else 0)


func _frames(n: int) -> void:
	for _i in range(n):
		await process_frame


func _shot(file_name: String) -> void:
	await _frames(3)
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	var path := _out.path_join(file_name + ".png")
	var err := img.save_png(path)
	print("SHOT ", path, " ", img.get_width(), "x", img.get_height(), " err=", err)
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


func _run() -> void:
	var packed := load("res://scenes/race/rio_race.tscn") as PackedScene
	_race = packed.instantiate() as Node3D
	_race.set("test_mode", true)
	root.add_child(_race)
	var waited := 0
	while not bool(_race.get("built")) and waited < 2400:
		await process_frame
		waited += 1
	print("RECON built=", _race.get("built"))
	await _frames(10)
	var rig := _race.get("_camera_rig") as Node
	if rig != null:
		rig.queue_free()
		_race.set("_camera_rig", null)
	var hud := _race.get("_hud") as CanvasLayer
	if hud != null:
		hud.visible = false
	await _frames(4)

	var racers: Array = _race.get("racers")
	var player: Node3D = null
	for r in racers:
		if bool(r["is_player"]):
			player = r["vehicle"] as Node3D
			break
	if player != null:
		var pp: float = float(_race.get("_start_progress"))
		print("player grid progress=", pp, " pos=", player.global_position)
	# 1. top-down of the loop
	var pts := RioTrackData.dense_points()
	var lo := Vector3(1e9, 1e9, 1e9)
	var hi := Vector3(-1e9, -1e9, -1e9)
	for p in pts:
		lo = Vector3(minf(lo.x, p.x), minf(lo.y, p.y), minf(lo.z, p.z))
		hi = Vector3(maxf(hi.x, p.x), maxf(hi.y, p.y), maxf(hi.z, p.z))
	var centre := (lo + hi) * 0.5
	print("loop aabb lo=", lo, " hi=", hi)
	var cam_top := _cam(centre + Vector3(0, 520, 0.01), centre, 60.0)
	await _shot("00_topdown")
	cam_top.queue_free()
	# 2. grid / start / landmarks, all from the centreline, chase style
	var spots := [
		["10_grid", float(_race.get("_start_progress")) - 65.0],
		["11_start_line", float(_race.get("_start_progress")) - 8.0],
		["12_after_line", float(_race.get("_start_progress")) + 20.0],
		["20_billboard_a", 268.0],
		["21_billboard_b", 658.0],
		["22_billboard_c", 1294.0],
		["23_marker_authored", 1093.0],
	]
	for s in spots:
		var prog: float = float(s[1])
		var pose := RioTrackData.pose_at(prog, 0.0)
		var fwd := -pose.basis.z
		fwd.y = 0.0
		fwd = fwd.normalized()
		var c := _cam(pose.origin - fwd * 12.0 + Vector3.UP * 4.0, pose.origin + fwd * 18.0 + Vector3.UP * 1.0, 62.0)
		await _shot(str(s[0]))
		c.queue_free()
	# 3. the authored start marker, seen from the road behind it
	var m := Vector3(58.16, 1.5, -173.14)
	var c2 := _cam(m + Vector3(-14, 3.0, 20), m + Vector3(0, 2.0, 0), 58.0)
	await _shot("30_authored_start_marker")
	c2.queue_free()
	quit(0)
