extends SceneTree

## Top-down direction proof + under-bridge1 blocker identification.
## Camera up vector = +s tangent, so image-up is +s: chevron apexes point
## in the art's intended travel direction relative to +s.

var _out := ""

func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.substr(6)
	if _out.is_empty():
		push_error("Pass -- --out=/abs/dir")
		quit(2)
		return
	DirAccess.make_dir_recursive_absolute(_out)
	call_deferred("_run")

func _shot(cam: Camera3D, file_name: String) -> void:
	cam.current = true
	for k in range(6):
		await process_frame
	var img := root.get_texture().get_image()
	var path := _out.path_join(file_name + ".png")
	print("SHOT ", path, " err=", img.save_png(path))

func _topdown(cam: Camera3D, s: float, lat: float, h: float) -> void:
	var c: Vector3 = GauntletTrackData.pose_at(s, lat).origin
	var tan_v: Vector3 = GauntletTrackData.point_at(s)["tangent"]
	cam.global_position = c + Vector3.UP * h
	cam.look_at(c, tan_v)

func _run() -> void:
	var packed := load("res://scenes/race/gauntlet_race.tscn") as PackedScene
	var race := packed.instantiate() as GauntletRace
	race.test_mode = true
	root.add_child(race)
	var waited := 0
	while not race.built and waited < 2400:
		await process_frame
		waited += 1
	await process_frame
	await process_frame

	# --- blocker dump: mesh instances overlapping bridge1 window ---
	var c_lo: Vector3 = GauntletTrackData.pose_at(160.0, -12.0).origin + Vector3(0, -4, 0)
	var c_hi: Vector3 = GauntletTrackData.pose_at(235.0, 12.0).origin + Vector3(0, 12, 0)
	var box := AABB(c_lo, c_hi - c_lo)
	print("B1WINDOW box=", box)
	var stack: Array[Node] = [race]
	var mi_count := 0
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is MeshInstance3D:
			var mi := n as MeshInstance3D
			var aabb: AABB = mi.get_aabb()
			var ga: AABB = mi.global_transform * aabb
			if ga.intersects(box):
				mi_count += 1
				var surf := 0
				var mesh := mi.mesh
				if mesh != null:
					surf = mesh.get_surface_count()
				print("B1MESH ", mi.name, " path=", mi.get_path(), " gaabb_pos=", ga.position, " size=", ga.size, " surfaces=", surf, " visible=", mi.visible, " layers=", mi.layers)
		for ch in n.get_children():
			stack.append(ch)
	print("B1MESH_TOTAL ", mi_count)

	# --- prop collision owners near bridge1 / along tunnel ---
	var space := race.get_world_3d().direct_space_state
	for s_probe in [168.0, 176.0, 184.0, 192.0, 200.0, 208.0, 216.0]:
		for lat_probe in [-4.0, -2.0, 0.0, 2.0, 4.0]:
			var base: Vector3 = GauntletTrackData.pose_at(s_probe, lat_probe).origin
			var q := PhysicsRayQueryParameters3D.create(base + Vector3(0, 6.0, 0), base + Vector3(0, -3.0, 0))
			q.collide_with_areas = false
			q.collide_with_bodies = true
			var hit: Dictionary = space.intersect_ray(q)
			if not hit.is_empty():
				var col: Object = hit["collider"]
				var shape_owner: String = "?"
				if col is CollisionObject3D:
					var co := col as CollisionObject3D
					var sid: int = int(hit.get("shape", -1))
					if sid >= 0:
						var ow: int = co.shape_find_owner(sid)
						if ow >= 0:
							var on: Node = co.shape_owner_get_owner(ow)
							shape_owner = str(on.get_path()) if on != null else "?"
				print("B1DOWN s=", s_probe, " lat=", lat_probe, " y=", (hit["position"] as Vector3).y, " road_y=", base.y, " collider=", str(col.get_path()) if col is Node else str(col), " owner=", shape_owner)
	print("B1DOWN_DONE")

	# --- neutralise race camera/HUD, then top-down captures ---
	race.set_process(false)
	race.set_physics_process(false)
	var stack3: Array[Node] = [race]
	var cams3: Array[Node] = []
	while not stack3.is_empty():
		var n3: Node = stack3.pop_back()
		n3.set_process(false)
		n3.set_physics_process(false)
		if n3 is CanvasLayer:
			(n3 as CanvasLayer).visible = false
		if n3 is Camera3D:
			cams3.append(n3)
		for c3 in n3.get_children():
			stack3.append(c3)
	for c4 in cams3:
		c4.get_parent().remove_child(c4)
		c4.queue_free()
	var cam := Camera3D.new()
	cam.fov = 50.0
	root.add_child(cam)
	_topdown(cam, 156.0, 0.0, 26.0)
	await _shot(cam, "top_chevrons_s156")
	_topdown(cam, 0.0, 0.0, 30.0)
	await _shot(cam, "top_start_s0")
	_topdown(cam, 126.0, 0.0, 22.0)
	await _shot(cam, "top_ramp_s126")
	_topdown(cam, 493.0, 0.3, 22.0)
	await _shot(cam, "top_rampasc_s493")
	print("DIR2_DONE")
	quit(0)
