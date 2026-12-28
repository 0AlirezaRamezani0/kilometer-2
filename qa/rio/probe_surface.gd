extends SceneTree

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	var track := (load("res://assets/race/rio_package/rio_track.glb") as PackedScene).instantiate()
	root.add_child(track)
	await process_frame
	await process_frame
	RioTrackData._ensure()
	var space := root.world_3d.direct_space_state
	for prog in [1000.0, 1017.0, 1028.0, 1093.0, 1200.0, 1300.0, 100.0, 500.0]:
		var d := RioTrackData.point_at(prog)
		var c: Vector3 = d["point"]
		print("== progress %.0f centre=(%.2f, %.2f, %.2f)" % [prog, c.x, c.y, c.z])
		for lat in [0.0, -1.8, 1.8, -3.5, 3.5]:
			var right: Vector3 = d["right"]
			var p: Vector3 = c + right * lat
			var q := PhysicsRayQueryParameters3D.create(Vector3(p.x, c.y + 50.0, p.z), Vector3(p.x, c.y - 50.0, p.z))
			var hit := space.intersect_ray(q)
			if hit.is_empty():
				print("   lat %+.1f : no hit" % lat)
			else:
				var n: Vector3 = hit["normal"]
				print("   lat %+.1f : hit y=%.2f (dy=%.2f) node=%s normal=(%.2f,%.2f,%.2f)" % [lat, (hit["position"] as Vector3).y, (hit["position"] as Vector3).y - c.y, str(hit["collider"].name), n.x, n.y, n.z])
	quit(0)
