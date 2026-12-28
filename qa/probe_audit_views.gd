extends SceneTree

## Art-vs-ribbon alignment at hairpins (debug ribbon on, wedge ON) +
## wedge-ON bridge2/3 approaches.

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
	for k in range(5):
		await process_frame
	var img := root.get_texture().get_image()
	print("SHOT ", file_name, " err=", img.save_png(_out.path_join(file_name + ".png")))

func _run() -> void:
	var packed := load("res://scenes/race/gauntlet_race.tscn") as PackedScene
	var race := packed.instantiate() as GauntletRace
	race.test_mode = true
	race.debug_enabled = true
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
	root.add_child(cam)
	# topdown hairpin alignment (wedge ON, ribbon overlay ON)
	cam.fov = 50.0
	for s_peak in [64.0, 180.0, 330.0, 445.0, 692.0, 820.0]:
		var c: Vector3 = GauntletTrackData.pose_at(s_peak, 0.0).origin
		var tan_v: Vector3 = GauntletTrackData.point_at(s_peak)["tangent"]
		cam.global_position = c + Vector3.UP * 34.0
		cam.look_at(c, tan_v)
		await _snap(cam, "hairpin_s%d" % int(s_peak))
	# bridge2/3 wedge-ON approaches
	cam.fov = 62.0
	var views: Array = [
		[522.0, 0.0, 556.0, 0.0, "b2_on_from_minus"],
		[590.0, 0.0, 556.0, 0.0, "b2_on_from_plus"],
		[662.0, 0.0, 690.0, 0.0, "b3_on_from_minus"],
		[716.0, 0.0, 688.0, 0.0, "b3_on_from_plus"],
	]
	for v in views:
		var p: Vector3 = GauntletTrackData.pose_at(float(v[0]), float(v[1])).origin + Vector3.UP * 2.4
		var t: Vector3 = GauntletTrackData.pose_at(float(v[2]), float(v[3])).origin + Vector3.UP * 0.5
		cam.global_position = p
		cam.look_at(t, Vector3.UP)
		await _snap(cam, str(v[4]))
	print("AUDITVIEWS_DONE")
	quit(0)
