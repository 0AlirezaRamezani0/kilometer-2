extends SceneTree

## v0.3.4 core regressions: malformed saved settings and LAN data must never
## poison live camera/audio/vehicle state or prevent other valid values loading.
## These checks exercise the actual settings and LAN handlers, not just helpers.

var passed := 0
var failed := 0


func check(condition: bool, name: String, detail: String = "") -> void:
	if condition:
		passed += 1
		print("  [PASS] %s %s" % [name, detail])
	else:
		failed += 1
		printerr("  [FAIL] %s %s" % [name, detail])


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	print("=== CORE HARDENING REGRESSION ===")
	_test_customization()
	_test_value_boundaries()
	_test_settings()
	_test_lan_port_override()
	await _test_lan_transforms()
	print("=== CORE HARDENING SUMMARY: %d passed, %d failed ===" % [passed, failed])
	quit(1 if failed else 0)


func _test_customization() -> void:
	var defaults := VehicleCustomization.default_config()
	var bad := {
		"paint_index": Vector3.ONE,
		"finish_index": {},
		"tint_index": -9,
		"rim_index": [],
		"ride_height_index": "not-a-number",
		"engine_level": 2,
		"brake_level": NAN,
		"suspension_level": INF,
		"grip_level": 100000,
		"unknown": 123,
	}
	var clean: Variant = VehicleCustomization.sanitize(bad)
	check(clean is Dictionary, "malformed_customization_returns_dictionary")
	if clean is Dictionary:
		check(clean.size() == defaults.size() and not clean.has("unknown"), "customization_ignores_unknown_keys")
		for key in ["paint_index", "finish_index", "rim_index", "ride_height_index", "brake_level", "suspension_level"]:
			check(clean.get(key) == defaults[key], "customization_bad_%s_uses_default" % key)
		check(clean.get("tint_index", -1) == 0, "customization_clamps_negative")
		check(clean.get("engine_level", -1) == 2, "customization_preserves_valid_index")
		check(clean.get("grip_level", -1) == VehicleCustomization.GRIP_PRESETS.size() - 1, "customization_clamps_high")
	var numeric := VehicleCustomization.sanitize({"paint_index": "2", "engine_level": 1.0})
	check(numeric["paint_index"] == 2 and numeric["engine_level"] == 1, "customization_accepts_legacy_numeric_values")
	check(VehicleCustomization.sanitize([1, 2]) == defaults, "non_dictionary_customization_defaults")


func _test_value_boundaries() -> void:
	var defaults := VehicleCustomization.default_config()
	var invalid: Array = [null, [], {}, Vector2.ONE, NAN, INF, -INF, "garbage", true]
	for key in defaults:
		for index in range(invalid.size()):
			var result := VehicleCustomization.sanitize({key: invalid[index]})
			check(result.get(key) == defaults[key], "each_custom_field_rejects_bad_type_%s_%d" % [key, index])
	check(ValueSanitizer.bounded_integer("1e100", 0, 0, 4) == 4, "huge_finite_number_clamped_before_int_conversion")
	check(ValueSanitizer.bounded_integer("-1e100", 2, 0, 4) == 0, "huge_negative_number_clamped_before_int_conversion")
	check(is_equal_approx(ValueSanitizer.bounded_number("1.25", 1.0, 0.85, 1.5), 1.25), "legacy_decimal_string_is_read")
	check(ValueSanitizer.boolean("false", true) == false and ValueSanitizer.boolean("true", false), "legacy_boolean_strings_are_read")
	check(not ValueSanitizer.boolean([], false) and ValueSanitizer.boolean({}, true), "invalid_boolean_type_uses_fallback")
	check(ValueSanitizer.wrapped_index(-1, 0, 6) == 5 and ValueSanitizer.wrapped_index("7", 0, 6) == 1, "vehicle_index_wraps_legacy_values")
	check(ValueSanitizer.wrapped_index("1e100", 0, 6) == 0, "huge_vehicle_index_uses_default")


func _test_settings() -> void:
	# Restore a developer's existing profile byte-for-byte; CI also uses an isolated user directory.
	var had_file := FileAccess.file_exists(SettingsManager.SAVE_PATH)
	var previous := FileAccess.get_file_as_bytes(SettingsManager.SAVE_PATH) if had_file else PackedByteArray()
	SettingsManager.reset_to_defaults()
	var cfg := ConfigFile.new()
	cfg.set_value(SettingsManager.SECTION, "cam_fov_deg", Vector3.ONE)
	cfg.set_value(SettingsManager.SECTION, "cam_smoothing", NAN)
	cfg.set_value(SettingsManager.SECTION, "cam_distance_m", INF)
	cfg.set_value(SettingsManager.SECTION, "ui_scale", NAN)
	cfg.set_value(SettingsManager.SECTION, "engine_volume", INF)
	cfg.set_value(SettingsManager.SECTION, "fullscreen", [])
	cfg.set_value(SettingsManager.SECTION, "graphics_tier", 2)
	cfg.set_value(SettingsManager.SECTION, "master_volume_db", -9.0)
	cfg.set_value(SettingsManager.SECTION, "music_volume", 0.23)
	cfg.set_value(SettingsManager.SECTION, "selected_vehicle_index", 3)
	cfg.set_value(SettingsManager.CUSTOM_SECTION, str(VehicleCatalog.get_entry(3)["id"]), {"paint_index": {}, "engine_level": 2})
	check(cfg.save(SettingsManager.SAVE_PATH) == OK, "malformed_fixture_saved")
	SettingsManager.load_settings()
	var d := SettingsManager.defaults()
	check(is_equal_approx(SettingsManager.cam_fov_deg, d["cam_fov_deg"]), "bad_camera_type_uses_default")
	check(is_finite(SettingsManager.cam_smoothing) and is_equal_approx(SettingsManager.cam_smoothing, d["cam_smoothing"]), "nan_camera_smoothing_uses_default")
	check(is_finite(SettingsManager.cam_distance_m) and is_equal_approx(SettingsManager.cam_distance_m, d["cam_distance_m"]), "infinite_camera_distance_uses_default")
	check(is_finite(SettingsManager.ui_scale) and is_equal_approx(SettingsManager.ui_scale, d["ui_scale"]), "nan_ui_scale_uses_default")
	check(is_finite(SettingsManager.engine_volume) and is_equal_approx(SettingsManager.engine_volume, d["engine_volume"]), "infinite_engine_volume_uses_default")
	check(SettingsManager.fullscreen == d["fullscreen"], "bad_boolean_uses_default")
	check(SettingsManager.graphics_tier == 2, "valid_graphics_survives_bad_settings")
	check(is_equal_approx(SettingsManager.master_volume_db, -9.0), "valid_master_volume_survives_bad_settings")
	check(is_equal_approx(SettingsManager.music_volume, 0.23), "valid_music_volume_survives_bad_settings")
	check(SettingsManager.selected_vehicle_index == 3, "valid_vehicle_selection_survives_bad_settings")
	var loaded := SettingsManager.get_vehicle_customization(3)
	check(loaded["paint_index"] == VehicleCustomization.default_config()["paint_index"] and loaded["engine_level"] == 2, "settings_keep_valid_per_vehicle_customization")

	# A second, valid legacy profile demonstrates that hardening does not turn
	# ordinary old saves into defaults and still applies the documented ranges.
	var legacy := ConfigFile.new()
	legacy.set_value(SettingsManager.SECTION, "ui_scale", "1.25")
	legacy.set_value(SettingsManager.SECTION, "fullscreen", "false")
	legacy.set_value(SettingsManager.SECTION, "cam_fov_deg", 30)
	legacy.set_value(SettingsManager.SECTION, "graphics_tier", 99)
	legacy.set_value(SettingsManager.SECTION, "selected_vehicle_index", -1)
	check(legacy.save(SettingsManager.SAVE_PATH) == OK, "legacy_fixture_saved")
	SettingsManager.load_settings()
	check(is_equal_approx(SettingsManager.ui_scale, 1.25), "legacy_scale_string_persists")
	check(not SettingsManager.fullscreen, "legacy_false_string_does_not_enable_fullscreen")
	check(is_equal_approx(SettingsManager.cam_fov_deg, 45.0), "camera_range_clamps_low")
	check(SettingsManager.graphics_tier == 2, "graphics_range_clamps_high")
	check(SettingsManager.selected_vehicle_index == VehicleCatalog.get_count() - 1, "legacy_negative_selection_wraps")

	if had_file:
		var restore := FileAccess.open(SettingsManager.SAVE_PATH, FileAccess.WRITE)
		if restore != null:
			restore.store_buffer(previous)
			restore.close()
		check(restore != null, "settings_fixture_restored")
	else:
		check(DirAccess.remove_absolute(ProjectSettings.globalize_path(SettingsManager.SAVE_PATH)) == OK, "settings_fixture_removed")
	SettingsManager.reset_to_defaults()
	SettingsManager.vehicle_customizations.clear()
	if had_file:
		SettingsManager.load_settings()


func _test_lan_port_override() -> void:
	var lan = load("res://scripts/multiplayer/lan_session.gd")
	var prior := OS.get_environment("K2_LAN_PORT")
	OS.set_environment("K2_LAN_PORT", "43888")
	check(lan.game_port() == 43888, "lan_debug_custom_port_is_respected")
	for invalid in ["0", "65536", "-3", "not-a-port", ""]:
		OS.set_environment("K2_LAN_PORT", invalid)
		check(lan.game_port() == 42424, "lan_invalid_port_uses_shipping_default_%s" % invalid)
	OS.set_environment("K2_LAN_PORT", prior)


func _test_lan_transforms() -> void:
	var game = load("res://tests/support/lan_state_probe.gd").new()
	root.add_child(game)
	await process_frame
	var good := Transform3D(Basis(Vector3.UP, 0.4), Vector3(4.0, 1.0, 7.0))
	game._remote_has_state = false
	game._sync_state(good)
	check(game._remote_has_state and game._remote_target.is_equal_approx(good), "valid_lan_transform_accepted")
	var candidates := {
		"nan_axis": Transform3D(Basis(Vector3(NAN, 0, 0), Vector3.UP, Vector3.BACK), good.origin),
		"infinite_axis": Transform3D(Basis(Vector3(INF, 0, 0), Vector3.UP, Vector3.BACK), good.origin),
		"zero_axis": Transform3D(Basis(Vector3.ZERO, Vector3.UP, Vector3.BACK), good.origin),
		"collinear_axes": Transform3D(Basis(Vector3.RIGHT, Vector3.RIGHT, Vector3.BACK), good.origin),
		"reflected_basis": Transform3D(Basis(Vector3.LEFT, Vector3.UP, Vector3.BACK), good.origin),
		"extreme_basis": Transform3D(Basis(Vector3(1e30, 0, 0), Vector3.UP, Vector3.BACK), good.origin),
		"nan_position": Transform3D(Basis.IDENTITY, Vector3(NAN, 1, 2)),
		"outside_world": Transform3D(Basis.IDENTITY, Vector3(700, 1, 2)),
	}
	for label in candidates:
		game._remote_target = good
		game._remote_has_state = true
		game._outlier_count = 0
		game._sync_state(candidates[label])
		check(game._remote_target.is_equal_approx(good) and game._outlier_count == 0, "lan_rejects_%s" % label)
	game._remote_has_state = false
	game._sync_state(Transform3D(Basis(Vector3(NAN, 0, 0), Vector3.UP, Vector3.BACK), good.origin))
	check(not game._remote_has_state, "first_bad_packet_cannot_poison_replica")
	game._sync_state(good)
	check(game._remote_has_state and game._remote_target.is_equal_approx(good), "valid_packet_recovers_after_bad_packet")
	var scaled := Transform3D(good.basis.scaled(Vector3(1.05, 0.98, 1.02)), good.origin)
	game._remote_has_state = false
	game._sync_state(scaled)
	check(game._remote_has_state and game._remote_target.is_finite() and absf(game._remote_target.basis.determinant() - 1.0) < 0.005,
		"valid_slightly_scaled_rotation_is_orthonormalized")
	game._remote_target = good
	game._remote_has_state = true
	game._last_sync_msec = Time.get_ticks_msec()
	game._outlier_count = 0
	var jump := Transform3D(Basis.IDENTITY, good.origin + Vector3(40.0, 0.0, 0.0))
	game._sync_state(jump)
	check(game._outlier_count == 1 and game._remote_target.is_equal_approx(good), "single_far_outlier_is_held")
	game._sync_state(jump)
	check(game._outlier_count == 0 and game._remote_target.is_equal_approx(jump), "two_consistent_packets_recover_after_stall")
	game.queue_free()
	await process_frame
