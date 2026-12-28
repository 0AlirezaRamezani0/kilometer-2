extends SceneTree

## Identify what down-rays actually hit inside the chevron bands: print hit
## height + collider object for a lateral sweep at several s values.

var _space: PhysicsDirectSpaceState3D

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	var packed := load("res://assets/race/gauntlet.glb") as PackedScene
	var track := packed.instantiate() as Node3D
	track.scale = Vector3.ONE * GauntletTrackData.TRACK_SCALE
	root.add_child(track)
	await process_frame
	await process_frame
	var stack: Array = [track]
	while not stack.is_empty():
		var nd: Node = stack.pop_back()
		if nd is MeshInstance3D:
			var mi := nd as MeshInstance3D
			if mi.mesh != null and mi.mesh.get_surface_count() > 0:
				mi.create_trimesh_collision()
		for c in nd.get_children():
			stack.append(c)
	for _i in range(6):
		await physics_frame
	_space = root.world_3d.direct_space_state
	for s in [165.0, 450.0, 720.0, 50.0]:
		var fr: Dictionary = GauntletTrackData.point_at(s)
		var p: Vector3 = fr["point"]
		var right: Vector3 = fr["right"]
		print("SWEEP s=", s, " centre=", p)
		for lat_i in range(-28, 29):
			var lat: float = float(lat_i) * 0.25
			var o: Vector3 = p + right * lat + Vector3(0.0, 6.0, 0.0)
			var q := PhysicsRayQueryParameters3D.create(o, o - Vector3(0.0, 12.0, 0.0))
			q.collide_with_bodies = true
			q.collide_with_areas = false
			var hit: Dictionary = _space.intersect_ray(q)
			if hit.is_empty():
				print("  lat=", snappedf(lat, 0.01), " MISS")
				continue
			var col: Object = hit["collider"]
			var path := "?"
			if col is Node:
				path = str((col as Node).get_parent().name) + "/" + (col as Node).name
			print("  lat=", snappedf(lat, 0.01), " y=", snappedf((hit["position"] as Vector3).y, 0.01), " hit=", path)
	print("SWEEP_DONE")
	quit(0)
