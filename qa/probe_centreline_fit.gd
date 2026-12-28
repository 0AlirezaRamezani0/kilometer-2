extends SceneTree

## Direct centreline verification: down-ray road-edge scan vs the track data
## centreline, 5 s-offsets per station span. Uses create_trimesh_collision()
## like probe_ramps_centre.gd (proven pipeline).

var _space: PhysicsDirectSpaceState3D

func _init() -> void:
	call_deferred("_run")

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

func _road_at(s: float, lat: float) -> bool:
	var fr: Dictionary = GauntletTrackData.point_at(s)
	var p: Vector3 = fr["point"]
	var right: Vector3 = fr["right"]
	var o: Vector3 = p + right * lat + Vector3(0.0, 6.0, 0.0)
	var q := PhysicsRayQueryParameters3D.create(o, o - Vector3(0.0, 12.0, 0.0))
	q.collide_with_bodies = true
	q.collide_with_areas = false
	var hit: Dictionary = _space.intersect_ray(q)
	if hit.is_empty():
		return false
	var y: float = (hit["position"] as Vector3).y
	return absf(y - _profile_y_at(lat)) < 0.45

func _measure(s: float) -> float:
	var found: Dictionary = {}
	for side in [1, -1]:
		var best_edge: float = NAN
		var prev_ok := false
		var prev_lat := 0.0
		for lat_i in range(0, 29):
			var lat: float = float(side * lat_i) * 0.25
			if _road_at(s, lat):
				prev_ok = true
				prev_lat = lat
			elif prev_ok:
				best_edge = prev_lat
				break
		found[side] = best_edge
	var er: float = found.get(1, NAN)
	var el: float = found.get(-1, NAN)
	if not is_finite(er) or not is_finite(el):
		return NAN
	return (er + el) * 0.5


func _wall_rays(s: float) -> Array:
	var fr: Dictionary = GauntletTrackData.point_at(s)
	var c: Vector3 = fr["point"]
	var right: Vector3 = fr["right"]
	var out: Array = []
	for side in [1, -1]:
		var org: Vector3 = c + right * float(side) * 4.0 + Vector3(0.0, 1.24, 0.0)
		var q := PhysicsRayQueryParameters3D.create(org, org + right * float(side) * 12.0)
		q.collide_with_bodies = true
		q.collide_with_areas = false
		var hit: Dictionary = _space.intersect_ray(q)
		var dist: float = NAN
		if not hit.is_empty():
			dist = (org.distance_to(hit["position"] as Vector3)) * float(side)
		out.append(dist)
	return out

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
	print("CENTRELINE_FIT_BEGIN")
	var length := GauntletTrackData.track_length()
	var per_st: Dictionary = {}
	for st in range(36):
		var s0: float = float(st) / 36.0 * length
		for k in range(5):
			var s: float = s0 + float(k) / 5.0 * (length / 36.0)
			var shift: float = _measure(s)
			if is_finite(shift):
				var arr: Array = per_st.get(st, [])
				arr.append(shift)
				per_st[st] = arr
	for st in range(36):
		var arr: Array = per_st.get(st, [])
		if arr.is_empty():
			print("FIT st=", st, " UNKNOWN")
			continue
		arr.sort()
		var med: float = float(arr[arr.size() / 2])
		print("FIT st=", st, " n=", arr.size(), " median=", snappedf(med, 0.001), " samples=", arr)
	for st in range(36):
		var s0: float = float(st) / 36.0 * length
		for k in range(5):
			var s: float = s0 + float(k) / 5.0 * (length / 36.0)
			var wr: Array = _wall_rays(s)
			var dr: float = float(wr[0])
			var dl: float = float(wr[1])
			print("WALLS st=", st, " k=", k, " s=", snappedf(s, 0.1), " R=", snappedf(dr, 0.001) if is_finite(dr) else "INF", " L=", snappedf(dl, 0.001) if is_finite(dl) else "INF")
		print("CENTRELINE_FIT_DONE")
	quit(0)
