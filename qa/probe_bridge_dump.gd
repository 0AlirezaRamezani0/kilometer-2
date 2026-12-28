extends SceneTree

## Dump visual meshes whose AABB intersects the road corridor at the three
## bridge spans, to identify the extra model under the (first) bridge.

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
	var windows := [[165.0, 230.0], [520.0, 590.0], [660.0, 720.0]]
	var rows: Array = []
	var stack: Array[Node] = [race]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is MeshInstance3D:
			var mi := n as MeshInstance3D
			if mi.mesh != null and mi.is_visible_in_tree():
				# skip grid cars (near s 940-1014) by corridor windows test anyway
				var wa: AABB = mi.global_transform * mi.get_aabb()
				var cen := wa.get_center()
				var st: Dictionary = GauntletTrackData.nearest_on_track(cen)
				var ss := float(st.get("progress", -1.0))
				var sl := float(st.get("lateral", 99.0))
				if absf(sl) < 12.0:
					for w in windows:
						if ss >= float(w[0]) and ss <= float(w[1]):
							rows.append([ss, sl, mi.name, wa.size, wa.position, str(mi.get_path()).split("/")[-2] if "/" in str(mi.get_path()) else ""])
							break
		for c in n.get_children():
			stack.append(c)
	rows.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]) or (is_equal_approx(float(a[0]), float(b[0])) and float(a[1]) < float(b[1])))
	print("BRIDGE meshes=", rows.size())
	for r in rows:
		print("  M s=", snappedf(float(r[0]), 0.1), " lat=", snappedf(float(r[1]), 0.1), " name=", str(r[2]), " size=", str(r[3]), " min=", str(r[4]), " parent=", str(r[5]))
	print("BRIDGE_DUMP_DONE")
	quit(0)
