extends SceneTree

## Probe the ACTIVE package map: node types, collision bodies, and a
## centreline ground-vs-collision comparison.

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	var packed := load("res://assets/race/rio_package/rio_track.glb") as PackedScene
	if packed == null:
		print("PROBE FAIL: cannot load glb"); quit(2); return
	var track := packed.instantiate()
	root.add_child(track)
	await process_frame
	await process_frame
	print("PROBE root=", track.name, " type=", track.get_class())
	var bodies := 0
	var meshes := 0
	var stack: Array = [track]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		for c in n.get_children():
			stack.append(c)
		if n is StaticBody3D:
			bodies += 1
			var shapes := ""
			for c2 in n.get_children():
				if c2 is CollisionShape3D and (c2 as CollisionShape3D).shape != null:
					shapes += (c2 as CollisionShape3D).shape.get_class() + ","
			print("  BODY ", n.get_path(), " shapes=", shapes)
		elif n is MeshInstance3D:
			meshes += 1
	print("PROBE static_bodies=", bodies, " meshes=", meshes)
	RioTrackData._ensure()
	var space := root.world_3d.direct_space_state
	var bad := 0
	var worst := 0.0
	for i in range(0, 478, 20):
		var d := RioTrackData.point_at(float(i) / 478.0 * RioTrackData.track_length())
		var p: Vector3 = d["point"]
		var from := p + Vector3.UP * 40.0
		var q := PhysicsRayQueryParameters3D.create(from, p - Vector3.UP * 40.0)
		var hit := space.intersect_ray(q)
		if hit.is_empty():
			bad += 1
			print("  MISS at i=", i, " p=", p)
			continue
		var hit_y: float = (hit["position"] as Vector3).y
		var diff := hit_y - p.y
		worst = maxf(worst, absf(diff))
		if absf(diff) > 0.6:
			print("  OFFSET i=", i, " centre_y=%.2f hit_y=%.2f diff=%.2f" % [p.y, hit_y, diff])
	print("PROBE raycast_samples=24 misses=", bad, " worst_offset=%.3f" % worst)
	# spawn pose check
	var pose := RioTrackData.pose_at(1017.0, -1.8)
	print("PROBE pose(1017,-1.8) origin=", pose.origin)
	quit(0)
