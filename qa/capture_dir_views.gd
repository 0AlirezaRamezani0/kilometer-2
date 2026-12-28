extends SceneTree

## Direction-evidence captures: bridge approaches + tunnel interior, spine-band
## chevron direction from both sides, start straight, ramp profile side view.

var _out := ""

func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.substr(6)
	if _out.is_empty():
		push_error("Pass -- --out=/abs/dir")
		quit(2)
		return
	DirAccess.make_dir_recursive_absolute(_out)
	call_deferred("_run")

func _shot(cam: Camera3D, file_name: String) -> void:
	cam.current = true
	for k in range(6):
		await process_frame
	var img := root.get_texture().get_image()
	var path := _out.path_join(file_name + ".png")
	print("SHOT ", path, " err=", img.save_png(path))

func _view(cam: Camera3D, s: float, lat: float, h: float, s2: float, lat2: float, h2: float) -> void:
	var p: Vector3 = GauntletTrackData.pose_at(s, lat).origin + Vector3.UP * h
	var t: Vector3 = GauntletTrackData.pose_at(s2, lat2).origin + Vector3.UP * h2
	cam.global_position = p
	cam.look_at(t, Vector3.UP)

func _run() -> void:
	var packed := load("res://scenes/race/gauntlet_race.tscn") as PackedScene
	var race := packed.instantiate() as GauntletRace
	race.test_mode = true
	root.add_child(race)
	var waited := 0
	while not race.built and waited < 2400:
		await process_frame
		waited += 1
	await process_frame
	await process_frame
	# stop the race-mode camera/HUD from fighting the capture camera
	race.set_process(false)
	race.set_physics_process(false)
	var stack3: Array[Node] = [race]
	var cams3: Array[Node] = []
	while not stack3.is_empty():
		var n3: Node = stack3.pop_back()
		n3.set_process(false)
		n3.set_physics_process(false)
		if n3 is CanvasLayer:
			(n3 as CanvasLayer).visible = false
		if n3 is Camera3D:
			cams3.append(n3)
		for c3 in n3.get_children():
			stack3.append(c3)
	for c4 in cams3:
		c4.get_parent().remove_child(c4)
		c4.queue_free()
	var cam := Camera3D.new()
	cam.fov = 62.0
	root.add_child(cam)
	_view(cam, 172.0, 0.0, 2.4, 205.0, 0.0, 0.6)
	await _shot(cam, "bridge1_from_minus_s")
	_view(cam, 222.0, 0.0, 2.4, 190.0, 0.0, 0.6)
	await _shot(cam, "bridge1_from_plus_s")
	_view(cam, 196.0, 0.0, 1.1, 218.0, 0.0, 0.8)
	await _shot(cam, "tunnel1_look_plus_s")
	_view(cam, 196.0, 0.0, 1.1, 174.0, 0.0, 0.8)
	await _shot(cam, "tunnel1_look_minus_s")
	_view(cam, 158.0, 0.0, 2.6, 142.0, 0.0, 0.3)
	await _shot(cam, "chevrons_look_minus_s")
	_view(cam, 158.0, 0.0, 2.6, 176.0, 0.0, 0.3)
	await _shot(cam, "chevrons_look_plus_s")
	_view(cam, 975.0, 0.0, 2.2, 8.0, 0.0, 0.6)
	await _shot(cam, "start_straight_look_plus_s")
	_view(cam, 126.0, 6.5, 2.0, 126.0, 0.0, 0.8)
	await _shot(cam, "ramp_desc_side")
	_view(cam, 548.0, 8.0, 3.0, 548.0, 0.0, 0.8)
	await _shot(cam, "bridge2_side")
	print("DIR_VIEWS_DONE")
	quit(0)
