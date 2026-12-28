extends SceneTree

## Visual isolation round 2: hide candidate combos, screenshot each.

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

func _find(race: Node, suffix: String) -> MeshInstance3D:
	var stack: Array[Node] = [race]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is MeshInstance3D and str(n.get_path()).ends_with(suffix):
			return n as MeshInstance3D
		for ch in n.get_children():
			stack.append(ch)
	return null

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
	var p: Vector3 = GauntletTrackData.pose_at(172.0, 0.0).origin + Vector3.UP * 2.4
	var t: Vector3 = GauntletTrackData.pose_at(205.0, 0.0).origin + Vector3.UP * 0.6
	cam.global_position = p
	cam.look_at(t, Vector3.UP)

	var wedge := _find(race, "WedgeRepairPatches")
	var o11 := _find(race, "/Object_11")
	print("FOUND wedge=", wedge != null, " o11=", o11 != null)

	await _snap(cam, "b2_base")
	if wedge != null:
		wedge.visible = false
		await _snap(cam, "b2_no_wedge")
		wedge.visible = true
	if wedge != null and o11 != null:
		wedge.visible = false
		o11.visible = false
		await _snap(cam, "b2_no_wedge_o11")
		wedge.visible = true
		o11.visible = true
	# hide every scored chunk at once
	var names: Array[String] = ["Object_11", "Object_19", "Object_17", "Object_73", "Object_21", "Object_65"]
	var hidden: Array[MeshInstance3D] = []
	for nm in names:
		var f := _find(race, "/" + nm)
		if f != null:
			f.visible = false
			hidden.append(f)
	if wedge != null:
		wedge.visible = false
		hidden.append(wedge)
	await _snap(cam, "b2_no_scored")
	for f in hidden:
		f.visible = true
	print("BLOB2_DONE")
	quit(0)
