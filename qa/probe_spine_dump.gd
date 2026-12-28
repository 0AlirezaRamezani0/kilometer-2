extends SceneTree

## Dumps smoothed clearance height-grids for the three diagonal spine bands
## so the collision builder can emit matching drivable surfaces. Writes a
## GDScript data file directly.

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
		return 0.0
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
	print("SPINE_DUMP_BEGIN")
	var bands: Array = [
		["band1", 147.0, 191.0, -5.5, 3.25],
		["band2", 427.0, 478.0, -4.75, 2.75],
		["band3", 709.0, 739.0, -1.75, 2.75],
	]
	var s_step := 0.75
	var l_step := 0.25
	var out := FileAccess.open("res://scripts/race/gauntlet_spine_data.gd", FileAccess.WRITE)
	out.store_line("class_name GauntletSpineData")
	out.store_line("extends RefCounted")
	out.store_line("")
	out.store_line("## Measured clearance height-grids (metres above the ribbon profile)")
	out.store_line("## for the three diagonal spine bands, sampled from the GLB art with")
	out.store_line("## vertical rays (qa/probe_spine_dump.gd) and smoothed. The collision")
	out.store_line("## builder replays them as drivable surfaces so cars ride OVER the")
	out.store_line("## crowned spines instead of sinking through them. Rows run along s")
	out.store_line("## (S_STEP), columns along lateral (L_STEP) from LAT0.")
	out.store_line("const S_STEP := 0.75")
	out.store_line("const L_STEP := 0.25")
	out.store_line("static var BANDS: Dictionary = {")
	for b in bands:
		var bname: String = str(b[0])
		var s0: float = float(b[1])
		var s1: float = float(b[2])
		var l0: float = float(b[3])
		var l1: float = float(b[4])
		var rows: int = int(round((s1 - s0) / s_step)) + 1
		var cols: int = int(round((l1 - l0) / l_step)) + 1
		var grid: Array = []
		for i in range(rows):
			var row: Array = []
			for j in range(cols):
				var cv: float = _clearance(s0 + float(i) * s_step, l0 + float(j) * l_step)
				# Rays under the overhead bridges hit the deck (clearance ~3.5):
				# mask those cells; qa/fix_spine_band1.py re-extrapolates the
				# crown diagonally under the bridge afterwards.
				row.append(cv if cv <= 1.6 else 0.0)
			grid.append(row)
		# smooth (3-tap along s then along lat), clamp to spine crown range
		var sm: Array = []
		for i in range(rows):
			var row2: Array = []
			for j in range(cols):
				var v := 0.0
				var n := 0.0
				for di in [-1, 0, 1]:
					for dj in [-1, 0, 1]:
						var ii: int = i + di
						var jj: int = j + dj
						if ii >= 0 and ii < rows and jj >= 0 and jj < cols:
							v += float((grid[ii] as Array)[jj])
							n += 1.0
				var h: float = v / n
				row2.append(clampf(h, 0.0, 1.25))
			sm.append(row2)
		var flat: Array[String] = []
		var hmax := 0.0
		for i in range(rows):
			for j in range(cols):
				var h: float = float((sm[i] as Array)[j])
				if h < 0.03:
					h = 0.0
				hmax = maxf(hmax, h)
				flat.append("%.3f" % h)
		print("BAND ", bname, " rows=", rows, " cols=", cols, " hmax=", snappedf(hmax, 0.001))
		out.store_line("\t\"" + bname + "\": [" + str(s0) + ", " + str(l0) + ", " + str(rows) + ", " + str(cols) + ", PackedFloat32Array([" + ",".join(flat) + "])],")
	out.store_line("}")
	out.close()
	print("SPINE_DUMP_DONE")
	quit(0)
