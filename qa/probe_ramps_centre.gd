extends SceneTree

## Phase A: centre-lat + cross profiles of ramps. Phase B: visual road centre
## per station from flat-edge detection (down rays), vs survey centreline.

func _init() -> void:
	call_deferred("_run")

var _space: PhysicsDirectSpaceState3D
var _flat_y := 0.0

func _clearance_at(s: float, lat: float) -> float:
	var fr: Dictionary = GauntletTrackData.point_at(fmod(s, GauntletTrackData.track_length()))
	var p: Vector3 = fr["point"]
	var right: Vector3 = fr["right"]
	var o: Vector3 = p + right * lat + Vector3(0.0, 6.0, 0.0)
	var q := PhysicsRayQueryParameters3D.create(o, o - Vector3(0.0, 12.0, 0.0))
	var hit: Dictionary = _space.intersect_ray(q)
	if hit.is_empty():
		return -99.0
	return (hit["position"] as Vector3).y - _profile_y_at(lat)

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
	_flat_y = GauntletTrackData.FLAT_Y
	print("RAMPPROF_BEGIN")
	var ramps: Array = [
		["r1", 24.0, 27.0, 0.375], ["r6", 120.0, 126.0, 0.375],
		["r9", 246.0, 250.5, 0.375], ["r14", 492.0, 495.0, 0.375],
		["r17", 507.0, 511.5, 0.375], ["r23", 787.5, 792.0, 0.375],
		["r19", 609.0, 612.0, 0.375], ["r22", 748.5, 751.5, 0.75],
		["r26", 868.5, 873.0, 0.375], ["r11", 385.5, 388.5, -2.25],
		["r29", 1006.5, 1008.0, -2.25],
	]
	for rg in ramps:
		var label: String = str(rg[0])
		var s0: float = float(rg[1]); var s1: float = float(rg[2]); var latm: float = float(rg[3])
		var seq: Array = []
		var ss: float = s0 - 4.5
		var peak_s := s0
		var peak_h := -99.0
		while ss <= s1 + 4.51:
			var h: float = _clearance_at(ss, latm)
			seq.append("%.1f:%.2f" % [ss, h])
			if h > peak_h:
				peak_h = h
				peak_s = ss
			ss += 0.75
		print("RAMP %s centre lat=%.2f %s" % [label, latm, " ".join(seq)])
		var cross: Array = []
		var ll := -5.25
		while ll <= 5.26:
			cross.append("%.2f:%.2f" % [ll, _clearance_at(peak_s, ll)])
			ll += 0.75
		print("RAMP %s cross@peak(s=%.1f) %s" % [label, peak_s, " ".join(cross)])
	print("RAMPPROF_END")
	print("CENTRE_BEGIN")
	var total: float = GauntletTrackData.track_length()
	for sti in range(36):
		var sc: float = float(sti) / 36.0 * total
		var centres: Array = []
		for ds in [-3.0, -1.5, 0.0, 1.5, 3.0]:
			var fr: Dictionary = GauntletTrackData.point_at(fmod(sc + ds, total))
			var p: Vector3 = fr["point"]
			var right: Vector3 = fr["right"]
			var samples: Array = []
			var ll2 := -7.0
			while ll2 <= 7.01:
				var o: Vector3 = p + right * ll2 + Vector3(0.0, 6.0, 0.0)
				var q := PhysicsRayQueryParameters3D.create(o, o - Vector3(0.0, 12.0, 0.0))
				var hit: Dictionary = _space.intersect_ray(q)
				var clr := 9.9
				if not hit.is_empty():
					clr = (hit["position"] as Vector3).y - _profile_y_at(ll2)
				samples.append([ll2, clr])
				ll2 += 0.25
			# edges: from outside in, first lat where clearance < 0.18 sustained x3
			var edge_r := 99.0
			var edge_l := -99.0
			for i in range(samples.size() - 3):
				if edge_l < -50.0 and float(samples[i][1]) < 0.18 and float(samples[i + 1][1]) < 0.18 and float(samples[i + 2][1]) < 0.18:
					edge_l = float(samples[i][0])
				if edge_r > 50.0 and float(samples[samples.size() - 1 - i][1]) < 0.18 and float(samples[samples.size() - 2 - i][1]) < 0.18 and float(samples[samples.size() - 3 - i][1]) < 0.18:
					edge_r = float(samples[samples.size() - 1 - i][0])
			if edge_r < 50.0 and edge_l > -50.0:
				centres.append((edge_l + edge_r) * 0.5)
		centres.sort()
		var medc := 0.0
		if not centres.is_empty():
			medc = float(centres[centres.size() / 2])
		print("CENTRE st=%d shift=%+.3f samples=%s" % [sti, medc, str(centres)])
	print("CENTRE_END")
	quit(0)
