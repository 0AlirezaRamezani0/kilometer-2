extends SceneTree

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	var track := (load("res://assets/race/rio_package/rio_track.glb") as PackedScene).instantiate()
	track.position = Vector3(0, RioTrackData.MAP_Y_OFFSET, 0)
	root.add_child(track)
	await process_frame
	await process_frame
	var space := root.world_3d.direct_space_state
	for prog in [1045.0, 107.0, 1093.0, 500.0]:
		print("== progress %.0f" % prog)
		var d := RioTrackData.point_at(prog)
		var c: Vector3 = d["point"]
		var fwd: Vector3 = d["tangent"]
		var right: Vector3 = d["right"]
		for lat in [-2.0, 0.0, 2.0]:
			for h in [0.4, 0.9, 1.4]:
				var from: Vector3 = c + right * lat + Vector3.UP * h
				var q := PhysicsRayQueryParameters3D.create(from, from + fwd * 25.0)
				var hit := space.intersect_ray(q)
				if not hit.is_empty():
					var dist: float = (from - (hit["position"] as Vector3)).length()
					print("   lat %+.1f h %.1f : FORWARD hit %s at %.2f m" % [lat, h, str(hit["collider"].name), dist])
		# across
		var from2: Vector3 = c + Vector3.UP * 0.6
		for dir in [1.0, -1.0]:
			var q2 := PhysicsRayQueryParameters3D.create(from2, from2 + right * 12.0 * dir)
			var h2 := space.intersect_ray(q2)
			if h2.is_empty():
				print("   across %+.0f : clear" % dir)
			else:
				print("   across %+.0f : %s at %.2f m" % [dir, str(h2["collider"].name), (from2 - (h2["position"] as Vector3)).length()])
	quit(0)
