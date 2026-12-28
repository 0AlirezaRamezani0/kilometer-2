extends SceneTree

## Round-3 issue 2: derive collision hulls from the VISIBLE shell instead of
## hand-typed numbers. Vertices are read in the car's own space, so the numbers
## printed here are exactly what belongs in the vehicle .tscn.
##
## Width is measured in a body band (below the mirrors, above the sills) so
## door mirrors never inflate the hull; length is measured over the whole shell
## so bumpers ARE covered.
##
##   --headless --path . --script res://qa/k2g_hull_plan.gd


func _initialize() -> void:
	call_deferred("_run")


func _is_wheel(node: Node, stop: Node) -> bool:
	var n := node
	while n != null and n != stop:
		var low := str(n.name).to_lower()
		var wheel := low.begins_with("wheel_") or low.begins_with("viswheel") or low.begins_with("wheelmesh") or low.contains("_pivot") or low.begins_with("tire") or low.begins_with("tyre")
		var body_part := low.contains("arch") or low.contains("well") or low.contains("liner")
		if wheel and not body_part:
			return true
		if str(n.name) == "VisualWheels" or str(n.name) == "Wheels":
			return true
		n = n.get_parent()
	return false


func _verts_of(node: Node, out: PackedVector3Array, base: Transform3D, car: Node) -> void:
	if node is MeshInstance3D and node.mesh != null and not _is_wheel(node, car):
		var mi := node as MeshInstance3D
		var xf: Transform3D = base.affine_inverse() * mi.global_transform
		for s in range(mi.mesh.get_surface_count()):
			var arr := mi.mesh.surface_get_arrays(s)
			var v: Variant = arr[Mesh.ARRAY_VERTEX]
			if not (v is PackedVector3Array):
				continue
			for p in (v as PackedVector3Array):
				out.append(xf * p)
	for c in node.get_children():
		_verts_of(c, out, base, car)


func _run() -> void:
	for idx in range(VehicleCatalog.get_count()):
		var entry: Dictionary = VehicleCatalog.get_entry(idx)
		var car := (load(str(entry["vehicle_scene"])) as PackedScene).instantiate() as SaipaVehicleController
		root.add_child(car)
		car.global_position = Vector3(0, 0.5, 0)
		for i in range(4):
			await physics_frame
		var base: Transform3D = car.global_transform
		var verts := PackedVector3Array()
		_verts_of(car, verts, base, car)
		if verts.is_empty():
			print("CAR idx=%d id=%s NO_VERTS" % [idx, str(entry["id"])])
			car.queue_free()
			await process_frame
			continue
		var ymin := 1e9
		var ymax := -1e9
		var zmin := 1e9
		var zmax := -1e9
		for p in verts:
			ymin = minf(ymin, p.y)
			ymax = maxf(ymax, p.y)
			zmin = minf(zmin, p.z)
			zmax = maxf(zmax, p.z)
		# body band width: below the mirrors, above the sills
		var band_lo := ymin + 0.42
		var band_hi := ymin + 0.85
		var bw := 0.0
		for p in verts:
			if p.y > band_lo and p.y < band_hi:
				bw = maxf(bw, absf(p.x))
		# cabin band: the greenhouse, between the beltline and just under the roof
		var cab_lo := ymin + 0.76
		var cab_hi := ymin + 1.34
		var cw := 0.0
		var czmin := 1e9
		var czmax := -1e9
		var cab_n := 0
		for p in verts:
			if p.y > cab_lo and p.y < cab_hi:
				cw = maxf(cw, absf(p.x))
				czmin = minf(czmin, p.z)
				czmax = maxf(czmax, p.z)
				cab_n += 1
		print("CAR idx=%d id=%s verts=%d shell_y=[%.3f, %.3f] shell_z=[%.3f, %.3f]" % [
			idx, str(entry["id"]), verts.size(), ymin, ymax, zmin, zmax])
		print("  BODY_BAND width=%.3f (band %.2f..%.2f)  CABIN width=%.3f z=[%.3f, %.3f] n=%d" % [
			bw * 2.0, band_lo, band_hi, cw * 2.0, czmin, czmax, cab_n])
		# propose two boxes
		var len_total: float = zmax - zmin
		var hull_len: float = len_total - 0.10
		var hull_w: float = bw * 2.0 + 0.06
		var hull_h := 0.60
		var hull_y0 := ymin + 0.16
		var hull_cy: float = hull_y0 + hull_h * 0.5
		var hull_cz: float = (zmin + zmax) * 0.5
		var cab_h: float = maxf(ymax - (hull_y0 + hull_h) + 0.02, 0.30)
		var cab_w: float = cw * 2.0 + 0.10
		var cab_len: float = (czmax - czmin) + 0.10
		var cab_cy: float = hull_y0 + hull_h + cab_h * 0.5 - 0.02
		var cab_cz: float = (czmin + czmax) * 0.5
		print("  PLAN_LOWER size=(%.3f, %.3f, %.3f) centre=(0.000, %.3f, %.3f)" % [hull_w, hull_h, hull_len, hull_cy, hull_cz])
		print("  PLAN_CABIN size=(%.3f, %.3f, %.3f) centre=(0.000, %.3f, %.3f)" % [cab_w, cab_h, cab_len, cab_cy, cab_cz])
		car.queue_free()
		await process_frame
	print("HULL_PLAN_DONE")
	quit(0)
