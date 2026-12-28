extends SceneTree

## Wheel visual AABBs vs physics radius, headlight positions, BodyRig scale.

func _init() -> void:
	call_deferred("_run")


func _ga(mi: MeshInstance3D) -> AABB:
	var local: AABB = mi.mesh.get_aabb()
	var xf: Transform3D = mi.global_transform
	var out := AABB()
	var first := true
	for ix in [0.0, 1.0]:
		for iy in [0.0, 1.0]:
			for iz in [0.0, 1.0]:
				var c: Vector3 = xf * Vector3(lerpf(local.position.x, local.end.x, ix), lerpf(local.position.y, local.end.y, iy), lerpf(local.position.z, local.end.z, iz))
				if first:
					out = AABB(c, Vector3.ZERO)
					first = false
				else:
					out = out.expand(c)
	return out


func _subtree_union(root_node: Node) -> AABB:
	var out := AABB()
	var first := true
	var stack: Array[Node] = [root_node]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is MeshInstance3D:
			var mi := n as MeshInstance3D
			if mi.mesh != null:
				var ga := _ga(mi)
				if first:
					out = ga
					first = false
				else:
					out = out.merge(ga)
		for c in n.get_children():
			stack.append(c)
	return out


func _run() -> void:
	var ids: Array[String] = ["sport_pride", "veh_01_ikco_tara", "veh_02_megan", "veh_03_pride_132", "veh_04_quick", "veh_05_samand_ef7"]
	for vid in ids:
		var entry: Dictionary = VehicleCatalog.get_entry(VehicleCatalog.find_index_by_id(vid))
		var packed := load(str(entry["vehicle_scene"])) as PackedScene
		var car := packed.instantiate() as Node3D
		root.add_child(car)
		await process_frame
		await process_frame
		await process_frame
		var wr: float = float(entry["wheel_radius_m"])
		print("=== ", vid, " physics wheel r=", wr, " diameter=", wr * 2.0)
		for slot in ["FL", "FR", "RL", "RR"]:
			var piv := car.get_node_or_null("VisualWheels/VisWheel" + slot) as Node3D
			if piv == null:
				print(" wheel ", slot, " NO PIVOT (in-visual-rig?)")
				continue
			var u := _subtree_union(piv)
			print(" wheel ", slot, " vis size=(", u.size.x, ",", u.size.y, ",", u.size.z, ") centre_y=", u.get_center().y)
		var vis_root := car.get_node_or_null("SaipaPrideVisual") as Node
		if vis_root == null:
			for ch in car.get_children():
				if ch.has_method("wheel_mirror_left"):
					vis_root = ch
		if vis_root != null:
			var hp: Variant = vis_root.get("headlight_pos_fl")
			print(" headlight_pos_fl=", hp)
			var rig := vis_root.get_node_or_null("BodyRig") as Node3D
			if rig != null:
				print(" BodyRig scale=", rig.scale, " pos=", rig.position)
		car.queue_free()
		await process_frame
	quit(0)
