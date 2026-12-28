extends SceneTree

## Round-3 audit (owner report): per-car VISUAL shell vs COLLISION hull vs
## physics wheels, measured in the car's own local space so the numbers can be
## written straight back into the .tscn files.
##
##   --headless --path . --script res://qa/k2g_car_bounds.gd
##
## Prints, for every catalog car:
##   * body mesh count + union box (min/max in local space)
##   * every wheel pivot and the union of the meshes under it
##   * every VehicleWheel3D (position, radius, rest length, contact Y)
##   * every CollisionShape3D (box size + centre)
##   * the deltas between the three: does the hull cover the shell, do the
##     physics tyres sit where the visible tyres are?

const MESH_SKIP := ["AiVariantBody", "AiVariantWheel"]


func _initialize() -> void:
	call_deferred("_run")


func _local_aabb(mi: MeshInstance3D, base: Transform3D) -> AABB:
	var l: AABB = mi.get_aabb()
	var xf: Transform3D = base.affine_inverse() * mi.global_transform
	var box := AABB()
	var first := true
	for ix in range(2):
		for iy in range(2):
			for iz in range(2):
				var c: Vector3 = xf * Vector3(
					l.position.x + l.size.x * float(ix),
					l.position.y + l.size.y * float(iy),
					l.position.z + l.size.z * float(iz))
				if first:
					box = AABB(c, Vector3.ZERO)
					first = false
				else:
					box = box.expand(c)
	return box


func _collect_meshes(node: Node, out: Array) -> void:
	if node is MeshInstance3D and node.mesh != null:
		out.append(node)
	for c in node.get_children():
		_collect_meshes(c, out)


func _is_wheel_mesh(node: Node, stop: Node) -> bool:
	var n := node
	while n != null and n != stop:
		var nm := str(n.name)
		var low := nm.to_lower()
		var looks_wheel := low.begins_with("wheel_") or low.begins_with("viswheel") or low.begins_with("wheelmesh") or low.contains("_pivot") or low.begins_with("tire") or low.begins_with("tyre")
		var is_body_part := low.contains("arch") or low.contains("well") or low.contains("liner") or low.contains("hint")
		if looks_wheel and not is_body_part:
			return true
		if nm == "VisualWheels" or nm == "Wheels":
			return true
		n = n.get_parent()
	return false


func _fmt_box(b: AABB) -> String:
	return "size=(%.3f, %.3f, %.3f) min=(%.3f, %.3f, %.3f) max=(%.3f, %.3f, %.3f)" % [
		b.size.x, b.size.y, b.size.z,
		b.position.x, b.position.y, b.position.z,
		b.position.x + b.size.x, b.position.y + b.size.y, b.position.z + b.size.z]


func _run() -> void:
	# A dummy ground plane so the suspension has something to rest on when the
	# cars settle; the audit only reads transforms, but settling avoids the
	# "car hovering mid-air" spawn pose confusing the contact numbers.
	var ground := StaticBody3D.new()
	var gcs := CollisionShape3D.new()
	var gbox := BoxShape3D.new()
	gbox.size = Vector3(400, 1, 400)
	gcs.shape = gbox
	gcs.position = Vector3(0, -0.5, 0)
	ground.add_child(gcs)
	root.add_child(ground)

	for idx in range(VehicleCatalog.get_count()):
		var entry: Dictionary = VehicleCatalog.get_entry(idx)
		var packed := load(str(entry["vehicle_scene"])) as PackedScene
		if packed == null:
			print("CAR idx=", idx, " LOAD_FAILED ", str(entry["vehicle_scene"]))
			continue
		var car := packed.instantiate() as SaipaVehicleController
		root.add_child(car)
		car.global_position = Vector3(idx * 40.0, 1.2, 0)
		for i in range(6):
			await physics_frame
		var base: Transform3D = car.global_transform
		print("")
		print("CAR idx=%d id=%s name=%s" % [idx, str(entry["id"]), str(entry["name_fa"])])
		var meshes: Array = []
		_collect_meshes(car, meshes)
		var body_box := AABB()
		var body_first := true
		var body_n := 0
		var wheel_groups := {}
		for m in meshes:
			var mi := m as MeshInstance3D
			var pb := _local_aabb(mi, base)
			if _is_wheel_mesh(mi, car):
				var pivot := mi.get_parent()
				var key := str(pivot.name)
				if wheel_groups.has(key):
					wheel_groups[key] = (wheel_groups[key] as AABB).merge(pb)
				else:
					wheel_groups[key] = pb
				continue
			body_n += 1
			if body_first:
				body_box = pb
				body_first = false
			else:
				body_box = body_box.merge(pb)
		print("  SHELL meshes=%d %s" % [body_n, _fmt_box(body_box)])
		for k in wheel_groups.keys():
			print("  WHEELMESH pivot=%s %s" % [str(k), _fmt_box(wheel_groups[k])])
		# physics wheels
		var wheels: Array = []
		for c in car.get_children():
			if c is VehicleWheel3D:
				wheels.append(c)
		for w in wheels:
			var vw := w as VehicleWheel3D
			var p: Vector3 = base.affine_inverse() * vw.global_position
			print("  PHYSWHEEL %s pos=(%.3f, %.3f, %.3f) radius=%.3f rest=%.3f travel=%.3f contact_low=%.3f" % [
				str(vw.name), p.x, p.y, p.z, vw.wheel_radius, vw.wheel_rest_length, vw.suspension_travel,
				p.y - vw.wheel_radius])
		# collision shapes
		var shapes := 0
		for c in car.get_children():
			if c is CollisionShape3D:
				shapes += 1
				var cs := c as CollisionShape3D
				var cp: Vector3 = cs.transform.origin
				if cs.shape is BoxShape3D:
					var bs := cs.shape as BoxShape3D
					print("  HULL %s size=(%.3f, %.3f, %.3f) centre=(%.3f, %.3f, %.3f) y_range=[%.3f, %.3f] x_range=[%.3f, %.3f] z_range=[%.3f, %.3f]" % [
						str(cs.name), bs.size.x, bs.size.y, bs.size.z, cp.x, cp.y, cp.z,
						cp.y - bs.size.y * 0.5, cp.y + bs.size.y * 0.5,
						cp.x - bs.size.x * 0.5, cp.x + bs.size.x * 0.5,
						cp.z - bs.size.z * 0.5, cp.z + bs.size.z * 0.5])
				else:
					print("  HULL %s shape=%s centre=(%.3f, %.3f, %.3f)" % [str(cs.name), cs.shape.get_class() if cs.shape != null else "null", cp.x, cp.y, cp.z])
		if shapes == 0:
			print("  HULL none")
		car.queue_free()
		await process_frame
	print("")
	print("BOUNDS_DONE")
	quit(0)
