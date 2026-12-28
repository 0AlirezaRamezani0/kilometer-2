extends SceneTree

## Round-3 issue 2: how far is the game-built drivable ribbon from the road the
## player can SEE? Rays straight down onto the package's own `Track_Main` mesh,
## every 10 m of the loop, plus lateral rays to find the visible asphalt edge.

const GLB := "res://assets/race/rio_package/rio_track.glb"


func _initialize() -> void:
	call_deferred("_run")


func _cast(from: Vector3, to: Vector3, only: Node) -> Dictionary:
	var space := root.world_3d.direct_space_state if false else (root as Viewport).world_3d.direct_space_state
	var q := PhysicsRayQueryParameters3D.create(from, to)
	q.collide_with_bodies = false
	q.collide_with_areas = false
	var hit := space.intersect_ray(q)
	return hit


func _run() -> void:
	RioTrackData._ensure()
	# Build a collision-only copy of the visible road mesh so the raycast is
	# measured against the art, not against the race's own ribbon.
	var track := (load(GLB) as PackedScene).instantiate() as Node3D
	track.position = Vector3(0, RioTrackData.MAP_Y_OFFSET, 0)
	root.add_child(track)
	await process_frame
	var main := track.get_node_or_null("Rio_Track/Render/Track_Main") as MeshInstance3D
	if main == null:
		print("NO_TRACK_MAIN")
		quit(1)
		return
	var shape := ConcavePolygonShape3D.new()
	var faces := PackedVector3Array()
	for s in range(main.mesh.get_surface_count()):
		var arr := main.mesh.surface_get_arrays(s)
		var v: Variant = arr[Mesh.ARRAY_VERTEX]
		if not (v is PackedVector3Array):
			continue
		var verts := v as PackedVector3Array
		var idx: Variant = arr[Mesh.ARRAY_INDEX]
		var gt := main.global_transform
		if idx is PackedInt32Array and (idx as PackedInt32Array).size() > 0:
			var ii := idx as PackedInt32Array
			var t := 0
			while t + 2 < ii.size():
				faces.append(gt * verts[ii[t]])
				faces.append(gt * verts[ii[t + 1]])
				faces.append(gt * verts[ii[t + 2]])
				t += 3
		else:
			var t2 := 0
			while t2 + 2 < verts.size():
				faces.append(gt * verts[t2])
				faces.append(gt * verts[t2 + 1])
				faces.append(gt * verts[t2 + 2])
				t2 += 3
	shape.set_faces(faces)
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 1
	var cs := CollisionShape3D.new()
	cs.shape = shape
	body.add_child(cs)
	root.add_child(body)
	await process_frame
	await physics_frame
	print("SURFACE_PROBE faces=%d" % (faces.size() / 3))
	var space := (root as Viewport).world_3d.direct_space_state
	var tl := RioTrackData.track_length()
	var step := 10.0
	var s := 0.0
	var worst := 0.0
	var worst_s := 0.0
	var missing := 0
	print("s\tcentre_y\troad_y\tdelta\tleft_edge\tright_edge")
	while s < tl:
		var pose := RioTrackData.pose_at(s, 0.0)
		var origin := pose.origin + Vector3.UP * 6.0
		var q := PhysicsRayQueryParameters3D.create(origin, origin - Vector3.UP * 12.0)
		var hit := space.intersect_ray(q)
		if hit.is_empty():
			missing += 1
			print("%.1f\t%.3f\tNO_HIT" % [s, pose.origin.y])
			s += step
			continue
		var road_y: float = (hit["position"] as Vector3).y
		var delta: float = road_y - pose.origin.y
		if absf(delta) > absf(worst):
			worst = delta
			worst_s = s
		# lateral edges: walk outward until the ray no longer hits within 0.35 m
		var l_edge := 0.0
		var r_edge := 0.0
		for side in [1.0, -1.0]:
			var last := 0.0
			var lat := 0.0
			while lat < 14.0:
				var p := RioTrackData.pose_at(s, lat * side)
				var o := p.origin + Vector3.UP * 5.0
				var q2 := PhysicsRayQueryParameters3D.create(o, o - Vector3.UP * 9.0)
				var h2 := space.intersect_ray(q2)
				if h2.is_empty():
					break
				var yy: float = (h2["position"] as Vector3).y
				if absf(yy - road_y) > 0.35:
					break
				last = lat
				lat += 0.25
			if side > 0.0:
				r_edge = last
			else:
				l_edge = last
		print("%.1f\t%.3f\t%.3f\t%+.3f\t%.2f\t%.2f" % [s, pose.origin.y, road_y, delta, l_edge, r_edge])
		s += step
	print("WORST_DELTA=%.3f at s=%.1f MISSING=%d" % [worst, worst_s, missing])
	print("SURFACE_PROBE_DONE")
	quit(0)
