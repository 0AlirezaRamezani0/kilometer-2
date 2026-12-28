extends SceneTree

## Mesh raycast survey of bridge portal abutments: collects art triangles
## in each bridge window (bucketed by s), casts lateral rays at car-body
## heights, and reports protrusions (|lat| < 8.6) before the safety wall.

var _bridges: Array = [
	[180.0, 222.0],
	[520.0, 575.0],
	[660.0, 718.0],
]

func _initialize() -> void:
	call_deferred("_run")

func _box_for(s0: float, s1: float, race: Node) -> AABB:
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
		boxes.append(_box_for(float(b[0]), float(b[1]), race))
	# buckets[bridge][s_bin] = PackedVector3Array of vertex triples
	var buckets: Array = []
	for bi in range(3):
		buckets.append({})
	var stack: Array[Node] = [race]
	var tri_total := 0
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
								tri_total += 1
								break
		for ch in n.get_children():
			stack.append(ch)
	print("PILLARRAYS tris_collected=", tri_total)

	for bi in range(3):
		var s0: float = float(_bridges[bi][0])
		var s1: float = float(_bridges[bi][1])
		var bk: Dictionary = buckets[bi]
		var ntris := 0
		for k in bk.keys():
			ntris += (bk[k] as PackedVector3Array).size() / 3
		print("BRIDGE ", bi, " tris=", ntris)
		for side in [-1.0, 1.0]:
			for hh in [1.2, 2.0]:
				var run_start := -1.0
				var run_end := -1.0
				var lat_sum := 0.0
				var lat_n := 0
				var s_probe := s0
				while s_probe <= s1 + 0.01:
					var fr: Dictionary = GauntletTrackData.point_at(s_probe)
					var right: Vector3 = fr["right"]
					var o: Vector3 = fr["point"]
					o.y = GauntletTrackData.FLAT_Y + hh
					var d: Vector3 = right * side
					var best_t := 1e9
					for db in [-1, 0, 1]:
						var arr: PackedVector3Array = bk.get(int(s_probe) + db, PackedVector3Array())
						for ti in range(0, arr.size() - 2, 3):
							var tt: float = _ray_tri(o, d, arr[ti], arr[ti + 1], arr[ti + 2])
							if tt > 0.0 and tt < best_t:
								best_t = tt
					var hit_lat := 99.0
					if best_t < 1e8:
						hit_lat = best_t  # origin at lat 0, ray along right
					if hit_lat < 8.6:
						if run_start < 0.0:
							run_start = s_probe
							lat_sum = 0.0
							lat_n = 0
						run_end = s_probe
						lat_sum += hit_lat
						lat_n += 1
					else:
						if run_start >= 0.0 and lat_n > 0:
							print("PROTRUSION bridge=", bi, " side=", snappedf(side, 0.1), " h=", hh, " s=[", snappedf(run_start, 0.1), ",", snappedf(run_end, 0.1), "] hitlat_avg=", snappedf(lat_sum / float(lat_n), 0.2))
							run_start = -1.0
					s_probe += 0.5
				if run_start >= 0.0 and lat_n > 0:
					print("PROTRUSION bridge=", bi, " side=", snappedf(side, 0.1), " h=", hh, " s=[", snappedf(run_start, 0.1), ",", snappedf(run_end, 0.1), "] hitlat_avg=", snappedf(lat_sum / float(lat_n), 0.2))
	print("PILLARRAYS_DONE")
	quit(0)
