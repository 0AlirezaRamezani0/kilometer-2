extends SceneTree

## Final bridge evidence: portal + inside views for all three underpasses
## in current coordinates, wedge VISIBLE (post-prune, as in game).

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

func _snap(cam: Camera3D, file_name: String) -> void:
	cam.current = true
	for k in range(4):
		await process_frame
	var img := root.get_texture().get_image()
	print("SHOT ", file_name, " err=", img.save_png(_out.path_join(file_name + ".png")))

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
	var bridges: Array = [[786.8, 846.8], [436.8, 496.8], [294.8, 356.8]]
	var bi := 0
	for w_v in bridges:
		var w: Array = w_v
		var s0: float = float(w[0])
		var s1: float = float(w[1])
		bi += 1
		# portal approach: 12 m before entrance looking in (+s travel)
		var pa: Vector3 = GauntletTrackData.pose_at(s0 - 12.0, 0.0).origin
		pa.y = GauntletTrackData.FLAT_Y + 1.4
		var pb: Vector3 = GauntletTrackData.pose_at(s0 + 18.0, 0.0).origin
		pb.y = GauntletTrackData.FLAT_Y + 0.4
		cam.global_position = pa
		cam.look_at(pb, Vector3.UP)
		await _snap(cam, "bridge%d_approach" % bi)
		# inside tunnel, low chase height looking ahead
		var pc: Vector3 = GauntletTrackData.pose_at((s0 + s1) * 0.5 - 6.0, 0.0).origin
		pc.y = GauntletTrackData.FLAT_Y + 1.1
		var pd: Vector3 = GauntletTrackData.pose_at((s0 + s1) * 0.5 + 16.0, 0.0).origin
		pd.y = GauntletTrackData.FLAT_Y + 0.3
		cam.global_position = pc
		cam.look_at(pd, Vector3.UP)
		await _snap(cam, "bridge%d_inside" % bi)
	print("BRIDGES_DONE")
	quit(0)
