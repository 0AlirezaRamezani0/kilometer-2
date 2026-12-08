extends SceneTree

## Dev/QA tool: dumps every mesh surface of the replacement cars in the rear
## (and front) zones of the visual rig, with material name, albedo and the
## surface's local AABB — the ground truth for precise brake-lens targeting.
## Run: godot --headless --path . --script res://tools/inspect_tail_lights.gd

func _initialize() -> void:
	SettingsManager.load_settings()
	for vid in ["veh_03_ikco_dena_plus", "veh_04_ikco_peugeot_pars_tu5", "veh_05_peugeot_206_sd"]:
		var idx := VehicleCatalog.find_index_by_id(vid)
		var showcase := (load(VehicleCatalog.get_entry(idx)["showcase_scene"]) as PackedScene).instantiate()
		root.add_child(showcase)
		for _f in range(4):
			await process_frame
		var vm := showcase.find_child("*Visual*", true, false) as Node3D
		print("=== %s ===" % vid)
		var stack: Array[Node] = [vm]
		var inv := vm.global_transform.affine_inverse()
		while not stack.is_empty():
			var n: Node = stack.pop_back()
			for ch in n.get_children():
				stack.append(ch)
			if not (n is MeshInstance3D):
				continue
			var mi := n as MeshInstance3D
			if mi.mesh == null:
				continue
			for i in range(mi.mesh.get_surface_count()):
				var mat := mi.get_active_material(i) as StandardMaterial3D
				if mat == null:
					continue
				var arrays := mi.mesh.surface_get_arrays(i)
				if arrays.is_empty() or arrays[Mesh.ARRAY_VERTEX].is_empty():
					continue
				var lo := Vector3(1e9, 1e9, 1e9)
				var hi := Vector3(-1e9, -1e9, -1e9)
				var xf := inv * mi.global_transform
				for v in arrays[Mesh.ARRAY_VERTEX]:
					var w := xf * (v as Vector3)
					lo = Vector3(minf(lo.x, w.x), minf(lo.y, w.y), minf(lo.z, w.z))
					hi = Vector3(maxf(hi.x, w.x), maxf(hi.y, w.y), maxf(hi.z, w.z))
				var cz := (lo.z + hi.z) * 0.5
				var zone := "REAR" if cz < -0.35 else ("FRONT" if cz > 0.35 else "MID")
				var a := mat.albedo_color
				var has_tex := mat.albedo_texture != null
				print("  [%s] %-38s mat=%-28s alb=(%.2f,%.2f,%.2f,%2.f)%s emis=%s z=[%.2f,%.2f] y=[%.2f,%.2f] x=[%.2f,%.2f]" % [
					zone, mi.name, mat.resource_name, a.r, a.g, a.b, a.a * 100.0,
					" tex" if has_tex else "", mat.emission_enabled, lo.z, hi.z, lo.y, hi.y, lo.x, hi.x])
		showcase.queue_free()
		await process_frame
	quit(0)
