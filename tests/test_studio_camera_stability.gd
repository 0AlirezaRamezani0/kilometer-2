extends SceneTree

## Studio camera regression: the old 0.35-second refit produced visible
## projection jumps, and another fit ran on drag release. Exercise the real
## menu, real car meshes, all ride-height presets and a complete turntable
## sweep on representative simulated viewports. No exports are required.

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


func frames(count: int) -> void:
	for _i in range(count):
		await process_frame


func in_stage(bounds: Rect2, header: Control, panel: Control, viewport_size: Vector2) -> bool:
	var tolerance := 1.5
	return bounds.size.x > 0.0 and bounds.size.y > 0.0 \
		and bounds.position.x >= -tolerance and bounds.end.x <= viewport_size.x + tolerance \
		and bounds.position.y >= header.get_global_rect().end.y - tolerance \
		and bounds.end.y <= panel.get_global_rect().position.y + tolerance


func same_projection(cam: Camera3D, saved_size: float, saved_offset: Vector2, saved_transform: Transform3D) -> bool:
	return cam.projection == Camera3D.PROJECTION_FRUSTUM \
		and absf(cam.size - saved_size) < 0.000001 \
		and cam.frustum_offset.distance_to(saved_offset) < 0.000001 \
		and cam.global_transform.is_equal_approx(saved_transform)


func _run() -> void:
	root.size = Vector2i(1280, 720)
	SettingsManager.load_settings()
	var old_cfg: Dictionary = SettingsManager.vehicle_customizations.duplicate(true)
	var old_scale := SettingsManager.ui_scale
	var old_motion := SettingsManager.reduce_motion
	var old_vehicle := SettingsManager.selected_vehicle_index
	SettingsManager.ui_scale = 1.0
	SettingsManager.reduce_motion = false
	SettingsManager.apply_ui_scale()
	SettingsManager.set_selected_vehicle(0)
	SettingsManager.reset_vehicle_customization(0, false)
	# MainMenu._ready reloads from disk, so persist the controlled fixture first.
	SettingsManager.save_settings()
	var menu := (load("res://scenes/ui/main_menu.tscn") as PackedScene).instantiate() as MainMenu
	root.add_child(menu)
	await frames(5)
	menu.open_garage(1)
	await frames(5)
	# We drive the production _process ourselves so each sample is deterministic.
	menu.set_process(false)
	menu._apply_layout_if_needed(false)
	var cam := menu._camera
	var car := menu._car_holder
	var header := menu._studio_header as Control
	var panel := menu._custom_panel as Control
	check(cam != null and car != null and header != null and panel != null, "studio_camera_and_controls_exist")
	check(VersionInfo.BUILD == "v0.3.4 stable" and VersionInfo.CODE > 21, "requested_version_and_monotonic_android_code", VersionInfo.BUILD)
	var center := car.global_position + Vector3(0.0, 0.8, 0.0)
	var prev := cam.unproject_position(center)
	var base_size := cam.size
	var base_offset := cam.frustum_offset
	var base_transform := cam.global_transform
	var start_angle := car.rotation.y
	var max_step := 0.0
	var drifted := false
	# Six seconds at 60 Hz crosses seventeen former 0.35 s refit boundaries.
	for _i in range(360):
		menu._process(1.0 / 60.0)
		var next := cam.unproject_position(center)
		max_step = maxf(max_step, next.distance_to(prev))
		drifted = drifted or not same_projection(cam, base_size, base_offset, base_transform)
		prev = next
	check(absf(car.rotation.y - start_angle) > 1.0, "normal_motion_still_rotates_vehicle")
	check(not drifted and max_step < 0.02, "auto_turn_has_no_projection_jumps", "max fixed-point step %.4f px" % max_step)
	print("  CAMERA_MAX_FIXED_POINT_STEP_PX %.6f" % max_step)

	# Direct events use exactly the production drag handler; release used to fit
	# again and cause a lens/position pop. Reduced motion still permits dragging.
	SettingsManager.reduce_motion = true
	start_angle = car.rotation.y
	for _i in range(90):
		menu._process(1.0 / 60.0)
	check(absf(car.rotation.y - start_angle) < 0.00001, "reduced_motion_disables_automatic_turn")
	var down := InputEventMouseButton.new()
	down.button_index = MOUSE_BUTTON_LEFT
	down.pressed = true
	menu._unhandled_input(down)
	var motion := InputEventMouseMotion.new()
	motion.relative = Vector2(95.0, 0.0)
	for _i in range(12):
		menu._unhandled_input(motion)
	var up := InputEventMouseButton.new()
	up.button_index = MOUSE_BUTTON_LEFT
	up.pressed = false
	menu._unhandled_input(up)
	check(absf(car.rotation.y - start_angle) > 3.0 and not menu._dragging_car, "manual_drag_and_release_work_with_reduced_motion")
	check(same_projection(cam, base_size, base_offset, base_transform), "manual_drag_release_does_not_reframe_camera")

	var cases := [
		[1280, 720, 1.0], [960, 720, 1.0], [844, 390, 1.2],
		[512, 320, 1.2], [480, 216, 1.5], [360, 240, 1.5],
	]
	for row in cases:
		root.size = Vector2i(int(row[0]), int(row[1]))
		SettingsManager.ui_scale = float(row[2])
		SettingsManager.apply_ui_scale()
		await frames(4)
		menu._apply_layout_if_needed(true)
		await frames(2)
		check(menu._studio_brand.text.contains(VersionInfo.BUILD), "version_label_preserved_%dx%d" % [row[0], row[1]])
		for vehicle in range(VehicleCatalog.get_count()):
			menu.set_garage_tab(0)
			menu._show_vehicle(vehicle, false)
			await frames(2)
			menu.set_garage_tab(1)
			await frames(3)
			# The vehicle and layout are now settled; only a real layout or vehicle
			# change should ever alter this camera throughout the following sweep.
			base_size = cam.size
			base_offset = cam.frustum_offset
			base_transform = cam.global_transform
			var tag := "%dx%d_%.2f_car%d" % [row[0], row[1], row[2], vehicle]
			check(Vector2(cam.global_position.x, cam.global_position.z).length() <= MainMenu.GARAGE_CAM_MAX_ORBIT_M + 0.02 and cam.global_position.y >= 0.65 and cam.global_position.y <= 5.85, "camera_inside_room_" + tag)
			for stance in range(VehicleCustomization.RIDE_HEIGHT_PRESETS.size()):
				var cfg := VehicleCustomization.default_config()
				cfg["ride_height_index"] = stance
				menu._on_customization_changed(cfg)
				check(same_projection(cam, base_size, base_offset, base_transform), "stance_change_does_not_move_camera_%s_h%d" % [tag, stance])
				for angle in range(0, 360, 15):
					car.rotation.y = deg_to_rad(float(angle))
					var bounds := menu._studio_vehicle_bounds()
					var clear := in_stage(bounds, header, panel, root.get_visible_rect().size)
					check(clear, "car_clear_%s_h%d_a%d" % [tag, stance, angle], "bounds=%s header=%s panel=%s viewport=%s" % [str(bounds), str(header.get_global_rect()), str(panel.get_global_rect()), str(root.get_visible_rect().size)])
				check(same_projection(cam, base_size, base_offset, base_transform), "rotation_does_not_move_camera_%s_h%d" % [tag, stance])

	menu.queue_free()
	await frames(2)
	# Tests must not leave the player's selected vehicle, accessibility options
	# or per-car customizations changed in user:// after an ordinary run.
	SettingsManager.vehicle_customizations = old_cfg
	SettingsManager.ui_scale = old_scale
	SettingsManager.reduce_motion = old_motion
	SettingsManager.set_selected_vehicle(old_vehicle)
	SettingsManager.apply_ui_scale()
	SettingsManager.save_settings()
	print("=== STUDIO CAMERA STABILITY SUMMARY: %d passed, %d failed ===" % [passed, failed])
	quit(1 if failed > 0 else 0)
