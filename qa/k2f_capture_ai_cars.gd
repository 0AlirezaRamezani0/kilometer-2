extends SceneTree

## K2 0.3.5 F — genuine in-map evidence captures for the six supplied AI car
## variants on the Rio circuit, plus a group shot and a race-HUD frame.
## Real Godot frames rendered by Mesa llvmpipe under Xvfb (software GL,
## diagnostic evidence only — never presented as GPU/phone evidence).
##
## Run:
##   xvfb-run -a -s "-screen 0 1920x1080x24" godot --path . \
##     --rendering-driver opengl3 --resolution 1280x720 \
##     --script res://qa/k2f_capture_ai_cars.gd -- --out=/abs/dir [--hud-only]

var _out := ""
var _hud_only := false
var _errors := 0
var _race: Node3D


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.substr(6)
		elif a == "--hud-only":
			_hud_only = true
	if _out.is_empty():
		push_error("pass -- --out=/absolute/dir")
		quit(2)
		return
	DirAccess.make_dir_recursive_absolute(_out)
	await _run()
	print("K2F_CAPTURE_DONE errors=", _errors)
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


func _run() -> void:
	var packed := load("res://scenes/race/rio_race.tscn") as PackedScene
	if packed == null:
		push_error("cannot load rio_race.tscn")
		_errors += 1
		return
	_race = packed.instantiate() as Node3D
	_race.set("test_mode", true)
	root.add_child(_race)
	var waited := 0
	while not bool(_race.get("built")) and waited < 2400:
		await process_frame
		waited += 1
	print("K2F_CAPTURE built=", _race.get("built"), " racers=", (_race.get("racers") as Array).size())
	# let the field clear the start line and the AI settle into the racing line
	var warm := 0
	while warm < 70:
		await process_frame
		warm += 1

	# Detach the player camera rig and hide the HUD for the per-car shots: the
	# rig calls make_current() every frame and would otherwise override the
	# evidence camera. The rig/HUD are restored for the final HUD frame.
	var rig := _race.get("_camera_rig") as Node
	if rig != null:
		rig.queue_free()
		_race.set("_camera_rig", null)
	var hud := _race.get("_hud") as CanvasLayer
	if hud != null:
		hud.visible = false
	await _frames(4)

	var racers: Array = _race.get("racers")
	var seen := {}
	# group shot: frame the whole AI field from the trackside
	if not _hud_only:
		var cam2 := Camera3D.new()
		cam2.fov = 60.0
		cam2.near = 0.05
		cam2.far = 4000.0
		root.add_child(cam2)
		var centre := Vector3.ZERO
		var n := 0
		for r2 in racers:
			var c2 := r2["vehicle"] as Node3D
			if c2 == null or bool(r2["is_player"]):
				continue
			centre += c2.global_position
			n += 1
		if n > 0:
			centre /= float(n)
		# Put the camera ON the track behind the pack (using the same centreline
		# the race drives), so the group frame always looks down the road instead
		# of landing inside a hotel block.
		var mean_prog := 0.0
		var ai_count := 0
		for r4 in racers:
			if bool(r4["is_player"]):
				continue
			mean_prog += float(r4["progress"])
			ai_count += 1
		if ai_count > 0:
			mean_prog /= float(ai_count)
		var cam_pose := RioTrackData.pose_at(mean_prog - 26.0, 0.0)
		cam2.global_position = cam_pose.origin + Vector3.UP * 6.5
		cam2.look_at(centre + Vector3.UP * 0.8, Vector3.UP)
		cam2.current = true
		await _shot("00_group_ai_field")

	for i in range(racers.size()):
		var r: Dictionary = racers[i]
		var car := r["vehicle"] as Node3D
		if car == null:
			continue
		var variant := str(car.get_meta("ai_variant", ""))
		print("CAPTURE racer=", car.name, " is_player=", r["is_player"], " variant=", variant)
		if _hud_only:
			continue
		var cam := Camera3D.new()
		cam.fov = 55.0
		cam.near = 0.05
		cam.far = 4000.0
		root.add_child(cam)
		# Camera is derived from the SAME centreline the race drives, not from the
		# car's own basis: on the package map a car near a cutting would otherwise
		# put the camera inside the hillside (observed once for peugeot206).
		var prog := float(r["progress"])
		var cam_pose := RioTrackData.pose_at(prog - 7.5, 2.0)
		cam.global_position = cam_pose.origin + Vector3.UP * 2.2
		cam.look_at(car.global_position + Vector3.UP * 0.7, Vector3.UP)
		cam.current = true
		await _frames(3)
		var tag := variant if variant != "" else "player_" + str(r["catalog_index"])
		await _shot("%02d_ai_variant_%s" % [i, tag])
		cam.queue_free()
		seen[tag] = true

	# HUD frame: bring the race HUD back AND keep a real 3D view behind it (a
	# chase camera on the player car), so the frame is genuine gameplay + HUD,
	# not a HUD-only composite.
	if hud != null:
		hud.visible = true
	var player_car: Node3D = null
	for r3 in racers:
		if bool(r3["is_player"]):
			player_car = r3["vehicle"] as Node3D
			break
	if player_car == null and not racers.is_empty():
		player_car = racers[0]["vehicle"] as Node3D
	if player_car != null:
		var cam3 := Camera3D.new()
		cam3.fov = 62.0
		cam3.near = 0.05
		cam3.far = 4000.0
		root.add_child(cam3)
		var pf := player_car.global_transform.basis.z
		pf.y = 0.0
		pf = pf.normalized()
		cam3.global_position = player_car.global_position - pf * 9.5 + Vector3.UP * 3.6
		cam3.look_at(player_car.global_position + Vector3.UP * 1.1 - pf * 6.0, Vector3.UP)
		cam3.current = true
	await _frames(20)
	await _shot("10_race_hud")
