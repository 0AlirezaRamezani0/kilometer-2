extends SceneTree

func _initialize() -> void:
	call_deferred("_run")

func _dump(n: Node, depth: int, car_inv: Transform3D) -> void:
	var extra := ""
	if n is MeshInstance3D:
		var mi := n as MeshInstance3D
		if mi.mesh != null:
			# car-local AABB size via corners
			var a := mi.get_aabb()
			var mn := Vector3(1e9, 1e9, 1e9); var mx := Vector3(-1e9, -1e9, -1e9)
			for cx in [a.position.x, a.position.x + a.size.x]:
				for cy in [a.position.y, a.position.y + a.size.y]:
					for cz in [a.position.z, a.position.z + a.size.z]:
						var lp: Vector3 = car_inv * (mi.global_transform * Vector3(cx, cy, cz))
						mn = mn.min(lp); mx = mx.max(lp)
			extra = " AABBsize=" + str(mx - mn) + " min=" + str(mn)
	print("  ".repeat(depth), n.name, " <", n.get_class(), ">", extra)
	if depth < 4:
		for c in n.get_children():
			_dump(c, depth + 1, car_inv)

func _run() -> void:
	for idx in [3, 4, 5]:
		var entry := VehicleCatalog.get_entry(idx)
		print("=== idx=", idx, " id=", str(entry["id"]), " visual=", str(entry["visual_scene"]))
		var sc := load(str(entry["visual_scene"])) as PackedScene
		var inst := sc.instantiate() as Node3D
		root.add_child(inst)
		await process_frame
		await process_frame
		_dump(inst, 0, inst.global_transform.affine_inverse())
		var vm: VehicleVisualModel = null
		var stack: Array[Node] = [inst]
		while not stack.is_empty():
			var n: Node = stack.pop_back()
			if n is VehicleVisualModel:
				vm = n as VehicleVisualModel
			for c in n.get_children():
				stack.append(c)
		if vm != null:
			var pivs: Array = vm.wheel_pivots()
			print("  vm.wheel_pivots() size=", pivs.size())
			for p in pivs:
				var pn := p as Node3D
				print("    pivot node=", pn.name if pn != null else "null", " path=", str(pn.get_path()) if pn != null else "", " localpos=", str(pn.position) if pn != null else "")
		else:
			print("  NO VehicleVisualModel found")
		inst.queue_free()
		await process_frame
	print("TREE_DONE")
	quit(0)
