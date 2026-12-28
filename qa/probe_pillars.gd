extends SceneTree

## Bridge pillar survey: two known-pose views per bridge (wedge OFF),
## prints camera transforms + dense centreline for Python triangulation.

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
	var gt: Transform3D = cam.global_transform
	print("CAM ", file_name, " origin=", gt.origin, " bx=", gt.basis.x, " by=", gt.basis.y, " bz=", gt.basis.z)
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
	for bc in [198.0, 548.0, 689.0]:
		var p1: Vector3 = GauntletTrackData.pose_at(bc - 26.0, 0.0).origin + Vector3.UP * 2.4
		var t1: Vector3 = GauntletTrackData.pose_at(bc, 0.0).origin + Vector3.UP * 0.5
		cam.global_position = p1
		cam.look_at(t1, Vector3.UP)
		await _snap(cam, "pillar_b%d_a" % int(bc))
		var p2: Vector3 = GauntletTrackData.pose_at(bc + 26.0, 0.0).origin + Vector3.UP * 2.4
		var t2: Vector3 = GauntletTrackData.pose_at(bc, 0.0).origin + Vector3.UP * 0.5
		cam.global_position = p2
		cam.look_at(t2, Vector3.UP)
		await _snap(cam, "pillar_b%d_b" % int(bc))
	var pts: PackedVector3Array = GauntletTrackData.dense_points()
	var line := "DENSE "
	for i in range(pts.size()):
		var v: Vector3 = pts[i]
		line += "%.4f,%.4f,%.4f;" % [v.x, v.y, v.z]
	print(line)
	print("PILLARS_DONE")
	quit(0)
