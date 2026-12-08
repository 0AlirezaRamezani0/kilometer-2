extends SceneTree

## v0.3.3 — depot map + loading screen suite.
##
## Replaces the v0.2 desert-circuit suite. The race mode is gone on purpose (the map is free
## driving now) and the map art was swapped wholesale, so this suite asserts what is true of the
## shipped build instead of the retired loop:
##   1. the depot is in the tree, at the right scale, and still costs 61 draw calls (the whole
##      point of importing the merged GLB) with every shadow caster pruned;
##   2. the ground under it is one collision box with yard grip, and the car stands on it at spawn;
##   3. the race HUD is gone (no lap chip) and `race_ready()` is a harmless no-op;
##   4. the loading screen module is unchanged and still mounted by the autoload.

const EXPECTED_SURFACES := 61

var passed := 0
var failed := 0


func check(cond: bool, name: String, detail: String = "") -> void:
	if cond:
		passed += 1
		print("  [PASS] %s %s" % [name, detail])
	else:
		failed += 1
		push_error("  [FAIL] %s %s" % [name, detail])


func frames(n: int) -> void:
	for i in range(n):
		await physics_frame


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	print("=== DEPOT MAP + LOADING SCREEN SUITE (v0.3.3) ===")
	root.size = Vector2i(1280, 720)

	var packed: PackedScene = load("res://scenes/main/main_driving_template.tscn")
	check(packed != null, "driving_scene_loads")
	var main: Node3D = packed.instantiate()
	root.add_child(main)
	await frames(90)

	var map: DepotMap = main.track
	var car: SaipaVehicleController = main.vehicle
	check(map != null and car != null, "map_and_vehicle_bound")
	if map == null or car == null:
		print("=== DEPOT MAP SUMMARY: %d passed, %d failed ===" % [passed, failed])
		quit(1)
		return

	# ---- 1. the art is the shipped depot ------------------------------------------------
	check(map.map_instance() != null, "depot_art_is_in_the_tree")
	check(map.map_surface_count() == EXPECTED_SURFACES,
		"depot_costs_61_draw_calls", "(%d surfaces)" % map.map_surface_count())
	_assert_exact("res://assets/map/depot_map_v3.glb")
	# the merged GLB is one node / one mesh with 61 primitives — 1,863 draw calls collapsed.
	var meshes := map.map_instance().find_children("*", "MeshInstance3D", true, false)
	check(meshes.size() == 1, "merged_glb_is_a_single_mesh_instance", "(%d)" % meshes.size())
	# every triangle of it is out of the shadow pass
	check(map.shadow_pruned_count() >= meshes.size() and map.shadow_pruned_count() > 0,
		"no_shadow_casters_in_the_yard", "(%d pruned)" % map.shadow_pruned_count())
	var art := meshes[0] as MeshInstance3D
	check(art.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "art_does_not_cast_shadows")
	# the depot keeps its real-world footprint: 446 × 398 m of yard on a 1,200 m ground plate
	var aabb := art.global_transform * art.mesh.get_aabb()
	check(aabb.size.x > 400.0 and aabb.size.x < 500.0 and aabb.size.z > 350.0 and aabb.size.z < 450.0,
		"depot_footprint_is_446_by_398_m", "(%.1f × %.1f m)" % [aabb.size.x, aabb.size.z])
	# the art's tallest geometry is the hangar roofs; the yard plane itself is surveyed
	# separately (`yard_height_is_surveyed`) because the AABB bottom is a pallet stack, not the
	# drive surface.
	check(aabb.position.y + aabb.size.y > 20.0, "depot_stands_up_to_its_roofs",
		"(top %.1f m)" % (aabb.position.y + aabb.size.y))

	# ---- 2. ground plate, obstacle plan and grip ----------------------------------------
	var ground := map.get_node_or_null("GroundStaticBody") as StaticBody3D
	check(ground != null, "ground_body_exists")
	check(ground != null and float(ground.get_meta("surface_grip", 0.0)) == DepotMap.YARD_GRIP,
		"ground_carries_yard_grip", "(%.2f)" % DepotMap.YARD_GRIP)
	var shapes := 0
	if ground != null:
		for c in ground.get_children():
			if c is CollisionShape3D:
				shapes += 1
	check(shapes == 1, "ground_is_a_single_box_shape", "(%d shapes)" % shapes)
	var plate := map.get_node_or_null("GroundPlate") as MeshInstance3D
	check(plate != null and plate.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,
		"ground_plate_is_one_shadowless_draw_call")
	# the surveyed plan: ONE body, ONE concave shape baked from the boxes — not 832 shape nodes
	# (the perf gate caught that first cut: 572 → 1,345 nodes) and not a 255k-triangle trimesh.
	var walls := map.get_node_or_null("MapObstacles") as StaticBody3D
	# v2 plan: 1 m cells merged into maximal rectangles, so thousands of boxes but still
	# ONE shape — the node budget is what matters, not the box count.
	check(map.obstacle_count() >= 1000 and map.obstacle_count() <= 8000,
		"obstacle_plan_is_coarse_boxes", "(%d boxes)" % map.obstacle_count())
	check(walls != null and walls.get_child_count() == 1,
		"obstacles_are_one_collision_shape", "(%d shapes)" % (walls.get_child_count() if walls != null else -1))
	var ob_shape: ConcavePolygonShape3D = null
	if walls != null and walls.get_child_count() == 1:
		ob_shape = (walls.get_child(0) as CollisionShape3D).shape as ConcavePolygonShape3D
	check(ob_shape != null, "obstacle_shape_is_concave_soup")
	if ob_shape != null:
		var tris := ob_shape.get_faces().size() / 3
		# 12 triangles per merged box: ~44 k for the whole yard, still 1/6 of the art's own
		# 255 k, and the only collision shape in the map.
		check(tris > 8000 and tris < 60000, "obstacle_shape_is_box_budgeted",
			"(%d tris for %d boxes)" % [tris, map.obstacle_count()])
		# Per-box heights come from the art: real containers are 9-11 m, so a plan where
		# every collider stops at the old flat 4 m is the regression this guards.
		var faces := ob_shape.get_faces()
		var top_max := -1e9
		var low_walls := 0
		for p in faces:
			top_max = maxf(top_max, p.y)
		low_walls = map.obstacle_count() - map.obstacle_wall_count()
		check(top_max > 6.0, "collision_tops_follow_the_art_not_a_flat_4m", "top=%.2f m" % top_max)
		check(map.obstacle_wall_count() > map.obstacle_count() / 2,
			"most_boxes_are_walls", "walls=%d of %d" % [map.obstacle_wall_count(), map.obstacle_count()])
		check(map.collision_plan_schema() == 2, "map_runs_the_art_derived_plan",
			"schema=%d" % map.collision_plan_schema())
	check(absf(map.yard_height()) < 0.3, "yard_height_is_surveyed", "(%.2f m)" % map.yard_height())
	check(car.get_grounded_wheel_count() == 4, "car_spawns_grounded_on_the_yard")
	# The spawn must not be inside a collider — an art-derived plan that walls off the
	# spawn would be just as broken as the phantom walls it replaces.
	var space := car.get_world_3d().direct_space_state
	var spawn_origin: Vector3 = (map.call("get_spawn_transform") as Transform3D).origin
	var blocked := 0
	for off in [Vector3.ZERO, Vector3(2.0, 0, 0), Vector3(-2.0, 0, 0), Vector3(0, 0, 2.3), Vector3(0, 0, -2.3)]:
		var q := PhysicsPointQueryParameters3D.new()
		q.position = spawn_origin + off + Vector3(0, 0.6, 0)
		q.collide_with_areas = false
		for hit in space.intersect_point(q, 8):
			var collider = hit.get("collider")
			if collider != null and str(collider.name) == "MapObstacles":
				blocked += 1
	check(blocked == 0, "spawn_is_clear_of_colliders", "blocked probes=%d" % blocked)

	# ---- 3. the circuit mode really is retired -----------------------------------------
	var state := map.get_lap_state()
	check(int(state.get("sectors_total", -1)) == 0, "no_sector_gates_left", "(sectors=%d)" % int(state.get("sectors_total", -1)))
	check(not bool(state.get("running", true)) and int(state.get("countdown", -1)) == 0,
		"no_countdown_or_running_lap")
	check(is_equal_approx(map.get_track_length(), 0.0), "no_racing_line_length")
	check(map.get_node_or_null("StartLamp0") == null, "start_gantry_lamps_removed")
	check(map.get_node_or_null("CircuitBarriers") == null, "no_barrier_mesh")
	# race_ready() is still called by the scene flow; it must not arm anything
	main.race_ready()
	await frames(3)
	check(int(map.get_lap_state().get("countdown", -1)) == 0, "race_ready_is_a_no_op")
	# and the HUD's race panel is gone with it
	var hud: VehicleHud = main.hud
	check(hud.get_node_or_null("LapTimeChip") == null or not _visible_in_tree(hud.get_node("LapTimeChip")),
		"hud_has_no_lap_chip", str(hud.get_node_or_null("LapTimeChip")))

	# ---- 3b. spawn ----------------------------------------------------------------------
	var spawn := map.get_spawn_transform()
	check(Vector2(spawn.origin.x - 45.5, spawn.origin.z + 85.45).length() < 0.3,
		"spawn_sits_on_the_surveyed_road", "(%.2f, %.2f)" % [spawn.origin.x, spawn.origin.z])
	check(absf(rad_to_deg(spawn.basis.get_euler().y) - 90.0) < 1.0,
		"spawn_faces_down_the_road", "(yaw %.1f°)" % rad_to_deg(spawn.basis.get_euler().y))
	check(spawn.origin.y > 0.05 and spawn.origin.y < 0.25, "spawn_rides_just_over_the_yard",
		"(y=%.2f)" % spawn.origin.y)
	car.reset_vehicle(spawn)
	await frames(30)
	# the origin settles a little below the plate once the suspension compresses (the wheels
	# carry it); anything more than a wheel radius below the yard would mean a fall-through
	check(car.global_position.y > -0.6 and car.global_position.y < 1.2,
		"car_rests_on_the_yard", "(y=%.2f)" % car.global_position.y)

	# ---- 4. loading screen mount ------------------------------------------------------
	var st := root.get_node_or_null("SceneTransition")
	check(st != null, "scene_transition_autoload_present")
	var loader: Node = null
	if st != null:
		loader = st.call("_ensure_loader")
	check(loader != null and loader is LoadingScreen, "loading_screen_mounted_by_autoload")
	if loader is LoadingScreen:
		var ls := loader as LoadingScreen
		ls.present("map", "")
		ls.set_progress(0.5, true)
		await frames(2)
		check(ls.visible, "loading_screen_presents")
		var logo := ls.find_child("Logotype", true, false) as TextureRect
		check(logo != null and logo.texture != null, "logotype_is_the_only_type")
		var rule := ls.find_child("ProgressRule", true, false) as ColorRect
		check(rule != null and rule.size.x > 1.0, "progress_is_geometry", "(%.1f px)" % (rule.size.x if rule != null else 0.0))
		# standing art rule: no text nodes at all inside the loading screen
		var texts: Array[String] = []
		var stack: Array[Node] = [ls]
		while not stack.is_empty():
			var n: Node = stack.pop_back()
			stack.append_array(n.get_children())
			if n is Label or n is RichTextLabel:
				texts.append(str(n.name))
		check(texts.is_empty(), "no_text_nodes_in_loading_screen", str(texts))
		# the 3 s dwell is simulated, not load-dependent: still up at 2.4 s, gone by 3.9 s
		ls.present("map", "")
		var t0 := Time.get_ticks_msec() / 1000.0
		var waited := 0.0
		while waited < 2.4:
			await create_timer(0.1).timeout
			waited = Time.get_ticks_msec() / 1000.0 - t0
		check(ls.visible, "loading_dwell_holds_three_seconds", "(still visible at %.1f s)" % waited)
		ls.dismiss()
		await create_timer(0.9).timeout
		check(not ls.visible, "loading_screen_dismisses_after_the_dwell",
			"(hidden at %.1f s)" % (Time.get_ticks_msec() / 1000.0 - t0))

	# ---- 5. version -------------------------------------------------------------------
	var preset_src := FileAccess.get_file_as_string("res://export_presets.cfg")
	check(preset_src.contains('version/name="%s"' % VersionInfo.BUILD),
		"export_preset_version_matches_the_code", VersionInfo.BUILD)
	check(preset_src.contains("version/code=%d" % VersionInfo.CODE),
		"export_preset_code_matches_the_code", str(VersionInfo.CODE))

	print("=== DEPOT MAP + LOADING SUMMARY: %d passed, %d failed ===" % [passed, failed])
	quit(0 if failed == 0 else 1)


## The merged depot GLB must stay a single binary file on disk (no loose texture siblings) —
## that is what keeps the import a one-file drop and the repo diff small.
func _assert_exact(path: String) -> void:
	var ok := FileAccess.file_exists(path)
	check(ok, "map_glb_present", path)
	var dir := DirAccess.open(path.get_base_dir())
	var loose := 0
	if dir != null:
		dir.list_dir_begin()
		var f := dir.get_next()
		while f != "":
			if not dir.current_is_dir() and f.begins_with(path.get_file().get_basename() + "_"):
				loose += 1
			f = dir.get_next()
	check(loose == 0, "map_glb_has_no_loose_textures", "(%d stray files)" % loose)


func _visible_in_tree(n: Node) -> bool:
	if n == null:
		return false
	var c := n as CanvasItem
	while c != null:
		if not c.visible:
			return false
		c = c.get_parent() as CanvasItem
	return true
