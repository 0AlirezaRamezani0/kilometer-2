extends SceneTree

## Tunnel floor identity check: inside bridge2 tunnel at two heights,
## wedge OFF. Low cam (abs ~1.05) vs high cam (abs ~2.3).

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
	var wedge: MeshInstance3D = race.get_node_or_null("GauntletTrack/WedgeRepairPatches") as MeshInstance3D
	if wedge != null:
		wedge.visible = false
	var cam := Camera3D.new()
	cam.fov = 62.0
	root.add_child(cam)
	# low: abs height FLAT+0.7 at s540 looking ahead+down at s556 road
	var p1: Vector3 = GauntletTrackData.pose_at(540.0, 0.0).origin
	p1.y = GauntletTrackData.FLAT_Y + 0.7
	var t1: Vector3 = GauntletTrackData.pose_at(556.0, 0.0).origin
	t1.y = GauntletTrackData.FLAT_Y + 0.1
	cam.global_position = p1
	cam.look_at(t1, Vector3.UP)
	await _snap(cam, "b2tunnel_low")
	# high: abs FLAT+2.0 looking down at floor ahead
	var p2: Vector3 = GauntletTrackData.pose_at(540.0, 0.0).origin
	p2.y = GauntletTrackData.FLAT_Y + 2.0
	var t2: Vector3 = GauntletTrackData.pose_at(552.0, 0.0).origin
	t2.y = GauntletTrackData.FLAT_Y + 0.0
	cam.global_position = p2
	cam.look_at(t2, Vector3.UP)
	await _snap(cam, "b2tunnel_high")
	# side cross view from lat +9 at same s looking across/down
	var p3: Vector3 = GauntletTrackData.pose_at(548.0, 9.0).origin
	p3.y = GauntletTrackData.FLAT_Y + 2.2
	var t3: Vector3 = GauntletTrackData.pose_at(548.0, -2.0).origin
	t3.y = GauntletTrackData.FLAT_Y + 0.2
	cam.global_position = p3
	cam.look_at(t3, Vector3.UP)
	await _snap(cam, "b2tunnel_side")
	print("TUNFLOOR_DONE")
	quit(0)
