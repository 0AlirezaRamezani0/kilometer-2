extends SceneTree

## Obstacle inventory v2: (1) per-lat median clearance of visual road vs ribbon
## profile, (2) wall-ray deviations per station, (3) height profiles along
## suspected ramps, (4) crate-stack boxes (h>0.5 sub-clusters).

func _init() -> void:
	call_deferred("_run")

var _space: PhysicsDirectSpaceState3D

func _ray_down(o: Vector3) -> float:
	var q := PhysicsRayQueryParameters3D.create(o, o - Vector3(0.0, 12.0, 0.0))
	var hit: Dictionary = _space.intersect_ray(q)
	if hit.is_empty():
		return -99.0
	return (hit["position"] as Vector3).y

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

func _run() -> void:
	var packed := load("res://assets/race/gauntlet.glb") as PackedScene
	var track := packed.instantiate() as Node3D
	track.scale = Vector3.ONE * GauntletTrackData.TRACK_SCALE
	root.add_child(track)
	await process_frame
	await process_frame
	var stack: Array = [track]
	while not stack.is_empty():
		var nd: Node = stack.pop_back()
		if nd is MeshInstance3D:
			var mi := nd as MeshInstance3D
			if mi.mesh != null and mi.mesh.get_surface_count() > 0:
				mi.create_trimesh_collision()
		for c in nd.get_children():
			stack.append(c)
	for _i in range(6):
		await physics_frame
	_space = root.world_3d.direct_space_state
	var total: float = GauntletTrackData.track_length()
	var flat_y: float = GauntletTrackData.FLAT_Y
	# (1) per-lat median clearance
	var lats: Array = []
	var lv := -6.0
	while lv <= 6.01:
		lats.append(lv)
		lv += 0.75
	var per_lat: Dictionary = {}
	for lj in range(lats.size()):
		per_lat[lj] = []
	var s_step := 3.0
	var s := 0.0
	var si := 0
	var grid: Dictionary = {}
	while s < total:
		var fr: Dictionary = GauntletTrackData.point_at(s)
		var p: Vector3 = fr["point"]
		var right: Vector3 = fr["right"]
		for lj in range(lats.size()):
			var lat: float = lats[lj]
			var hy: float = _ray_down(p + right * lat + Vector3(0.0, 6.0, 0.0))
			if hy > -50.0:
				var clr: float = hy - flat_y - _profile_y_at(lat)
				grid[str(si) + ":" + str(lj)] = clr
				if absf(clr) < 1.2:
					(per_lat[lj] as Array).append(clr)
		si += 1
		s += s_step
	for lj in range(lats.size()):
		var arr: Array = per_lat[lj]
		arr.sort()
		var med := 0.0
		if not arr.is_empty():
			med = float(arr[arr.size() / 2])
		print("LATMED lat=%.2f median_clear=%.3f n=%d" % [float(lats[lj]), med, arr.size()])
	# (2) wall deviations (only big ones)
	print("WALLDEV_BEGIN")
	for hh in [0.75, 1.24, 2.0]:
		var wst := 0
		while wst < 36:
			var fr2: Dictionary = GauntletTrackData.point_at(float(wst) / 36.0 * total)
			var p2: Vector3 = fr2["point"]
			var r2: Vector3 = fr2["right"]
			for side in [1.0, -1.0]:
				var expd: float = _profile_lat_at(float(hh), side)
				var o2: Vector3 = p2 + Vector3(0.0, float(hh), 0.0)
				var q2 := PhysicsRayQueryParameters3D.create(o2, o2 + r2 * side * 13.0)
				var hit2: Dictionary = _space.intersect_ray(q2)
				if hit2.is_empty():
					continue
				var dist: float = ((hit2["position"] as Vector3) - p2).dot(r2 * side)
				var dev: float = dist - expd
				if absf(dev) > 0.6:
					print("WALLDEV st=%d side=%d h=%.2f dev=%+.2f dist=%.2f exp=%.2f" % [wst, int(side), float(hh), dev, dist, expd])
			wst += 1
	print("WALLDEV_END")
	# (3) ramp profiles: for each range, scan lat of max clearance then profile along s
	print("PROFILES_BEGIN")
	var ranges: Array = [[24.0, 27.0], [120.0, 126.0], [246.0, 250.5], [492.0, 495.0], [507.0, 511.5], [787.5, 792.0], [385.5, 388.5], [609.0, 612.0], [748.5, 751.5], [868.5, 873.0], [1006.5, 1008.0]]
	for rg in ranges:
		var s0: float = float(rg[0]); var s1: float = float(rg[1])
		var best_lat := 0.0
		var best_h := -99.0
		var probe_s: float = s0
		while probe_s <= s1:
			var fr3: Dictionary = GauntletTrackData.point_at(probe_s)
			var p3: Vector3 = fr3["point"]
			var r3: Vector3 = fr3["right"]
			var ll := -4.5
			while ll <= 4.51:
				var hy3: float = _ray_down(p3 + r3 * ll + Vector3(0.0, 6.0, 0.0))
				var clr3: float = hy3 - flat_y - _profile_y_at(ll)
				if clr3 > best_h:
					best_h = clr3
					best_lat = ll
				ll += 0.75
			probe_s += 1.5
		var seq: Array = []
		var ss: float = s0 - 3.0
		while ss <= s1 + 3.01:
			var fr4: Dictionary = GauntletTrackData.point_at(fmod(ss, total))
			var p4: Vector3 = fr4["point"]
			var r4: Vector3 = fr4["right"]
			var hy4: float = _ray_down(p4 + r4 * best_lat + Vector3(0.0, 6.0, 0.0))
			seq.append("%.1f:%.2f" % [ss, hy4 - flat_y - _profile_y_at(best_lat)])
			ss += 1.5
		print("PROFILE range=[%.0f,%.0f] lat=%.2f data=%s" % [s0, s1, best_lat, " ".join(seq)])
	print("PROFILES_END")
	# (4) crate boxes: sub-cluster grid cells h>0.55 (s_step 3 grid too coarse -> rescan fine in crate zones)
	print("CRATES_BEGIN")
	var crate_zones: Array = [[40.0, 62.0], [100.0, 122.0], [740.0, 800.0], [490.0, 516.0], [850.0, 868.0], [240.0, 256.0], [180.0, 215.0]]
	for zn in crate_zones:
		var zs0: float = float(zn[0]); var zs1: float = float(zn[1])
		var cellsmap: Dictionary = {}
		var ss2: float = zs0
		var sidx := 0
		while ss2 <= zs1:
			var fr5: Dictionary = GauntletTrackData.point_at(ss2)
			var p5: Vector3 = fr5["point"]
			var r5: Vector3 = fr5["right"]
			var lj2 := 0
			var ll2 := -5.25
			while ll2 <= 5.26:
				var hy5: float = _ray_down(p5 + r5 * ll2 + Vector3(0.0, 6.0, 0.0))
				var clr5: float = hy5 - flat_y - _profile_y_at(ll2)
				if clr5 > 0.55:
					cellsmap[str(sidx) + ":" + str(lj2)] = clr5
				lj2 += 1
				ll2 += 0.75
			sidx += 1
			ss2 += 1.5
		var visited2 := {}
		for key in cellsmap.keys():
			if visited2.has(key):
				continue
			var parts2: PackedStringArray = str(key).split(":")
			var queue2: Array = [[int(parts2[0]), int(parts2[1])]]
			visited2[key] = true
			var cells2: Array = []
			while not queue2.is_empty():
				var cur2: Array = queue2.pop_back()
				cells2.append(cur2)
				for ds2 in [-1, 0, 1]:
					for dl2 in [-1, 0, 1]:
						var nk2: String = str(int(cur2[0]) + ds2) + ":" + str(int(cur2[1]) + dl2)
						if not visited2.has(nk2) and cellsmap.has(nk2):
							visited2[nk2] = true
							queue2.append([int(cur2[0]) + ds2, int(cur2[1]) + dl2])
			var smin2 := 1e18; var smax2 := -1e18; var lmin2 := 1e18; var lmax2 := -1e18; var hmax2 := -1e18
			for c2 in cells2:
				var sv2: float = zs0 + float(int(c2[0])) * 1.5
				var lv2: float = -5.25 + float(int(c2[1])) * 0.75
				smin2 = minf(smin2, sv2); smax2 = maxf(smax2, sv2)
				lmin2 = minf(lmin2, lv2); lmax2 = maxf(lmax2, lv2)
				hmax2 = maxf(hmax2, float(cellsmap[str(int(c2[0])) + ":" + str(int(c2[1]))]))
			print("CRATEBOX zone=[%.0f,%.0f] s=[%.1f,%.1f] lat=[%.2f,%.2f] hmax=%.2f cells=%d" % [zs0, zs1, smin2, smax2, lmin2, lmax2, hmax2, cells2.size()])
	print("CRATES_END")
	quit(0)
