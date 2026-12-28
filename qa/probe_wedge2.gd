extends SceneTree

## Wedge detail: triangle (s, lat, h) stats in bridge windows + wedge-off
## captures at all three bridges from both approaches.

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
	if wedge != null and wedge.mesh != null:
		var gt: Transform3D = wedge.global_transform
		var arrs: Array = wedge.mesh.surface_get_arrays(0)
		var verts: PackedVector3Array = arrs[Mesh.ARRAY_VERTEX]
		var idx: PackedInt32Array = arrs[Mesh.ARRAY_INDEX]
		# buckets: [s-window][h-band] -> count, lat range
		var buckets := {}
		for t in range(0, idx.size() - 2, 3):
			var c_local: Vector3 = (verts[idx[t]] + verts[idx[t + 1]] + verts[idx[t + 2]]) / 3.0
			var cw: Vector3 = gt * c_local
			var nd: Dictionary = GauntletTrackData.nearest_on_track(cw)
			var s_w: float = GauntletTrackData.wrap_progress(float(nd["progress"]))
			var lat_w: float = float(nd["lateral"])
			var hgt: float = cw.y - GauntletTrackData.FLAT_Y
			var win := "other"
			if s_w >= 160.0 and s_w <= 235.0:
				win = "b1"
			elif s_w >= 515.0 and s_w <= 590.0:
				win = "b2"
			elif s_w >= 640.0 and s_w <= 730.0:
				win = "b3"
			var hb := "h<0.30" if hgt < 0.30 else ("h0.30-0.80" if hgt < 0.80 else "h>0.80")
			var key: String = win + "|" + hb
			var rec: Array = buckets.get(key, [])
			if rec.is_empty():
				rec = [0, 99.0, -99.0, 9999.0, -1.0]
			rec[0] = int(rec[0]) + 1
			rec[1] = minf(float(rec[1]), lat_w)
			rec[2] = maxf(float(rec[2]), lat_w)
			rec[3] = minf(float(rec[3]), s_w)
			rec[4] = maxf(float(rec[4]), s_w)
			buckets[key] = rec
		var keys: Array = buckets.keys()
		keys.sort()
		for k in keys:
			var r: Array = buckets[k]
			print("WEDGEB ", k, " n=", r[0], " lat=[", snappedf(float(r[1]), 0.01), ",", snappedf(float(r[2]), 0.01), "] s=[", snappedf(float(r[3]), 0.01), ",", snappedf(float(r[4]), 0.01), "]")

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
	var views: Array = [
		[222.0, 0.0, 190.0, 0.0, "b1_from_plus_off"],
		[196.0, 0.0, 218.0, 0.0, "b1_tunnel_off"],
		[522.0, 0.0, 556.0, 0.0, "b2_from_minus_off"],
		[590.0, 0.0, 556.0, 0.0, "b2_from_plus_off"],
		[662.0, 0.0, 690.0, 0.0, "b3_from_minus_off"],
		[716.0, 0.0, 688.0, 0.0, "b3_from_plus_off"],
	]
	for v in views:
		var p: Vector3 = GauntletTrackData.pose_at(float(v[0]), float(v[1])).origin + Vector3.UP * 2.4
		var t: Vector3 = GauntletTrackData.pose_at(float(v[2]), float(v[3])).origin + Vector3.UP * 0.5
		cam.global_position = p
		cam.look_at(t, Vector3.UP)
		await _snap(cam, str(v[4]))
	print("WEDGE2_DONE")
	quit(0)
