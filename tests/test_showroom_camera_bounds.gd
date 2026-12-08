extends SceneTree

## Regression guard for the vehicle-selection showroom camera: across landscape
## viewport sizes and the full idle tour, its position and sightline stay inside
## the measured clear garage volume rather than crossing an exterior wall.

var passed := 0
var failed := 0


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, label: String, detail: String = "") -> void:
	if ok:
		passed += 1
		print("  [PASS] %s %s" % [label, detail])
	else:
		failed += 1
		push_error("  [FAIL] %s %s" % [label, detail])


func _frames(count: int) -> void:
	for _i in range(count):
		await process_frame


func _run() -> void:
	root.size = Vector2i(1280, 720)
	SettingsManager.load_settings()
	SettingsManager.set_selected_vehicle(0)
	var menu := (load("res://scenes/ui/main_menu.tscn") as PackedScene).instantiate() as MainMenu
	root.add_child(menu)
	await _frames(5)
	menu.open_garage(0)
	await _frames(4)
	menu.set_garage_tab(0)
	await _frames(3)

	_check(menu._garage_loaded, "optimized_showroom_garage_loaded")
	_check(menu._camera != null and is_equal_approx(menu._camera.fov, 50.0),
		"garage_camera_uses_wider_safe_fov")

	var safe_half := MainMenu.GARAGE_CAM_INTERIOR_HALF_EXTENT_M - MainMenu.GARAGE_CAM_MARGIN_M
	var phases := [0.0, 0.55, 1.10, 1.65, 2.20, 2.75, 3.30, 3.85, 4.40, 4.95, 5.50, 6.05]
	var layouts := [Vector2(844.0, 390.0), Vector2(1280.0, 720.0), Vector2(1920.0, 1080.0), Vector2(2560.0, 1080.0)]
	for layout_index in range(layouts.size()):
		menu.apply_layout(layouts[layout_index])
		menu._tour_blend = 1.0
		for phase_index in range(phases.size()):
			menu._orbit_phase = phases[phase_index]
			menu._update_camera_transform()
			var pos: Vector3 = menu._camera.global_position
			var flat_radius := Vector2(pos.x, pos.z).length()
			_check(flat_radius <= safe_half + 0.02,
				"layout_%d_tour_%d_camera_inside_radial_limit" % [layout_index, phase_index],
				"r=%.3f limit=%.3f" % [flat_radius, safe_half])
			_check(absf(pos.x) <= safe_half + 0.02 and absf(pos.z) <= safe_half + 0.02,
				"layout_%d_tour_%d_camera_inside_room_bounds" % [layout_index, phase_index])
			_check(pos.y >= 0.65 and pos.y <= 5.85,
				"layout_%d_tour_%d_camera_clear_of_floor_and_ceiling" % [layout_index, phase_index],
				"y=%.3f" % pos.y)
			var target := Vector3(0.0, menu._look_y, 0.0)
			var sightline_clear := true
			for ray_step in range(11):
				var t := float(ray_step) / 10.0
				var point := pos.lerp(target, t)
				if absf(point.x) > safe_half + 0.02 or absf(point.z) > safe_half + 0.02 or point.y < 0.60 or point.y > 5.90:
					sightline_clear = false
					break
			_check(sightline_clear,
				"layout_%d_tour_%d_sightline_stays_inside_clear_volume" % [layout_index, phase_index])

	menu.queue_free()
	await _frames(2)
	print("=== SHOWROOM CAMERA BOUNDS SUMMARY: %d passed, %d failed ===" % [passed, failed])
	quit(1 if failed > 0 else 0)
