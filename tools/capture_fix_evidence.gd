extends SceneTree

## Kilometer 2 — visual evidence for the replacement-car fixes (Xvfb, NOT headless).
## Developer/QA tool — excluded from exported builds (see export_presets.cfg).
## Captures, per replacement car: a driving shot (spinning, correctly-oriented
## wheels), a braking shot (brake lights + glow), and slammed/raised ride-height
## shots (body moves, wheels stay grounded).
## Run: xvfb-run godot --path . --script res://tools/capture_fix_evidence.gd
## Output: res://reports/screenshots/fix_evidence_*.png

const OUT_DIR := "res://reports/screenshots/"


func _initialize() -> void:
	await _capture_fix_evidence()
	quit(0)


func _step(frames: int, render: bool = false) -> void:
	if not render:
		RenderingServer.viewport_set_update_mode(root.get_viewport_rid(), RenderingServer.VIEWPORT_UPDATE_DISABLED)
	for _i in range(frames):
		await physics_frame
	RenderingServer.viewport_set_update_mode(root.get_viewport_rid(), RenderingServer.VIEWPORT_UPDATE_ALWAYS)
	await process_frame
	await process_frame


func _save_shot(filename: String) -> void:
	RenderingServer.viewport_set_update_mode(root.get_viewport_rid(), RenderingServer.VIEWPORT_UPDATE_ALWAYS)
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	var err := img.save_png(ProjectSettings.globalize_path(OUT_DIR + filename))
	print("Captured: %s (err=%d, %dx%d)" % [filename, err, img.get_width(), img.get_height()])


func _capture_fix_evidence() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	await process_frame
	DisplayServer.window_set_size(Vector2i(1280, 720))
	root.size = Vector2i(1280, 720)
	SettingsManager.load_settings()
	SettingsManager.graphics_tier = 1

	# index 3 = Dena Plus, 4 = Pars TU5, 5 = 206 SD
	for idx in [3, 4, 5]:
		SettingsManager.set_selected_vehicle(idx)
		var tag := "dena" if idx == 3 else ("pars" if idx == 4 else "206")
		var main = (load("res://scenes/main/main_driving_template.tscn") as PackedScene).instantiate()
		root.add_child(main)
		await _step(50)
		var hud: VehicleHud = main.hud
		var car: SaipaVehicleController = main.vehicle
		car.read_desktop_input = false

		# --- driving at speed (wheels spin, correct facing) ---
		hud.btn_throttle.set_simulated_press(true)
		await _step(170)
		await _save_shot("fix_evidence_%s_driving.png" % tag)

		# --- hard braking (brake lights + glow from behind) ---
		hud.btn_throttle.set_simulated_press(false)
		hud.btn_brake_rev.set_simulated_press(true)
		await _step(22)
		await _save_shot("fix_evidence_%s_braking.png" % tag)
		hud.btn_brake_rev.set_simulated_press(false)
		await _step(30)

		# --- ride height: slammed then raised, wheels grounded both ways ---
		var cfg := VehicleCustomization.default_config()
		cfg["ride_height_index"] = 0
		VehicleCustomization.apply_to_vehicle_controller(car, idx, cfg, true)
		await _step(18, true)
		await _save_shot("fix_evidence_%s_slammed.png" % tag)
		cfg["ride_height_index"] = 3
		VehicleCustomization.apply_to_vehicle_controller(car, idx, cfg, true)
		await _step(18, true)
		await _save_shot("fix_evidence_%s_raised.png" % tag)

		main.queue_free()
		await _step(6, true)

	# ---- Skybox evidence: two gameplay headings on the panorama sky --------
	SettingsManager.set_selected_vehicle(3)
	var main3 = (load("res://scenes/main/main_driving_template.tscn") as PackedScene).instantiate()
	root.add_child(main3)
	await _step(50)
	var hud3: VehicleHud = main3.hud
	hud3.btn_throttle.set_simulated_press(true)
	await _step(120)
	await _save_shot("sky_gameplay_heading_a.png")
	# rotate the car ~120 degrees with sustained steering for a second angle
	hud3.btn_steer_left.set_simulated_press(true)
	await _step(140)
	hud3.btn_steer_left.set_simulated_press(false)
	await _step(30)
	await _save_shot("sky_gameplay_heading_b.png")
	hud3.btn_throttle.set_simulated_press(false)
	main3.queue_free()
	await _step(6, true)
	print("FIX EVIDENCE DONE")
