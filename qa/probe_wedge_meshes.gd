extends SceneTree

## Identifies GLB mesh instances sitting on/near the racing line at the
## anomalous audit stations (samples 21/28/31) — the white wedge the owner
## circled in the race screenshot.

func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var packed := load("res://assets/race/gauntlet.glb") as PackedScene
	var glb := packed.instantiate() as Node3D
	root.add_child(glb)
	await process_frame
	await process_frame
	await process_frame
	var samples: PackedVector3Array = GauntletTrackData.centreline_points()
	var targets := [21, 28, 31]
	var stack: Array[Node] = [glb]
	var found := 0
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		if node is MeshInstance3D:
			var mi := node as MeshInstance3D
			if mi.mesh == null:
				continue
			var local: AABB = mi.mesh.get_aabb()
			var xf: Transform3D = mi.global_transform
			var aabb := AABB(xf * local.position, Vector3.ZERO)
			for cx in [local.position.x, local.position.x + local.size.x]:
				for cy in [local.position.y, local.position.y + local.size.y]:
					for cz in [local.position.z, local.position.z + local.size.z]:
						aabb = aabb.expand(xf * Vector3(cx, cy, cz))
			var centre: Vector3 = aabb.get_center()
			var best := 1e9
			var best_i := -1
			for i in range(samples.size()):
				var d := Vector2(centre.x - samples[i].x, centre.z - samples[i].z).length()
				if d < best:
					best = d
					best_i = i
			if best < 9.0:
				var mat_desc := "none"
				var mesh := mi.mesh
				if mesh != null and mesh.get_surface_count() > 0:
					var m := mesh.surface_get_material(0)
					if m is StandardMaterial3D:
						var sm := m as StandardMaterial3D
						mat_desc = "albedo=%s tex=%s" % [str(sm.albedo_color), str(sm.albedo_texture != null)]
					elif m != null:
						mat_desc = m.get_class()
				var tag := "TARGET" if targets.has(best_i) else ""
				print("NEARLINE ", mi.name, " ", tag, " centre=(", centre.x, ",", centre.y, ",", centre.z,
					") size=(", aabb.size.x, ",", aabb.size.y, ",", aabb.size.z,
					") nearest_sample=", best_i, " dist=", best, " mat=", mat_desc)
				found += 1
		for c in node.get_children():
			stack.append(c)
	print("WEDGE PROBE total candidates:", found)
	quit(0)
