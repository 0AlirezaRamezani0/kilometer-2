extends SceneTree

## Measures visual AABB size of every catalog vehicle (owner report: race
## cars look several times too big on the Gauntlet track).

func _init() -> void:
	call_deferred("_run")


func _mesh_union(node: Node, acc: AABB, first: bool) -> AABB:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh != null:
			var local := mi.get_aabb()
			var xf := mi.global_transform
			var corners: Array[Vector3] = []
			for x in [local.position.x, local.position.x + local.size.x]:
				for y in [local.position.y, local.position.y + local.size.y]:
					for z in [local.position.z, local.position.z + local.size.z]:
						corners.append(xf * Vector3(x, y, z))
			var box := AABB(corners[0], Vector3.ZERO)
			for c in corners:
				box = box.expand(c)
			if first:
				acc = box
				first = false
			else:
				acc = acc.merge(box)
	for c in node.get_children():
		var r := _mesh_union(c, acc, first)
		acc = r
		first = false
	return acc


func _run() -> void:
	print("TRACK flat half-width applied in collision ribbon: +-4.5 m (9 m flat), shoulders to +-8 m, walls +-10.8 m")
	for i in range(VehicleCatalog.get_count()):
		var entry := VehicleCatalog.get_entry(i)
		var packed := load(str(entry["vehicle_scene"])) as PackedScene
		var car := packed.instantiate() as Node3D
		root.add_child(car)
		await process_frame
		await process_frame
		var box := _mesh_union(car, AABB(), true)
		print("SIZE idx=%d id=%s name=%s size=(%.2f x %.2f x %.2f) m  (x=width? z=length?)" % [i, str(entry["id"]), str(entry["name_fa"]), box.size.x, box.size.y, box.size.z])
		car.queue_free()
		await process_frame
	# Gauntlet GLB overall + track channel reference
	var glb := (load("res://assets/race/gauntlet.glb") as PackedScene).instantiate() as Node3D
	root.add_child(glb)
	await process_frame
	await process_frame
	var gbox := _mesh_union(glb, AABB(), true)
	print("GAUNTLET union size=(%.1f x %.1f x %.1f)" % [gbox.size.x, gbox.size.y, gbox.size.z])
	quit(0)
