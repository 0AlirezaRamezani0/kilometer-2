extends SceneTree

## Heightmap probe: raycast DOWN through the scaled GLB visual trimesh along
## the centreline grid (s x lat) to inventory every on-road obstacle with
## exact race-space extents; plus horizontal wall rays vs ribbon profile.

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	var packed := load("res://assets/race/gauntlet.glb") as PackedScene
	var track := packed.instantiate() as Node3D
	track.scale = Vector3.ONE * GauntletTrackData.TRACK_SCALE
	root.add_child(track)
	await process_frame
	await process_frame
	print("BUILDING TRIMESH...")
	var stack: Array = [track]
	var n := 0
	while not stack.is_empty():
		var nd: Node = stack.pop_back()
		if nd is MeshInstance3D:
			var mi := nd as MeshInstance3D
			if mi.mesh != null and mi.mesh.get_surface_count() > 0:
				mi.create_trimesh_collision()
				n += 1
		for c in nd.get_children():
			stack.append(c)
	print("TRIMESH BODIES=", n)
	for _i in range(6):
		await physics_frame
	var space := root.world_3d.direct_space_state
	var total: float = GauntletTrackData.track_length()
	var flat_y: float = GauntletTrackData.FLAT_Y
	var s_step := 1.5
	var lats: Array = []
	var li := -5.25
	while li <= 5.26:
		lats.append(li)
		li += 0.75
	var grid: Dictionary = {}
	var si := 0
	var s := 0.0
	while s < total:
		var fr: Dictionary = GauntletTrackData.point_at(s)
		var p: Vector3 = fr["point"]
		var right: Vector3 = fr["right"]
		for lj in range(lats.size()):
			var lat: float = lats[lj]
			var o: Vector3 = p + right * lat + Vector3(0.0, 6.0, 0.0)
			var q := PhysicsRayQueryParameters3D.create(o, o - Vector3(0.0, 9.0, 0.0))
			var hit: Dictionary = space.intersect_ray(q)
			if not hit.is_empty():
				var hp: Vector3 = hit["position"]
				var h: float = hp.y - flat_y
				# expected road height at this lat from ribbon profile
				var road_h := _profile_y_at(lat)
				grid[str(si) + ":" + str(lj)] = h - road_h
		si += 1
		s += s_step
	print("HEIGHTMAP DONE cells=", grid.size())
	# cluster cells with clearance > 0.30
	var visited := {}
	var reported := 0
	for key in grid.keys():
		if float(grid[key]) <= 0.30:
			continue
		var parts: PackedStringArray = str(key).split(":")
		var a := int(parts[0]); var b := int(parts[1])
		if visited.has(key):
			continue
		# BFS
		var queue: Array = [[a, b]]
		visited[key] = true
		var cells: Array = []
		while not queue.is_empty():
			var cur: Array = queue.pop_back()
			cells.append(cur)
			for ds in [-1, 0, 1]:
				for dl in [-1, 0, 1]:
					var nk: String = str(int(cur[0]) + ds) + ":" + str(int(cur[1]) + dl)
					if not visited.has(nk) and grid.has(nk) and float(grid[nk]) > 0.30:
						visited[nk] = true
						queue.append([int(cur[0]) + ds, int(cur[1]) + dl])
		if cells.size() < 3:
			continue
		var smin := 1e18; var smax := -1e18; var lmin := 1e18; var lmax := -1e18; var hmax := -1e18
		for c in cells:
			var sv: float = float(int(c[0])) * s_step
			var lv: float = float(lats[int(c[1])])
			smin = minf(smin, sv); smax = maxf(smax, sv)
			lmin = minf(lmin, lv); lmax = maxf(lmax, lv)
			hmax = maxf(hmax, float(grid[str(int(c[0])) + ":" + str(int(c[1]))]))
		reported += 1
		print("HCLUST %d s=[%.1f, %.1f] len=%.1f lat=[%.2f, %.2f] w=%.2f hmax=%.2f cells=%d" % [
			reported, smin, smax, smax - smin, lmin, lmax, lmax - lmin, hmax, cells.size()])
	print("WALLRAYS_BEGIN")
	var heights: Array = [0.75, 1.24, 2.0]
	for hh in heights:
		var devs_r: Array = []
		var devs_l: Array = []
		var wst := 0
		while wst < 36:
			var fr2: Dictionary = GauntletTrackData.point_at(float(wst) / 36.0 * total)
			var p2: Vector3 = fr2["point"]
			var r2: Vector3 = fr2["right"]
			var exp_r := _profile_lat_at(float(hh), 1.0)
			var exp_l := _profile_lat_at(float(hh), -1.0)
			for side in [1.0, -1.0]:
				var o2: Vector3 = p2 + Vector3(0.0, float(hh), 0.0)
				var q2 := PhysicsRayQueryParameters3D.create(o2, o2 + r2 * side * 13.0)
				var hit2: Dictionary = space.intersect_ray(q2)
				if hit2.is_empty():
					continue
				var hp2: Vector3 = hit2["position"]
				var dist: float = (hp2 - p2).dot(r2 * side)
				if side > 0.0:
					devs_r.append(dist - exp_r)
				else:
					devs_l.append(dist - exp_l)
			wst += 1
		print("WALL h=%.2f RIGHT n=%d dev(mean/min/max)=%s LEFT n=%d dev=%s" % [
			float(hh), devs_r.size(), _stats(devs_r), devs_l.size(), _stats(devs_l)])
	print("WALLRAYS_END")
	quit(0)

func _stats(a: Array) -> String:
	if a.is_empty():
		return "n/a"
	var sum := 0.0
	var mn := 1e18
	var mx := -1e18
	for v in a:
		sum += float(v)
		mn = minf(mn, float(v))
		mx = maxf(mx, float(v))
	return "%.2f/%.2f/%+.2f" % [sum / float(a.size()), mn, mx]

func _profile_y_at(lat: float) -> float:
	var offs: Array = GauntletTrackData.PROFILE_OFFSETS
	var ys: Array = GauntletTrackData.PROFILE_Y
	if lat <= float(offs[0]):
		return float(ys[0])
	for i in range(offs.size() - 1):
		if lat >= float(offs[i]) and lat <= float(offs[i + 1]):
			var t := (lat - float(offs[i])) / (float(offs[i + 1]) - float(offs[i]))
			return lerpf(float(ys[i]), float(ys[i + 1]), t)
	return float(ys[ys.size() - 1])

func _profile_lat_at(height_above_flat: float, side: float) -> float:
	var offs: Array = GauntletTrackData.PROFILE_OFFSETS
	var ys: Array = GauntletTrackData.PROFILE_Y
	var target_y: float = GauntletTrackData.FLAT_Y + height_above_flat
	var best := -1.0
	for i in range(offs.size() - 1):
		var o0 := float(offs[i]); var o1 := float(offs[i + 1])
		if side > 0.0 and not (o0 >= 0.0 and o1 >= 0.0):
			continue
		if side < 0.0 and not (o0 <= 0.0 and o1 <= 0.0):
			continue
		var y0 := float(ys[i]); var y1 := float(ys[i + 1])
		if (target_y >= minf(y0, y1)) and (target_y <= maxf(y0, y1)) and absf(y1 - y0) > 0.001:
			var t := (target_y - y0) / (y1 - y0)
			var lat: float = lerpf(o0, o1, t)
			if absf(lat) > best:
				best = absf(lat)
	return best
