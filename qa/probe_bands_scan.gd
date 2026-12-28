extends SceneTree

## Fine crate-cluster scan (0.25 m grid, spline centreline coords).
## Flood-fill clusters of cells with clearance > threshold; prints bbox + max
## height per cluster so colliders can be generated from measured boxes.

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

func _clearance(s: float, lat: float) -> float:
	var fr: Dictionary = GauntletTrackData.point_at(fmod(s, GauntletTrackData.track_length()))
	var p: Vector3 = fr["point"]
	var right: Vector3 = fr["right"]
	var o: Vector3 = p + right * lat + Vector3(0.0, 6.0, 0.0)
	var q := PhysicsRayQueryParameters3D.create(o, o - Vector3(0.0, 12.0, 0.0))
	q.collide_with_bodies = true
	q.collide_with_areas = false
	var hit: Dictionary = _space.intersect_ray(q)
	if hit.is_empty():
		return -99.0
	return (hit["position"] as Vector3).y - _profile_y_at(lat)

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
	print("CRATEFINE_BEGIN")
	var windows: Array = [
		[186.0, 214.0, -5.5, 5.5, 0.5, 0.25],
		[148.0, 190.0, -5.5, 5.5, 0.5, 0.5],
		[420.0, 478.0, -5.5, 5.5, 0.5, 0.5],
		[705.0, 738.0, -5.5, 5.5, 0.5, 0.5],
		[815.0, 842.0, -5.5, 5.5, 0.5, 0.5],
		[928.0, 956.0, -5.5, 5.5, 0.5, 0.5],
	]
	for w in windows:
		var s0: float = float(w[0])
		var s1: float = float(w[1])
		var l0: float = float(w[2])
		var l1: float = float(w[3])
		var thr: float = float(w[4])
		var step: float = float(w[5])
		var ns: int = int(round((s1 - s0) / step)) + 1
		var nl: int = int(round((l1 - l0) / step)) + 1
		var grid: Dictionary = {}
		for i in range(ns):
			for j in range(nl):
				var s: float = s0 + float(i) * step
				var lat: float = l0 + float(j) * step
				var c: float = _clearance(s, lat)
				if c > thr and c <= 3.0:
					grid[Vector2i(i, j)] = c
		var visited: Dictionary = {}
		for cell in grid.keys():
			if visited.has(cell):
				continue
			var queue: Array = [cell]
			visited[cell] = true
			var cells: Array = []
			var qi := 0
			while qi < queue.size():
				var cur: Vector2i = queue[qi]
				qi += 1
				cells.append(cur)
				for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(-1, -1)]:
					var nb: Vector2i = cur + d
					if grid.has(nb) and not visited.has(nb):
						visited[nb] = true
						queue.append(nb)
			if cells.size() < 6:
				continue
			var mn_i := 1 << 30
			var mx_i := -1
			var mn_j := 1 << 30
			var mx_j := -1
			var hmax := 0.0
			for c in cells:
				mn_i = mini(mn_i, c.x)
				mx_i = maxi(mx_i, c.x)
				mn_j = mini(mn_j, c.y)
				mx_j = maxi(mx_j, c.y)
				hmax = maxf(hmax, float(grid[c]))
			print("CLUSTER win_s=[", s0, ",", s1, "] thr=", thr,
				" s=[", snappedf(s0 + float(mn_i) * step, 0.01), ",", snappedf(s0 + float(mx_i) * step, 0.01),
				"] lat=[", snappedf(l0 + float(mn_j) * step, 0.01), ",", snappedf(l0 + float(mx_j) * step, 0.01),
				"] hmax=", snappedf(hmax, 0.01), " cells=", cells.size())
	print("CRATEFINE_DONE")
	quit(0)
