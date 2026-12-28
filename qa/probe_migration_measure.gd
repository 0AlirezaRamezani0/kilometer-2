extends SceneTree

## Migration measurement probe: per catalog car, report visual body union AABB
## (excluding wheel subtrees), wheel pivot vs physics-wheel alignment, tri count,
## and current hull sizes. Output parsed by the migration patch step.

func _initialize() -> void:
	call_deferred("_run")

func _aabb_corners(a: AABB) -> Array[Vector3]:
	var pts: Array[Vector3] = []
	for sx in [-1.0, 1.0]:
		for sy in [-1.0, 1.0]:
			for sz in [-1.0, 1.0]:
				pts.append(a.position + Vector3(a.size.x * (0.5 if sx < 0.0 else 1.0) * (1.0 if sx > 0.0 else 0.0), 0, 0))
	# simpler explicit corners:
	pts.clear()
	var x0 := a.position.x; var x1 := a.position.x + a.size.x
	var y0 := a.position.y; var y1 := a.position.y + a.size.y
	var z0 := a.position.z; var z1 := a.position.z + a.size.z
	for cx in [x0, x1]:
		for cy in [y0, y1]:
			for cz in [z0, z1]:
				pts.append(Vector3(cx, cy, cz))
	return pts

func _under_any(n: Node, roots: Array) -> bool:
	var p: Node = n
	while p != null:
		if roots.has(p):
			return true
		p = p.get_parent()
	return false

func _run() -> void:
	for idx in range(VehicleCatalog.get_count()):
		var entry := VehicleCatalog.get_entry(idx)
		var vid := str(entry["id"])
		var scene := load(str(entry["vehicle_scene"])) as PackedScene
		if scene == null:
			print("MEASURE idx=", idx, " id=", vid, " LOAD_FAIL")
			continue
		var car := scene.instantiate() as Node3D
		root.add_child(car)
		await process_frame
		await process_frame
		var vm: VehicleVisualModel = null
		var stack: Array[Node] = [car]
		var meshes: Array[MeshInstance3D] = []
		while not stack.is_empty():
			var n: Node = stack.pop_back()
			if n is VehicleVisualModel:
				vm = n as VehicleVisualModel
			if n is MeshInstance3D:
				meshes.append(n as MeshInstance3D)
			for c in n.get_children():
				stack.append(c)
		var pivots: Array = []
		if vm != null:
			pivots = vm.wheel_pivots()
		var inv := car.global_transform.affine_inverse()
		var mn := Vector3(1e9, 1e9, 1e9)
		var mx := Vector3(-1e9, -1e9, -1e9)
		var mn_all := Vector3(1e9, 1e9, 1e9)
		var mx_all := Vector3(-1e9, -1e9, -1e9)
		var tris := 0
		for mi in meshes:
			if mi.mesh == null:
				continue
			for s in range(mi.mesh.get_surface_count()):
				var arrs: Array = mi.mesh.surface_get_arrays(s)
				if arrs.size() > Mesh.ARRAY_INDEX and arrs[Mesh.ARRAY_INDEX] is PackedInt32Array:
					tris += (arrs[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
				elif arrs.size() > Mesh.ARRAY_VERTEX and arrs[Mesh.ARRAY_VERTEX] is PackedVector3Array:
					tris += (arrs[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
			var local_pts := _aabb_corners(mi.get_aabb())
			for pt in local_pts:
				var lp: Vector3 = inv * (mi.global_transform * pt)
				mn_all = mn_all.min(lp); mx_all = mx_all.max(lp)
				if not _under_any(mi, pivots):
					mn = mn.min(lp); mx = mx.max(lp)
		var body_size := mx - mn
		var all_size := mx_all - mn_all
		var hull_info := "?"
		var lh := car.get_node_or_null("CollisionLowerHull") as CollisionShape3D
		var uh := car.get_node_or_null("CollisionUpperCabin") as CollisionShape3D
		if lh != null and lh.shape is BoxShape3D:
			hull_info += " lower=" + str((lh.shape as BoxShape3D).size) + "@" + str(lh.position)
		if uh != null and uh.shape is BoxShape3D:
			hull_info += " cabin=" + str((uh.shape as BoxShape3D).size) + "@" + str(uh.position)
		var wheel_info := ""
		var slot_names := ["WheelFL", "WheelFR", "WheelRL", "WheelRR"]
		for si in range(4):
			var pw := car.get_node_or_null(slot_names[si]) as Node3D
			var pv: Node3D = pivots[si] as Node3D if si < pivots.size() else null
			if pw != null and pv != null:
				var pw_local: Vector3 = inv * pw.global_transform.origin
				var pv_local: Vector3 = inv * pv.global_transform.origin
				wheel_info += " %s pivot=%s phys=%s err=%.3f" % [slot_names[si], str(pv_local), str(pw_local), pv_local.distance_to(pw_local)]
			elif pw != null:
				wheel_info += " %s phys=%s NOPV" % [slot_names[si], str(inv * pw.global_transform.origin)]
			else:
				wheel_info += " %s MISSING" % slot_names[si]
		print("MEASURE idx=", idx, " id=", vid)
		print("  BODY size=", body_size, " min=", mn, " max=", mx)
		print("  ALL  size=", all_size, " min=", mn_all, " max=", mx_all, " tris=", tris)
		print("  HULL", hull_info)
		print("  WHEELS rig=", (vm != null and vm.get("wheels_in_visual_rig") if false else ""), wheel_info)
		car.queue_free()
		await process_frame
	print("MEASURE_DONE")
	quit(0)
