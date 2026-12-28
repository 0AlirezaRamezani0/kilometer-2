extends SceneTree

## WedgeRepairPatches mesh anatomy: where are its triangles (s/lat/y),
## and does hiding it open holes at other track spots?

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

	var wedge: MeshInstance3D = race.get_node_or_null("GauntletTrack/WedgeRepairPatches") as MeshInstance3D
	print("WEDGE found=", wedge != null)
	if wedge != null and wedge.mesh != null:
		print("WEDGE surfaces=", wedge.mesh.get_surface_count(), " aabb=", wedge.get_aabb())
		var gt: Transform3D = wedge.global_transform
		var total_tris := 0
		var hist: Dictionary = {}
		var max_h_in_window := -99.0
		var win_tris := 0
		var win_high := 0
		for si in range(wedge.mesh.get_surface_count()):
			var arrs: Array = wedge.mesh.surface_get_arrays(si)
			var verts: PackedVector3Array = arrs[Mesh.ARRAY_VERTEX]
			var idx: PackedInt32Array = arrs[Mesh.ARRAY_INDEX]
			print("WEDGE surf ", si, " verts=", verts.size(), " idx=", idx.size(), " has_index=", idx.size() > 0)
			var order: Array[int] = []
			if idx.size() > 0:
				for t in range(0, idx.size() - 2, 3):
					order.append(idx[t])
					order.append(idx[t + 1])
					order.append(idx[t + 2])
			else:
				for t in range(verts.size()):
					order.append(t)
			for t in range(0, order.size() - 2, 3):
				var c_local: Vector3 = (verts[order[t]] + verts[order[t + 1]] + verts[order[t + 2]]) / 3.0
				var cw: Vector3 = gt * c_local
				total_tris += 1
				var nd: Dictionary = GauntletTrackData.nearest_on_track(cw)
				var s_w: float = GauntletTrackData.wrap_progress(float(nd["progress"]))
				var lat_w: float = float(nd["lateral"])
				var bucket: int = int(s_w / 25.0) * 25
				hist[bucket] = int(hist.get(bucket, 0)) + 1
				if s_w >= 160.0 and s_w <= 235.0 and absf(lat_w) <= 11.0:
					win_tris += 1
					var hgt: float = cw.y - GauntletTrackData.FLAT_Y
					max_h_in_window = maxf(max_h_in_window, hgt)
					if hgt > 1.35:
						win_high += 1
		print("WEDGE total_tris=", total_tris, " win_tris=", win_tris, " win_high_gt1.35=", win_high, " max_h=", max_h_in_window)
		var keys: Array = hist.keys()
		keys.sort()
		for k in keys:
			print("WEDGEHIST s=", k, " tris=", hist[k])

	# hide-check captures at other spots (wedge hidden vs shown)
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
	if wedge != null:
		wedge.visible = false
	for spot in [[118.0, 140.0], [295.0, 318.0], [485.0, 508.0], [700.0, 722.0]]:
		var p: Vector3 = GauntletTrackData.pose_at(float(spot[0]), 3.0).origin + Vector3.UP * 2.6
		var t: Vector3 = GauntletTrackData.pose_at(float(spot[1]), 0.0).origin + Vector3.UP * 0.5
		cam.global_position = p
		cam.look_at(t, Vector3.UP)
		await _snap(cam, "wedge_off_s%d" % int(spot[0]))
	print("WEDGE_DONE")
	quit(0)
