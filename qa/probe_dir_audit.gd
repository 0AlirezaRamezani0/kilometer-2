extends SceneTree

## Direction/size audit probe:
## A) ramp height profiles from art raycasts (face side per ramp)
## B) mesh dump in the start corridor (bridge/truss/underpass extra model names)
## C) grid car headings vs spline tangent
## D) width scan across the road at two stations

func _ray_down(space: PhysicsDirectSpaceState3D, from: Vector3, len: float = 14.0) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * len)
	q.collide_with_bodies = true
	q.collide_with_areas = false
	return space.intersect_ray(q)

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
	print("BUILT waited=", waited)
	await process_frame
	await physics_frame
	var space := root.world_3d.direct_space_state
	# --- A) ramp profiles ---
	var zones: Array = []
	for r in GauntletPropData.RAMPS_DESC:
		zones.append(["DESC", r])
	for r in GauntletPropData.RAMPS_ASC:
		zones.append(["ASC", r])
	for z in zones:
		var kind := str(z[0])
		var r: Array = z[1]
		var lat_c := (float(r[2]) + float(r[3])) * 0.5
		var vals: Array[String] = []
		var s := float(r[0]) - 4.0
		while s <= float(r[1]) + 4.0:
			var p: Vector3 = (GauntletTrackData.pose_at(s, lat_c).origin + Vector3(0, 6, 0))
			var hit := _ray_down(space, p)
			if hit.has("position"):
				var h := (hit["position"] as Vector3).y - GauntletTrackData.FLAT_Y
				vals.append("%.2f" % h)
			else:
				vals.append("  -- ")
			s += 1.5
		print("RAMP ", kind, " s=", str(r[0]), "..", str(r[1]), " lat=", str(r[2]), "..", str(r[3]), " profile=", " ".join(vals))
	# --- B) corridor mesh dump near start (s in [940,1014] U [0,90]) ---
	var rows: Array = []
	var stack: Array[Node] = [race]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is MeshInstance3D:
			var mi := n as MeshInstance3D
			if mi.mesh != null and mi.is_visible_in_tree():
				var wa: AABB = mi.global_transform * mi.get_aabb()
				var cen := wa.get_center()
				var st: Dictionary = GauntletTrackData.nearest_on_track(cen)
				var ss := float(st.get("progress", -1.0))
				var sl := float(st.get("lateral", 99.0))
				if (ss >= 940.0 or ss <= 90.0) and absf(sl) < 13.0:
					rows.append([wa.size.length(), mi.name, ss, sl, wa.size, cen])
		for c in n.get_children():
			stack.append(c)
	rows.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) > float(b[0]))
	print("CORRIDOR meshes=", rows.size())
	for r in rows.slice(0, 28):
		print("  MESH ", str(r[1]), " s=", snappedf(float(r[2]), 0.1), " lat=", snappedf(float(r[3]), 0.1), " size=", str(r[4]))
	# --- C) grid headings ---
	var cars: Array[Node] = []
	var stack2: Array[Node] = [race]
	while not stack2.is_empty():
		var n2: Node = stack2.pop_back()
		if n2 is VehicleBody3D:
			cars.append(n2)
		for c2 in n2.get_children():
			stack2.append(c2)
	for car in cars:
		var cb := car as Node3D
		var st2: Dictionary = GauntletTrackData.nearest_on_track(cb.global_position)
		var ss2 := float(st2.get("s", 0.0))
		var tang: Vector3 = GauntletTrackData.point_at(ss2)["tangent"]
		var fwd: Vector3 = cb.global_transform.basis.z.normalized()
		print("GRIDCAR s=", snappedf(ss2, 0.1), " lat=", snappedf(float(st2.get("lateral", 0.0)), 0.1), " fwd_dot_tangent=", snappedf(fwd.dot(tang), 0.01))
	# --- D) width scans ---
	for station in [990.0, 300.0]:
		var line := "WIDTH s=%.0f y(lat -12..12): " % station
		var lat := -12.0
		while lat <= 12.01:
			var p2: Vector3 = (GauntletTrackData.pose_at(station, lat).origin + Vector3(0, 6, 0))
			var hit2 := _ray_down(space, p2)
			if hit2.has("position"):
				line += "%+.2f " % ((hit2["position"] as Vector3).y - GauntletTrackData.FLAT_Y)
			else:
				line += "  --  "
			lat += 0.75
		print(line)
	print("DIR_AUDIT_DONE")
	quit(0)
