extends SceneTree

func _initialize() -> void:
	call_deferred("_run")

func _under_any(n: Node, roots: Array) -> bool:
	var p: Node = n
	while p != null:
		if roots.has(p):
			return true
		p = p.get_parent()
	return false

func _run() -> void:
	for idx in [3, 4, 5]:
		var entry := VehicleCatalog.get_entry(idx)
		var sc := load(str(entry["visual_scene"])) as PackedScene
		var inst := sc.instantiate() as Node3D
		root.add_child(inst)
		await process_frame
		await process_frame
		var vm: VehicleVisualModel = inst as VehicleVisualModel
		if vm == null:
			var s0: Array[Node] = [inst]
			while not s0.is_empty():
				var n0: Node = s0.pop_back()
				if n0 is VehicleVisualModel:
					vm = n0 as VehicleVisualModel
				for c0 in n0.get_children():
					s0.append(c0)
		var pivots: Array = vm.wheel_pivots() if vm != null else []
		var inv := inst.global_transform.affine_inverse()
		print("=== idx=", idx, " id=", str(entry["id"]))
		var stack: Array[Node] = [inst]
		while not stack.is_empty():
			var n: Node = stack.pop_back()
			if n is MeshInstance3D and not _under_any(n, pivots):
				var mi := n as MeshInstance3D
				if mi.mesh != null:
					var a := mi.get_aabb()
					var mn := Vector3(1e9, 1e9, 1e9); var mx := Vector3(-1e9, -1e9, -1e9)
					for cx in [a.position.x, a.position.x + a.size.x]:
						for cy in [a.position.y, a.position.y + a.size.y]:
							for cz in [a.position.z, a.position.z + a.size.z]:
								var lp: Vector3 = inv * (mi.global_transform * Vector3(cx, cy, cz))
								mn = mn.min(lp); mx = mx.max(lp)
					var wide := maxf(absf(mn.x), absf(mx.x)) > 0.93
					var glassy := mx.y > 1.0 and (mx - mn).x < 1.75 and (mx - mn).y > 0.2
					if wide or glassy:
						print("  MESH ", mi.name, " size=", str(mx - mn), " min=", str(mn), " max=", str(mx))
			for c in n.get_children():
				stack.append(c)
		inst.queue_free()
		await process_frame
	print("WIDE_DONE")
	quit(0)
