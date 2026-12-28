extends SceneTree

## Per-node AABB breakdown for every vehicle scene: finds which mesh nodes
## dominate the 2.60 x 5.19 m visual union, and lists collision shapes.

func _init() -> void:
	call_deferred("_run")


func _global_aabb(mi: MeshInstance3D) -> AABB:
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


func _run() -> void:
	var ids: Array[String] = ["sport_pride", "veh_01_ikco_tara", "veh_02_megan", "veh_03_pride_132", "veh_04_quick", "veh_05_samand_ef7"]
	for vid in ids:
		var entry: Dictionary = VehicleCatalog.get_entry(VehicleCatalog.find_index_by_id(vid))
		var packed := load(str(entry["vehicle_scene"])) as PackedScene
		var car := packed.instantiate() as Node3D
		car.position = Vector3.ZERO
		root.add_child(car)
		await process_frame
		await process_frame
		await process_frame
		print("=== CAR ", vid, " ===")
		var body := car as CollisionObject3D
		print(" body layer=", body.collision_layer, " mask=", body.collision_mask, " mass=", (car as VehicleBody3D).mass)
		var entries: Array[Dictionary] = []
		var union_all := AABB()
		var union_vis := AABB()
		var has_all := false
		var has_vis := false
		var stack: Array[Node] = [car]
		while not stack.is_empty():
			var node: Node = stack.pop_back()
			if node is MeshInstance3D:
				var mi := node as MeshInstance3D
				if mi.mesh != null:
					var ga := _global_aabb(mi)
					var vis: bool = mi.is_visible_in_tree()
					var rel_path := str(car.get_path_to(mi))
					entries.append({"path": rel_path, "size": ga.size, "centre": ga.get_center(), "vis": vis, "area": ga.size.x * ga.size.z})
					if not has_all:
						union_all = ga
						has_all = true
					else:
						union_all = union_all.merge(ga)
					if vis:
						if not has_vis:
							union_vis = ga
							has_vis = true
						else:
							union_vis = union_vis.merge(ga)
			elif node is CollisionShape3D:
				var cs := node as CollisionShape3D
				var shape := cs.shape
				var desc := "null"
				if shape is BoxShape3D:
					var b := shape as BoxShape3D
					desc = "Box " + str(b.size)
				elif shape != null:
					desc = shape.get_class()
				print(" COLLIDE ", car.get_path_to(cs), " pos=", cs.global_position, " shape=", desc, " disabled=", cs.disabled)
			for c in node.get_children():
				stack.append(c)
		print(" union_all size=", union_all.size, " centre=", union_all.get_center())
		print(" union_vis size=", union_vis.size, " centre=", union_vis.get_center())
		entries.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["area"]) > float(b["area"]))
		var shown := 0
		for e in entries:
			if shown >= 7:
				break
			var sz: Vector3 = e["size"]
			var ct: Vector3 = e["centre"]
			print("  TOP path=", e["path"], " vis=", e["vis"], " size=(", sz.x, ",", sz.y, ",", sz.z, ") centre=(", ct.x, ",", ct.y, ",", ct.z, ")")
			shown += 1
		car.queue_free()
		await process_frame
	quit(0)
