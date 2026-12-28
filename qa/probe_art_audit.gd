extends SceneTree

## Art-vs-ribbon audit inside bridge/tunnel windows:
##  - down rays vs art triangles: floor height deviation from ribbon profile
##  - up rays vs art: deck underside clearance over the road

var _bridges: Array = [
	[168.0, 228.0],
	[518.0, 578.0],
	[658.0, 720.0],
]

func _initialize() -> void:
	call_deferred("_run")

func _box_for(s0: float, s1: float) -> AABB:
	var lo := Vector3(1e9, 1e9, 1e9)
	var hi := Vector3(-1e9, -1e9, -1e9)
	for ss in [s0, (s0 + s1) * 0.5, s1]:
		for ll in [-11.0, 11.0]:
			var p: Vector3 = GauntletTrackData.pose_at(ss, ll).origin
			lo = lo.min(p)
			hi = hi.max(p)
	lo.y = GauntletTrackData.FLAT_Y - 1.5
	hi.y = GauntletTrackData.FLAT_Y + 5.0
	lo -= Vector3(4, 0, 4)
	hi += Vector3(4, 0, 4)
	return AABB(lo, hi - lo)

func _ray_tri(o: Vector3, d: Vector3, v0: Vector3, v1: Vector3, v2: Vector3) -> float:
	var e1: Vector3 = v1 - v0
	var e2: Vector3 = v2 - v0
	var p: Vector3 = d.cross(e2)
	var det: float = e1.dot(p)
	if absf(det) < 1e-9:
		return -1.0
	var inv: float = 1.0 / det
	var tv: Vector3 = o - v0
	var u: float = tv.dot(p) * inv
	if u < 0.0 or u > 1.0:
		return -1.0
	var q: Vector3 = tv.cross(e1)
	var v: float = d.dot(q) * inv
	if v < 0.0 or u + v > 1.0:
		return -1.0
	var t: float = e2.dot(q) * inv
	return t if t > 0.01 else -1.0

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

	var boxes: Array[AABB] = []
	for b in _bridges:
		boxes.append(_box_for(float(b[0]), float(b[1])))
	var buckets: Array = []
	for bi in range(3):
		buckets.append({})
	var stack: Array[Node] = [race]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is MeshInstance3D:
			var mi := n as MeshInstance3D
			if mi.name == "WedgeRepairPatches" or mi.mesh == null:
				for ch in n.get_children():
					stack.append(ch)
				continue
			var gt: Transform3D = mi.global_transform
			var ga: AABB = gt * mi.get_aabb()
			var relevant := false
			for bx in boxes:
				if ga.intersects(bx):
					relevant = true
					break
			if relevant:
				for si in range(mi.mesh.get_surface_count()):
					var arrs: Array = mi.mesh.surface_get_arrays(si)
					var verts: PackedVector3Array = arrs[Mesh.ARRAY_VERTEX]
					var idx: PackedInt32Array = arrs[Mesh.ARRAY_INDEX]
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
						var w0: Vector3 = gt * verts[order[t]]
						var w1: Vector3 = gt * verts[order[t + 1]]
						var w2: Vector3 = gt * verts[order[t + 2]]
						var cen: Vector3 = (w0 + w1 + w2) / 3.0
						for bi in range(3):
							if boxes[bi].has_point(cen):
								var nd: Dictionary = GauntletTrackData.nearest_on_track(cen)
								var sw: float = GauntletTrackData.wrap_progress(float(nd["progress"]))
								var bin: int = int(sw)
								var bk: Dictionary = buckets[bi]
								var arr: PackedVector3Array = bk.get(bin, PackedVector3Array())
								arr.append(w0)
								arr.append(w1)
								arr.append(w2)
								bk[bin] = arr
								break
		for ch in n.get_children():
			stack.append(ch)
	print("ARTAUI collected")

	for bi in range(3):
		var s0: float = float(_bridges[bi][0])
		var s1: float = float(_bridges[bi][1])
		var bk: Dictionary = buckets[bi]
		var dev_count := 0
		var dev_worst := 0.0
		var dev_examples: Array[String] = []
		var miss_count := 0
		var s_probe := s0
		while s_probe <= s1 + 0.01:
			for lat_i in range(-8, 9):
				var lat := float(lat_i)
				var base: Vector3 = GauntletTrackData.pose_at(s_probe, lat).origin
				var o := Vector3(base.x, GauntletTrackData.FLAT_Y + 2.0, base.z)
				var d := Vector3.DOWN
				var best_t := 1e9
				for db in [-1, 0, 1]:
					var arr: PackedVector3Array = bk.get(int(s_probe) + db, PackedVector3Array())
					for ti in range(0, arr.size() - 2, 3):
						var tt: float = _ray_tri(o, d, arr[ti], arr[ti + 1], arr[ti + 2])
						if tt > 0.0 and tt < best_t:
							best_t = tt
				var expect_y: float = GauntletCollisionBuilder._profile_y(lat)
				for band_name in GauntletSpineData.BANDS.keys():
					var band: Array = GauntletSpineData.BANDS[band_name]
					var bs0: float = float(band[0])
					var blat0: float = float(band[1])
					var brows: int = int(band[2])
					var bcols: int = int(band[3])
					var fi: float = (s_probe - bs0) / GauntletSpineData.S_STEP
					var fj: float = (lat - blat0) / GauntletSpineData.L_STEP
					if fi >= 0.0 and fi <= float(brows - 1) and fj >= 0.0 and fj <= float(bcols - 1):
						var i0: int = int(floor(fi))
						var j0: int = int(floor(fj))
						var i1: int = mini(i0 + 1, brows - 1)
						var j1: int = mini(j0 + 1, bcols - 1)
						var bdata: PackedFloat32Array = band[4]
						var hv: float = maxf(maxf(bdata[i0 * bcols + j0], bdata[i1 * bcols + j0]), maxf(bdata[i0 * bcols + j1], bdata[i1 * bcols + j1]))
						expect_y = maxf(expect_y, GauntletTrackData.FLAT_Y + hv)
				if best_t > 1e8:
					miss_count += 1
					if dev_examples.size() < 12:
						dev_examples.append("MISS s=%.0f lat=%.0f" % [s_probe, lat])
				else:
					var hit_y: float = o.y - best_t
					var dev: float = hit_y - expect_y
					if absf(dev) > 0.25:
						dev_count += 1
						dev_worst = maxf(dev_worst, absf(dev))
						if dev_examples.size() < 12:
							dev_examples.append("DEV s=%.0f lat=%.0f hitY=%.2f expY=%.2f dev=%.2f" % [s_probe, lat, hit_y, expect_y, dev])
			s_probe += 2.0
		print("FLOORART bridge=", bi, " dev_gt0.25=", dev_count, " miss=", miss_count, " worst=", snappedf(dev_worst, 0.01))
		for e in dev_examples:
			print("  ", e)
		# clearance up
		var clr_min := 99.0
		var clr_at := 0.0
		var s2 := s0
		while s2 <= s1 + 0.01:
			for lat in [-4.0, -2.0, 0.0, 2.0, 4.0]:
				var base2: Vector3 = GauntletTrackData.pose_at(s2, lat).origin
				var o2 := Vector3(base2.x, GauntletTrackData.FLAT_Y + 1.3, base2.z)
				var best_t2 := 1e9
				for db in [-1, 0, 1]:
					var arr2: PackedVector3Array = bk.get(int(s2) + db, PackedVector3Array())
					for ti in range(0, arr2.size() - 2, 3):
						var tt2: float = _ray_tri(o2, Vector3.UP, arr2[ti], arr2[ti + 1], arr2[ti + 2])
						if tt2 > 0.0 and tt2 < best_t2:
							best_t2 = tt2
				if best_t2 < 1e8 and best_t2 < clr_min:
					clr_min = best_t2
					clr_at = s2
			s2 += 2.0
		print("CLRART bridge=", bi, " min_clear=", snappedf(clr_min, 0.01), " at s=", clr_at)
	print("ARTAUI_DONE")
	quit(0)
