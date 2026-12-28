extends SceneTree

## Hitbox audit (owner report round 2): per-car visual shell (body meshes,
## wheels) vs collision hulls; plus on-track prop inventory vs AI obstacles.

func _init() -> void:
	call_deferred("_run")

func _xform_aabb(mi: MeshInstance3D) -> AABB:
	var local: AABB = mi.get_aabb()
	var xf: Transform3D = mi.global_transform
	var box := AABB(Vector3.ZERO, Vector3.ZERO)
	var first := true
	for ix in range(2):
		for iy in range(2):
			for iz in range(2):
				var c: Vector3 = xf * Vector3(
					local.position.x + local.size.x * float(ix),
					local.position.y + local.size.y * float(iy),
					local.position.z + local.size.z * float(iz))
				if first:
					box = AABB(c, Vector3.ZERO)
					first = false
				else:
					box = box.expand(c)
	return box

func _collect(node: Node, out: Array) -> void:
	if node is MeshInstance3D:
		out.append(node as MeshInstance3D)
	for c in node.get_children():
		_collect(c, out)

func _union(boxes: Array) -> AABB:
	var acc := AABB()
	var first := true
	for b in boxes:
		var bb: AABB = b
		if first:
			acc = bb
			first = false
		else:
			acc = acc.merge(bb)
	return acc

func _run() -> void:
	for idx in range(VehicleCatalog.get_count()):
		var entry: Dictionary = VehicleCatalog.get_entry(idx)
		var packed := load(str(entry["vehicle_scene"])) as PackedScene
		var car := packed.instantiate() as Node3D
		root.add_child(car)
		await process_frame
		await process_frame
		print("CAR idx=", idx, " id=", str(entry["id"]))
		for hn in ["CollisionLowerHull", "CollisionUpperCabin"]:
			var sh := car.find_child(hn, true, false) as CollisionShape3D
			if sh != null and sh.shape is BoxShape3D:
				var bs: BoxShape3D = sh.shape as BoxShape3D
				var spos: Vector3 = sh.global_position
				print("  HULL ", hn, " size=(%.3f x %.3f x %.3f) centre=(%.3f, %.3f, %.3f)" % [
					bs.size.x, bs.size.y, bs.size.z, spos.x, spos.y, spos.z])
		var body_root := car.find_child("BodyRig", true, false)
		var body_meshes: Array = []
		if body_root != null:
			_collect(body_root, body_meshes)
		var body_boxes: Array = []
		var rows: Array = []
		for m in body_meshes:
			var mi := m as MeshInstance3D
			if mi.mesh == null:
				continue
			var b: AABB = _xform_aabb(mi)
			body_boxes.append(b)
			rows.append("%s c=(%.2f,%.2f,%.2f) s=(%.2f,%.2f,%.2f)" % [mi.name, b.get_center().x, b.get_center().y, b.get_center().z, b.size.x, b.size.y, b.size.z])
		var bu: AABB = _union(body_boxes)
		print("  BODY union size=(%.3f x %.3f x %.3f) x_range=[%.3f, %.3f] z_range=[%.3f, %.3f]" % [
			bu.size.x, bu.size.y, bu.size.z, bu.position.x, bu.position.x + bu.size.x,
			bu.position.z, bu.position.z + bu.size.z])
		var wheel_root := car.find_child("VisualWheels", true, false)
		var wheel_meshes: Array = []
		if wheel_root != null:
			_collect(wheel_root, wheel_meshes)
		var wheel_boxes: Array = []
		for m in wheel_meshes:
			var mi2 := m as MeshInstance3D
			if mi2.mesh == null:
				continue
			var wb: AABB = _xform_aabb(mi2)
			wheel_boxes.append(wb)
			print("  WHEELMESH ", mi2.name, " parent=", mi2.get_parent().name, " c=(%.2f,%.2f,%.2f) s=(%.2f,%.2f,%.2f)" % [
				wb.get_center().x, wb.get_center().y, wb.get_center().z, wb.size.x, wb.size.y, wb.size.z])
		var wu: AABB = _union(wheel_boxes)
		print("  WHEELS union size=(%.3f x %.3f x %.3f) x_range=[%.3f, %.3f]" % [
			wu.size.x, wu.size.y, wu.size.z, wu.position.x, wu.position.x + wu.size.x])
		# extreme-x body meshes (mirror candidates)
		for r in rows:
			print("  BODYMESH ", r)
		car.queue_free()
		await process_frame
	# ---------------- props on track ----------------
	print("PROPS_BEGIN")
	var gpacked := load("res://assets/race/gauntlet.glb") as PackedScene
	var track := gpacked.instantiate() as Node3D
	track.scale = Vector3.ONE * GauntletTrackData.TRACK_SCALE
	root.add_child(track)
	await process_frame
	await process_frame
	await process_frame
	var samples: Array = GauntletTrackData.centreline_points()
	var smeshes: Array = []
	_collect(track, smeshes)
	var tlen: float = GauntletTrackData.track_length()
	for m in smeshes:
		var mi3 := m as MeshInstance3D
		if mi3.mesh == null:
			continue
		var b2: AABB = _xform_aabb(mi3)
		if b2.size.x > 12.0 or b2.size.z > 12.0:
			continue
		var c2: Vector3 = b2.get_center()
		var best_i := -1
		var best_d := 1e18
		for i in range(samples.size()):
			var sp: Vector3 = samples[i]
			var dd: float = (sp - c2).length_squared()
			if dd < best_d:
				best_d = dd
				best_i = i
		if best_i < 0:
			continue
		var centre: Vector3 = samples[best_i]
		var ahead: Vector3 = samples[(best_i + 1) % samples.size()]
		var behind: Vector3 = samples[(best_i + samples.size() - 1) % samples.size()]
		var tan: Vector3 = ahead - behind
		tan.y = 0.0
		tan = tan.normalized()
		var right: Vector3 = tan.cross(Vector3.UP).normalized()
		var lat: float = (c2 - centre).dot(right)
		if absf(lat) < 6.5 and c2.y < GauntletTrackData.FLAT_Y + 3.0 and b2.position.y < GauntletTrackData.FLAT_Y + 2.5:
			print("PROP name=%s s_proxy=%.1f lat=%.2f c=(%.2f,%.2f,%.2f) s=(%.2f,%.2f,%.2f) topY=%.2f" % [
				mi3.name, float(best_i) / float(samples.size()) * tlen, lat,
				c2.x, c2.y, c2.z, b2.size.x, b2.size.y, b2.size.z,
				b2.position.y + b2.size.y])
	print("PROPS_END")
	quit(0)
