extends SceneTree

## Clean measurement on VISUAL scenes (no contact shadow): body union excluding
## wheel-pivot subtrees, upper-slab (y>=0.90) union for cabin hull, tri counts.
## Then controller alignment: resolved vis_wheel_* vs physics wheels.

func _initialize() -> void:
	call_deferred("_run")

func _under_any(n: Node, roots: Array) -> bool:
	var p: Node = n
	while p != null:
		if roots.has(p):
			return true
		p = p.get_parent()
	return false

func _measure_visual(idx: int) -> void:
	var entry := VehicleCatalog.get_entry(idx)
	var sc := load(str(entry["visual_scene"])) as PackedScene
	var inst := sc.instantiate() as Node3D
	root.add_child(inst)
	await process_frame
	await process_frame
	var vm: VehicleVisualModel = inst as VehicleVisualModel
	if vm == null:
		var stack0: Array[Node] = [inst]
		while not stack0.is_empty():
			var n0: Node = stack0.pop_back()
			if n0 is VehicleVisualModel:
				vm = n0 as VehicleVisualModel
			for c0 in n0.get_children():
				stack0.append(c0)
	var pivots: Array = vm.wheel_pivots() if vm != null else []
	var inv := inst.global_transform.affine_inverse()
	var mn := Vector3(1e9, 1e9, 1e9); var mx := Vector3(-1e9, -1e9, -1e9)
	var smn := Vector3(1e9, 1e9, 1e9); var smx := Vector3(-1e9, -1e9, -1e9)
	var tris := 0
	var stack: Array[Node] = [inst]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is MeshInstance3D and not _under_any(n, pivots):
			var mi := n as MeshInstance3D
			if mi.mesh != null:
				for s in range(mi.mesh.get_surface_count()):
					var arrs: Array = mi.mesh.surface_get_arrays(s)
					if arrs.size() > Mesh.ARRAY_INDEX and arrs[Mesh.ARRAY_INDEX] is PackedInt32Array:
						tris += (arrs[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
					elif arrs.size() > Mesh.ARRAY_VERTEX and arrs[Mesh.ARRAY_VERTEX] is PackedVector3Array:
						tris += (arrs[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
				var a := mi.get_aabb()
				for cx in [a.position.x, a.position.x + a.size.x]:
					for cy in [a.position.y, a.position.y + a.size.y]:
						for cz in [a.position.z, a.position.z + a.size.z]:
							var lp: Vector3 = inv * (mi.global_transform * Vector3(cx, cy, cz))
							mn = mn.min(lp); mx = mx.max(lp)
							if lp.y >= 0.90:
								smn = smn.min(lp); smx = smx.max(lp)
		for c in n.get_children():
			stack.append(c)
	print("VIS idx=", idx, " id=", str(entry["id"]), " body_size=", str(mx - mn), " body_min=", str(mn), " body_max=", str(mx), " tris=", tris)
	print("VIS idx=", idx, " slab90_size=", str(smx - smn), " slab90_min=", str(smn), " slab90_max=", str(smx))
	inst.queue_free()
	await process_frame

func _measure_controller(idx: int) -> void:
	var entry := VehicleCatalog.get_entry(idx)
	var sc := load(str(entry["vehicle_scene"])) as PackedScene
	var car := sc.instantiate() as Node3D
	root.add_child(car)
	for k in range(10):
		await process_frame
	var inv := car.global_transform.affine_inverse()
	var fields := ["vis_wheel_fl", "vis_wheel_fr", "vis_wheel_rl", "vis_wheel_rr"]
	var wnames := ["WheelFL", "WheelFR", "WheelRL", "WheelRR"]
	var worst := 0.0
	for si in range(4):
		var pv := car.get(fields[si]) as Node3D
		var pw := car.get_node_or_null(wnames[si]) as Node3D
		if pv != null and pw != null:
			var pv_local: Vector3 = inv * pv.global_transform.origin
			var pw_local: Vector3 = inv * pw.global_transform.origin
			var err := pv_local.distance_to(pw_local)
			worst = maxf(worst, err)
			print("CTRL idx=", idx, " ", wnames[si], " pivot=", pv.name, " pv=", str(pv_local), " phys=", str(pw_local), " err=", snappedf(err, 0.001))
		else:
			print("CTRL idx=", idx, " ", wnames[si], " NULL pv=", str(pv), " pw=", str(pw))
	print("CTRL idx=", idx, " worst_err=", snappedf(worst, 0.001), " rig=", str(car.get("wheels_in_visual_rig")))
	car.queue_free()
	await process_frame

func _run() -> void:
	for idx in [3, 4, 5]:
		await _measure_visual(idx)
	for idx in [3, 4, 5]:
		await _measure_controller(idx)
	print("MEASURE2_DONE")
	quit(0)
