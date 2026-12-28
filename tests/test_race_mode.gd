extends SceneTree

## Race-mode gate (v0.3.5): surveyed Gauntlet data, collision profile,
## steering/avoidance signs, LAN code retention, and a short live run with
## the test-only player driver on real Jolt vehicles. The full 3-lap soak
## is qa/race_soak.gd (run explicitly; not part of this fast suite).

var passed := 0
var failed := 0


func _init() -> void:
	call_deferred("_run")


func check(ok: bool, label: String, detail: String = "") -> void:
	if ok:
		passed += 1
		print("  [PASS] %s" % label)
	else:
		failed += 1
		push_error("  [FAIL] %s %s" % [label, detail])


func frames(n: int) -> void:
	for _i in range(n):
		await process_frame


func _run() -> void:
	var length := GauntletTrackData.track_length()
	check(GauntletTrackData.SAMPLE_COUNT == 36, "survey_sample_count_36")
	check(absf(length - 1031.96) < 1.5, "survey_closed_length_scaled_1031_96m", str(length))
	check(absf(length - GauntletTrackData.EXPECTED_LENGTH_M) < 20.0, "length_near_expected_845m", str(length))
	check(GauntletTrackData.centreline_points().size() == 36, "centreline_points_exposed")
	var seam_a: Vector3 = GauntletTrackData.point_at(-0.25)["point"]
	var seam_b: Vector3 = GauntletTrackData.point_at(length - 0.25)["point"]
	check(seam_a.distance_to(seam_b) < 0.01, "loop_closure_at_seam", str(seam_a.distance_to(seam_b)))
	check(absf(GauntletTrackData.wrap_progress(-1.0) - (length - 1.0)) < 0.001, "wrap_progress_negative")
	check(absf(GauntletTrackData.progress_delta(length - 1.0, 1.0) - 2.0) < 0.001, "progress_delta_wraps_seam")

	var pose := GauntletTrackData.pose_at(100.0, 1.5)
	check(absf(pose.basis.determinant() - 1.0) < 0.001, "grid_pose_basis_orthonormal", str(pose.basis.determinant()))
	var at100: Dictionary = GauntletTrackData.point_at(100.0)
	check(pose.basis.z.dot(at100["tangent"]) > 0.999, "grid_pose_faces_along_track")
	var near: Dictionary = GauntletTrackData.nearest_on_track(pose.origin, 100.0)
	check(absf(float(near["progress"]) - 100.0) < 0.75, "nearest_progress_matches_pose", str(near["progress"]))
	check(absf(float(near["lateral"]) - 1.5) < 0.35, "nearest_lateral_matches_pose", str(near["lateral"]))

	var v_min := 1e9
	var v_max := 0.0
	for i in range(72):
		var v := GauntletTrackData.target_speed_at(length * float(i) / 72.0, 46.0)
		v_min = minf(v_min, v)
		v_max = maxf(v_max, v)
	check(v_max > 30.0 and v_min < 22.0 and v_min > 5.0, "curvature_speed_profile_varies", "%s..%s" % [v_min, v_max])

	# Measured collision profile: walls, flat bottom, shoulders.
	# Profile mirrored with the reversed spline (travel = +s in current coords):
	# the wide wall shoulder now sits at negative lateral offsets.
	check(absf(GauntletTrackData.PROFILE_OFFSETS[0] + 12.8148) < 0.001 and absf(GauntletTrackData.PROFILE_OFFSETS[GauntletTrackData.PROFILE_OFFSETS.size() - 1] - 11.682) < 0.001, "safety_walls_measured_profile")
	check(absf(GauntletTrackData.PROFILE_Y[7] - 0.4259) < 0.001 and absf(GauntletTrackData.PROFILE_Y[8] - 0.4259) < 0.001 and absf(GauntletTrackData.PROFILE_OFFSETS[7] + 5.7348) < 0.001 and absf(GauntletTrackData.PROFILE_OFFSETS[8] - 4.956) < 0.001, "flat_bottom_profile")
	check(absf(GauntletTrackData.PROFILE_Y[2] - 1.7275) < 0.001 and absf(GauntletTrackData.PROFILE_Y[12] - 1.7275) < 0.001, "shoulder_profile_1_4396m")
	check(GauntletTrackData.LANE_LIMIT <= 3.7, "ai_lane_limit_within_flat_bottom")

	var body := GauntletCollisionBuilder.build_collision()
	check(body != null and body.name == "GauntletCollision", "collision_body_built")
	var shape_node := body.get_child(0) as CollisionShape3D
	var concave := shape_node.shape as ConcavePolygonShape3D
	check(concave != null, "collision_is_concave_ribbon")
	var expected_faces := GauntletTrackData.dense_points().size() * (GauntletTrackData.PROFILE_OFFSETS.size() - 1) * 12
	check(concave.get_faces().size() == expected_faces, "ribbon_face_count", "%d vs %d" % [concave.get_faces().size(), expected_faces])
	body.free()

	# Steering sign convention: local +X is vehicle left, +Z forward.
	check(AiRaceDriver.steer_right_for_local_target(Vector3(2.0, 0.0, 10.0)) < 0.0, "steer_left_is_negative_right_input")
	check(AiRaceDriver.steer_right_for_local_target(Vector3(-2.0, 0.0, 10.0)) > 0.0, "steer_right_is_positive_right_input")
	check(absf(AiRaceDriver.steer_right_for_local_target(Vector3(0.0, 0.0, 10.0))) < 0.001, "steer_centre_zero")
	# Avoidance steers away from the hazard's side.
	check(AiRaceDriver.avoidance_lane(1.5, 0.0, 0.0) < 0.0, "avoid_hazard_on_right_goes_left")
	check(AiRaceDriver.avoidance_lane(-1.5, 0.0, 0.0) > 0.0, "avoid_hazard_on_left_goes_right")
	check(AiRaceDriver.avoidance_lane(2.4, 2.2, 2.0) < 2.4, "avoid_at_edge_moves_inward")
	check(absf(AiRaceDriver.avoidance_lane(2.4, 2.2, 2.0)) <= GauntletTrackData.LANE_LIMIT, "avoidance_lane_within_limits")
	# First ramp on the racing line in current coords: ASC ramp at s=0.061..6.361,
	# lat 1.1..3.4. Car 17.3 m before it (across the wrap) at lane 2.2 must
	# steer clear to the expanded edge 1.1 - margin(1.6) = -0.5.
	check(absf(AiRaceDriver.prop_avoidance_lane(1026.96, 2.2, 2.2) + 0.4814) < 0.01, "prop_avoidance_first_ramp_steers_clear")
	check(is_nan(AiRaceDriver.prop_avoidance_lane(320.0, 0.0, 0.0)), "prop_avoidance_clear_when_no_crates_ahead")
	# Lane validation against the NEXT ramp: at s=480 lane -3 conflicts with the
	# ASC ramp at s=506.3-516.0 (lat -4.17..3.46); the escape must also clear
	# the crate pair at s=517.9 and the DESC face at s=525.9 -> tier-2 lane
	# -5.7695 (all recalculated against the x1.20 prop data).
	check(absf(AiRaceDriver.prop_avoidance_lane(480.0, -3.0, -3.0) + 5.7695) < 0.01, "prop_avoidance_validates_lane_against_next_ramp")

	# LAN implementation stays in the tree (only its menu card retires).
	check(FileAccess.file_exists("res://scenes/multiplayer/lan_lobby.tscn"), "lan_lobby_scene_retained")
	check(FileAccess.file_exists("res://scripts/multiplayer/lan_session.gd"), "lan_session_code_retained")

	# Live short run: real scene, real Jolt vehicles, test-only player driver.
	var packed := load("res://scenes/race/gauntlet_race.tscn") as PackedScene
	check(packed != null, "race_scene_loads")
	if packed != null:
		var race := packed.instantiate() as GauntletRace
		race.test_mode = true
		root.add_child(race)
		var waited := 0
		while not race.built and waited < 1200:
			await process_frame
			waited += 1
		check(race.built, "race_scene_built", "waited=%d" % waited)
		check(race.racers.size() == 6, "six_racers_spawned", str(race.racers.size()))
		var all_jolt := race.racers.size() == 6
		var distinct := true
		var lanes_ok := true
		for i in range(race.racers.size()):
			var car := race.racers[i]["vehicle"] as SaipaVehicleController
			if car == null:
				all_jolt = false
			if absf(float(race.racers[i]["slot_lateral"])) > 2.6:
				lanes_ok = false
			for j in range(i + 1, race.racers.size()):
				var other := race.racers[j]["vehicle"] as SaipaVehicleController
				if car != null and other != null and car.global_position.distance_to(other.global_position) < 3.0:
					distinct = false
		check(all_jolt, "all_racers_are_jolt_vehicle_bodies")
		check(distinct, "grid_has_no_initial_overlap")
		check(lanes_ok, "grid_lanes_within_pm_2_6m")
		var player_driver = race.racers[race.get("_player_slot")]["driver"] if race.racers.size() == 6 else null
		check(player_driver != null, "test_only_player_driver_present_in_test_mode")
		# Free-drive UI integration: the race reuses VehicleHud whole
		# (touch pads, gauge cluster, pause drawer) instead of a rival HUD.
		var hud_node := race.find_child("VehicleHud", false, false) as VehicleHud
		check(hud_node != null, "free_drive_vehicle_hud_present_in_race")
		if hud_node != null:
			check(hud_node.vehicle == race._player_vehicle(), "hud_bound_to_player_vehicle")
			check(hud_node.find_child("ThrottlePad", true, false) != null and hud_node.find_child("SteerLeftPad", true, false) != null, "touch_pads_present")
			check(hud_node.find_child("GaugeCluster", true, false) != null, "gauge_cluster_present")
			check(hud_node.find_child("PauseButton", true, false) != null, "pause_button_present")
			var reset_item := hud_node.find_child("PauseResetButton", true, false) as Button
			check(reset_item != null and not reset_item.visible, "free_drive_reset_retired_in_race")
			hud_node.set_game_paused(true)
			check(hud_node.is_game_paused and paused, "race_pause_engages_pause_drawer")
			hud_node.set_game_paused(false)
			check(not hud_node.is_game_paused and not paused, "race_pause_resumes_cleanly")
		var start_progress: Array[float] = []
		for r in race.racers:
			start_progress.append(float(r["progress"]))
		var max_speed := 0.0
		var ticks := 0
		while ticks < 1500 and race.phase != GauntletRace.Phase.RACING:
			await physics_frame
			ticks += 1
		check(race.phase == GauntletRace.Phase.RACING, "race_reaches_racing_phase", "ticks=%d phase=%d" % [ticks, race.phase])
		ticks = 0
		while ticks < 720:
			await physics_frame
			ticks += 1
			for r in race.racers:
				max_speed = maxf(max_speed, float(r["speed"]))
		var advanced := 0
		var finite_ok := true
		var contained := true
		for i in range(race.racers.size()):
			var r := race.racers[i]
			if float(r["progress"]) - start_progress[i] > 25.0:
				advanced += 1
			var car := r["vehicle"] as SaipaVehicleController
			if car == null or not car.global_position.is_finite():
				finite_ok = false
			if absf(float(r["lateral"])) > 12.0:
				contained = false
		check(max_speed > 4.0, "vehicles_moved_under_physics", str(max_speed))
		check(advanced >= 5, "at_least_five_ai_advanced_on_track", str(advanced))
		check(finite_ok, "all_positions_finite")
		check(contained, "vehicles_contained_by_walls", str(race.racers[0]["lateral"]))
		# Results card + "race again" full reset through the real button.
		race.debug_force_finish_all()
		await frames(4)
		var again := race.find_child("RaceAgainButton", true, false) as Button
		check(again != null and again.is_visible_in_tree(), "results_panel_has_race_again_button")
		if again != null:
			again.pressed.emit()
			await frames(4)
		check(race.phase == GauntletRace.Phase.GRID and race.race_clock == 0.0, "race_again_button_resets_to_grid")
		var all_unfinished := true
		for r in race.racers:
			if bool(r["finished"]):
				all_unfinished = false
		check(all_unfinished, "race_again_clears_finish_state")
		race.queue_free()
		await frames(5)

	print("RACE MODE TESTS: passed=%d failed=%d" % [passed, failed])
	quit(1 if failed > 0 else 0)
