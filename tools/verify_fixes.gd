extends SceneTree

## Headless verification of the three replacement-car fixes (wheel rest basis,
## body-over-wheels ride height, brake light states). Dev/QA tool, export-excluded.
## Run: godot --headless --path . --script res://tools/verify_fixes.gd

var _pass := 0
var _fail := 0

func _initialize() -> void:
	await _run()
	print("VERIFY FIXES: %d passed, %d failed" % [_pass, _fail])
	quit(0 if _fail == 0 else 1)

func check(ok: bool, label: String, detail: String = "") -> void:
	if ok:
		_pass += 1
		print("  [PASS] %s %s" % [label, detail])
	else:
		_fail += 1
		print("  [FAIL] %s %s" % [label, detail])

func _run() -> void:
	SettingsManager.load_settings()

	# --- 1) Wheel rest orientation on the live vehicle rig ---------------------
	for vid in ["veh_03_ikco_dena_plus", "veh_04_ikco_peugeot_pars_tu5", "veh_05_peugeot_206_sd"]:
		var idx := VehicleCatalog.find_index_by_id(vid)
		var scene := load(VehicleCatalog.get_entry(idx)["vehicle_scene"]) as PackedScene
		var car := scene.instantiate()
		root.add_child(car)
		await physics_frame
		await physics_frame
		var bad := 0
		var pivots: Array[Node3D] = (car.visual_model as VehicleVisualModel).wheel_pivots()
		for p in pivots:
			# After the fix the posed rest basis must be the authored identity, not a
			# 180-degree flip: rows of an identity basis are the unit axes.
			var b := p.transform.basis
			if not b.is_equal_approx(Basis()):
				bad += 1
		check(bad == 0, "%s_wheel_rest_basis_identity" % vid, "(non-identity pivots: %d/4)" % bad)
		var spin0 := pivots[0].transform.basis
		# Roll the car forward visually: pose_visual_wheel with positive spin must
		# rotate the FL wheel about its own axle, staying a pure rotation.
		# Pose and read back in the SAME frame: the controller re-poses every physics
		# frame from wheel RPM, which would overwrite a manual pose immediately.
		(car as SaipaVehicleController).pose_visual_wheel(0, Vector3(0.7351, 0.361, 1.3345), 0.0, 0.7)
		var spun := pivots[0].transform.basis
		check(absf(spun.determinant() - 1.0) < 0.01 and not spun.is_equal_approx(spin0),
			"%s_wheel_spin_rotates_pivot" % vid)
		car.queue_free()
		await physics_frame

	# --- 2) Ride height: body drops, wheels stay grounded ------------------------
	for vid in ["veh_03_ikco_dena_plus", "veh_05_peugeot_206_sd"]:
		var idx := VehicleCatalog.find_index_by_id(vid)
		var showcase := (load(VehicleCatalog.get_entry(idx)["showcase_scene"]) as PackedScene).instantiate()
		root.add_child(showcase)
		await physics_frame
		await physics_frame
		var vm := showcase.find_child("*Visual*", true, false) as ReplacementVehicleVisual
		var pivots: Array[Node3D] = vm.wheel_pivots()
		var wheel_y0 := pivots[0].global_position.y
		var body_node := vm.find_child("BodyLift", true, false) as Node3D
		check(body_node != null and vm.handles_body_lift(), "%s_bodylift_present" % vid)
		var body_y0 := body_node.global_position.y
		# slammed preset = -0.045 m body drop
		var cfg := VehicleCustomization.default_config()
		cfg["ride_height_index"] = 0
		VehicleCustomization.apply_visual_to_showcase(showcase, idx, cfg)
		await physics_frame
		var wheel_y1 := pivots[0].global_position.y
		var body_y1 := body_node.global_position.y
		check(absf(wheel_y1 - wheel_y0) < 0.002, "%s_wheels_stay_grounded" % vid,
			"(dy=%.4f)" % (wheel_y1 - wheel_y0))
		check(absf((body_y1 - body_y0) + 0.045) < 0.01, "%s_body_drops_only" % vid,
			"(dy=%.4f expected -0.045)" % (body_y1 - body_y0))
		showcase.queue_free()
		await physics_frame

	# --- 3) Brake light: segment-precise lens emission, no helper lights ------
	var counts := {"veh_03_ikco_dena_plus": 3, "veh_04_ikco_peugeot_pars_tu5": 2, "veh_05_peugeot_206_sd": 6}
	for vid in ["veh_03_ikco_dena_plus", "veh_04_ikco_peugeot_pars_tu5", "veh_05_peugeot_206_sd"]:
		var idx2 := VehicleCatalog.find_index_by_id(vid)
		var sc := (load(VehicleCatalog.get_entry(idx2)["showcase_scene"]) as PackedScene).instantiate()
		root.add_child(sc)
		await physics_frame
		await physics_frame
		var rvm := sc.find_child("*Visual*", true, false) as ReplacementVehicleVisual
		var tails := rvm.tail_lamp_materials()
		check(tails.size() == int(counts[vid]), "%s_brake_lens_count" % vid,
			"(got %d, want %d — dash/housing/amber must stay out)" % [tails.size(), int(counts[vid])])
		check(rvm.headlamp_materials().size() > 0, "%s_headlamps_classified" % vid)
		check(sc.find_child("BrakeGlow_L", true, false) == null, "%s_no_fake_glow_lights" % vid)
		var textured := 0
		for m in tails:
			if m.albedo_texture != null:
				textured += 1
			check(is_equal_approx(m.emission_energy_multiplier, 0.18), "%s_tail_standby" % vid, "(energy %.3f)" % m.emission_energy_multiplier)
		check(textured == 0, "%s_flat_red_lens" % vid, "(textured %d)" % textured)
		if vid == "veh_04_ikco_peugeot_pars_tu5":
			# the strip's red segment must have been carved into its own surface
			var lenses := sc.find_child("Taillight_Lenses", true, false) as MeshInstance3D
			var split_ok := lenses != null and lenses.mesh != null and lenses.mesh.get_surface_count() >= 2
			check(split_ok, "pars_strip_red_segment_split", "(surface count %s)" % [str(lenses.mesh.get_surface_count()) if lenses != null and lenses.mesh != null else "n/a"])
		rvm.update_cockpit_telemetry(0.0, 0.0, 0.0, true)
		check(is_equal_approx(tails[0].emission_energy_multiplier, 1.55), "%s_braking_full_red" % vid,
			"(energy %.2f)" % tails[0].emission_energy_multiplier)
		rvm.update_cockpit_telemetry(0.0, 0.0, 0.0, false)
		rvm.headlights_enabled = true
		check(is_equal_approx(tails[0].emission_energy_multiplier, 0.42), "%s_running_tail_dim" % vid,
			"(energy %.2f)" % tails[0].emission_energy_multiplier)
		sc.queue_free()
		await physics_frame
