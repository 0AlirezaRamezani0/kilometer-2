extends SceneTree

## Direct regressions for replay/ghost, touch controls, modal focus, instrument
## telemetry, inline icons and the actual Sport Pride visual rig.

var passed := 0
var failed := 0


func check(ok: bool, name: String, detail: String = "") -> void:
	if ok:
		passed += 1
		print("  [PASS] %s %s" % [name, detail])
	else:
		failed += 1
		printerr("  [FAIL] %s %s" % [name, detail])


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	print("=== COMPONENT INTEGRATION REGRESSION ===")
	await _test_replay_and_vehicle()
	await _test_touch_controls()
	await _test_modal_stack()
	await _test_gauge_and_icons()
	print("=== COMPONENT INTEGRATION SUMMARY: %d passed, %d failed ===" % [passed, failed])
	quit(1 if failed else 0)


func _test_replay_and_vehicle() -> void:
	var packed := load("res://scenes/vehicle/saipa_pride_vehicle.tscn") as PackedScene
	var car := packed.instantiate() as SaipaVehicleController
	root.add_child(car)
	await process_frame
	car.set_physics_process(false)
	car.freeze = true
	car.read_desktop_input = false
	check(car.visual_model is SaipaVisualModel, "actual_vehicle_binds_saipa_visual_model")
	var cfg := VehicleCustomization.default_config()
	cfg["paint_index"] = 4
	cfg["engine_level"] = 1
	VehicleCustomization.apply_to_vehicle_controller(car, 0, cfg, true)
	check(car.visual_model.body_paint_color.is_equal_approx(VehicleCustomization.resolve_paint_color(0, cfg)), "custom_paint_reaches_actual_visual_rig")
	check(car.max_engine_force_n > float(VehicleCatalog.get_entry(0)["engine_force_n"]), "tuning_reaches_vehicle_physics")

	var recorder := ReplayRecorder.new()
	root.add_child(recorder)
	recorder.set_physics_process(false)
	recorder.bind(car, null)
	check(not recorder.start_replay(), "replay_requires_samples")
	recorder.toggle_ghost()
	check(not recorder.is_ghost_active(), "ghost_requires_samples")
	for i in range(25):
		car.global_transform = Transform3D(Basis.IDENTITY, Vector3(float(i) * 0.5, 1.0, 0.0))
		recorder._physics_process(ReplayRecorder.SAMPLE_DT)
	check(recorder.sample_count() == 25, "recorder_collects_vehicle_transforms")
	var prior := car.global_transform
	var signals := [0, 0]
	recorder.replay_started.connect(func(): signals[0] += 1)
	recorder.replay_finished.connect(func(): signals[1] += 1)
	check(recorder.start_replay() and recorder.is_replaying(), "replay_starts_with_samples")
	check(car.freeze and not car.read_desktop_input, "replay_freezes_physics_and_input")
	check(not recorder.start_replay(), "replay_cannot_start_twice")
	recorder._physics_process(2.0)
	check(not recorder.is_replaying() and car.global_transform.is_equal_approx(prior), "replay_restores_original_pose")
	check(car.freeze and not car.read_desktop_input and signals == [1, 1], "replay_restores_prior_flags_and_emits_signals")
	car.freeze = false
	car.read_desktop_input = true
	check(recorder.start_replay(), "second_replay_starts")
	recorder._physics_process(2.0)
	check(not car.freeze and car.read_desktop_input, "replay_restores_unfrozen_input_state")
	car.freeze = true
	car.read_desktop_input = false
	recorder.toggle_ghost()
	check(recorder.is_ghost_active() and root.get_node_or_null("GhostCar") != null, "ghost_uses_showcase_scene")
	recorder._physics_process(0.025)
	var ghost := root.get_node_or_null("GhostCar") as Node3D
	check(ghost != null and ghost.global_transform.is_finite(), "ghost_interpolation_stays_finite")
	recorder.toggle_ghost()
	check(not recorder.is_ghost_active(), "ghost_toggles_off")
	await process_frame
	check(root.get_node_or_null("GhostCar") == null, "ghost_is_removed_from_scene")
	for i in range(320):
		car.global_position = Vector3(float(i), 1.0, 0.0)
		recorder._physics_process(ReplayRecorder.SAMPLE_DT)
	check(recorder.sample_count() == ReplayRecorder.MAX_SAMPLES, "replay_ring_buffer_is_bounded")
	recorder.queue_free()
	car.queue_free()
	await process_frame


func _test_touch_controls() -> void:
	var pedal := TouchPedalButton.new()
	root.add_child(pedal)
	var events: Array[bool] = []
	pedal.pedal_changed.connect(func(value: bool): events.append(value))
	pedal.set_simulated_press(true)
	check(pedal.is_pressed_down and events == [true], "pedal_press_emits_and_sets_state")
	pedal.input_blocked = true
	check(not pedal.is_pressed_down and events == [true, false], "blocking_pedal_clears_press")
	pedal.set_simulated_press(true)
	check(not pedal.is_pressed_down, "blocked_pedal_cannot_press")
	pedal.input_blocked = false
	pedal._recompute_state()
	check(not pedal.is_pressed_down, "blocked_pedal_press_does_not_latch_after_unblock")
	pedal.set_simulated_press(true)
	pedal.set_simulated_press(false)
	check(not pedal.is_pressed_down, "pedal_releases_normally_after_unblock")

	var bar := TouchAnalogSteerBar.new()
	root.add_child(bar)
	bar.set_simulated_raw_axis(0.03)
	check(is_zero_approx(bar.steer_value), "analog_steer_applies_deadzone")
	bar.set_simulated_raw_axis(-0.8)
	check(bar.steer_value < -0.7, "analog_steer_preserves_direction")
	bar.input_blocked = true
	check(is_zero_approx(bar.steer_value), "blocking_analog_clears_axis")
	bar.set_simulated_raw_axis(1.0)
	check(is_zero_approx(bar.steer_value), "blocked_analog_cannot_steer")
	bar.input_blocked = false
	bar._process(0.1)
	check(is_zero_approx(bar.steer_value) and is_zero_approx(bar._raw_axis), "blocked_analog_input_does_not_latch_after_unblock")
	bar.set_simulated_raw_axis(1.0)
	check(is_equal_approx(bar.steer_value, 1.0), "analog_works_after_unblock")
	pedal.queue_free()
	bar.queue_free()
	await process_frame


func _test_modal_stack() -> void:
	var host := Control.new()
	root.add_child(host)
	var base := Control.new()
	var first := Control.new()
	var second := Control.new()
	host.add_child(base)
	host.add_child(first)
	host.add_child(second)
	var base_button := Button.new()
	var first_button := Button.new()
	var second_button := Button.new()
	base.add_child(base_button)
	first.add_child(first_button)
	second.add_child(second_button)
	first.visible = false
	second.visible = false
	await process_frame
	base_button.grab_focus()
	var stack := UiModalStack.new(base)
	stack.push(first, first_button)
	check(stack.size() == 1 and stack.top() == first and first.visible, "first_modal_pushes")
	check(base.focus_behavior_recursive == Control.FOCUS_BEHAVIOR_DISABLED and root.gui_get_focus_owner() == first_button, "modal_traps_focus_and_disables_base")
	stack.push(second, second_button)
	check(stack.size() == 2 and stack.top() == second and first.focus_behavior_recursive == Control.FOCUS_BEHAVIOR_DISABLED, "nested_modal_disables_previous_modal")
	check(root.gui_get_focus_owner() == second_button, "nested_modal_receives_focus")
	stack.pop()
	check(not second.visible and first.visible and root.gui_get_focus_owner() == first_button, "popping_nested_modal_restores_focus")
	check(stack.handle_cancel() and stack.is_empty() and not first.visible, "cancel_unwinds_last_modal")
	check(root.gui_get_focus_owner() == base_button and base.focus_behavior_recursive != Control.FOCUS_BEHAVIOR_DISABLED, "closing_modal_restores_base_focus")
	check(not stack.handle_cancel(), "empty_modal_stack_does_not_consume_cancel")
	host.queue_free()
	await process_frame


func _test_gauge_and_icons() -> void:
	var gauge := PersianGaugeCluster.new()
	root.add_child(gauge)
	gauge.update_telemetry(82.0, 0.5, "D", true, false, true, 0.8, 0.3, 3)
	check(is_equal_approx(gauge.speed_kmh, 82.0) and gauge.speed_label.text == "82", "gauge_displays_live_speed")
	check(gauge.gear_code == "D" and gauge.gear_caption.text.contains("۳"), "gauge_formats_persian_gear")
	check(gauge.braking and gauge.headlights and is_equal_approx(gauge.throttle_ratio, 0.8), "gauge_receives_vehicle_indicators")
	gauge.set_telemetry(-5.0, 99999.0, "خلاص", false, false, false, 0.0, 0.0, "N")
	check(is_zero_approx(gauge.speed_kmh) and is_equal_approx(gauge.rpm, gauge.max_rpm), "gauge_clamps_telemetry")
	check(UiIcon.has_icon("play") and not UiIcon.has_icon("nonexistent"), "icon_registry_recognizes_known_shapes")
	check(UiIcon.svg_for("nonexistent") == UiIcon.svg_for("info"), "unknown_icon_falls_back_to_info")
	var icon := UiIcon.texture("play", 24)
	check(icon != null and icon == UiIcon.texture("play", 24), "icon_texture_is_cached")
	gauge.queue_free()
	await process_frame
