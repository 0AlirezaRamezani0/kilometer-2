extends SceneTree

## Phase 5 acceptance: max excess of WedgeRepairPatches triangles above the
## TRUE track profile (profile_y_at incl. b1 deck lift), measured after the
## race build has applied runtime prune. Target: <= 0.100 m, 0 NaN.

func _initialize() -> void:
	call_deferred("_run")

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
	var wedge := race.get_node_or_null("GauntletTrack/WedgeRepairPatches") as MeshInstance3D
	if wedge == null or wedge.mesh == null:
		push_error("WEDGE_ACCEPT: wedge missing")
		quit(1)
		return
	var gt := wedge.global_transform
	var max_excess := -99.0
	var over10 := 0
	var over45 := 0
	var tris := 0
	var nan := false
	for si in range(wedge.mesh.get_surface_count()):
		var arrs: Array = wedge.mesh.surface_get_arrays(si)
		var verts: PackedVector3Array = arrs[Mesh.ARRAY_VERTEX]
		var idx: PackedInt32Array = arrs[Mesh.ARRAY_INDEX]
		for t in range(0, idx.size() - 2, 3):
			var c: Vector3 = (verts[idx[t]] + verts[idx[t + 1]] + verts[idx[t + 2]]) / 3.0
			var cw: Vector3 = gt * c
			if is_nan(cw.x) or is_nan(cw.y) or is_nan(cw.z):
				nan = true
				continue
			var nd: Dictionary = GauntletTrackData.nearest_on_track(cw)
			var s: float = GauntletTrackData.wrap_progress(float(nd["progress"]))
			var lat: float = float(nd["lateral"])
			var excess: float = cw.y - GauntletTrackData.profile_y_at(s, lat)
			tris += 1
			max_excess = maxf(max_excess, excess)
			if excess > 0.10:
				over10 += 1
			if excess > 0.45:
				over45 += 1
	print("WEDGE_ACCEPT tris=%d max_excess=%.4f over_0.10=%d over_0.45=%d nan=%s" %
		[tris, max_excess, over10, over45, str(nan)])
	if nan or max_excess > 0.1005 or over45 > 0:
		push_error("WEDGE_ACCEPT_FAIL")
		quit(1)
		return
	print("WEDGE_ACCEPT_PASS")
	quit(0)
