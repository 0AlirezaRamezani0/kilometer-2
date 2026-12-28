extends SceneTree

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	for idx in [3, 4, 5]:
		var entry := VehicleCatalog.get_entry(idx)
		var sc := load(str(entry["visual_scene"])) as PackedScene
		var inst := sc.instantiate() as Node3D
		root.add_child(inst)
		await process_frame
		await process_frame
		var inv := inst.global_transform.affine_inverse()
		var rows: Array = []
		var stack: Array[Node] = [inst]
		while not stack.is_empty():
			var n: Node = stack.pop_back()
			if n is MeshInstance3D:
				var mi := n as MeshInstance3D
				if mi.mesh != null:
					var a := mi.get_aabb()
					var mn := Vector3(1e9, 1e9, 1e9); var mx := Vector3(-1e9, -1e9, -1e9)
					for cx in [a.position.x, a.position.x + a.size.x]:
						for cy in [a.position.y, a.position.y + a.size.y]:
							for cz in [a.position.z, a.position.z + a.size.z]:
								var lp: Vector3 = inv * (mi.global_transform * Vector3(cx, cy, cz))
								mn = mn.min(lp); mx = mx.max(lp)
					var sz := mx - mn
					rows.append([sz.x * sz.y * sz.z, str(mi.get_path()), sz, mn, mi.visible, mi.mesh.get_surface_count()])
			for c in n.get_children():
				stack.append(c)
		rows.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) > float(b[0]))
		print("=== idx=", idx, " id=", str(entry["id"]), " meshes=", rows.size())
		for r in rows.slice(0, 6):
			print("  vol=", snappedf(float(r[0]), 0.01), " size=", str(r[2]), " min=", str(r[3]), " vis=", str(r[4]), " surfs=", str(r[5]), " path=", str(r[1]))
		inst.queue_free()
		await process_frame
	print("BIGMESH_DONE")
	quit(0)
