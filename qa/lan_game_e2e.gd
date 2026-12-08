extends SceneTree

## Two-process integration probe for the real LanSession autoload, loading
## transition and LanGame scene. Run via qa/lan_game_e2e.sh, never alone.
## Both peers have independent settings directories and exchange actual RPCs.

const LogCapture := preload("res://qa/support/k2_log_capture.gd")
const GAME_PATH := "res://scenes/multiplayer/lan_game.tscn"
const LOBBY_PATH := "res://scenes/multiplayer/lan_lobby.tscn"

class Barrier extends Node:
	var reached := {}

	@rpc("any_peer", "call_remote", "reliable")
	func arrive(stage: String) -> void:
		reached[stage] = true


var passed := 0
var failed := 0
var role := ""
var capture: LogCapture
var barrier: Barrier
var session: Node


func _initialize() -> void:
	capture = LogCapture.new()
	capture.install(PackedStringArray(["ObjectDB instances were leaked", "resources still in use at exit"]))
	call_deferred("_run")


func _check(ok: bool, label: String, detail: String = "") -> bool:
	if ok:
		passed += 1
		print("  [PASS] %s %s" % [label, detail])
	else:
		failed += 1
		printerr("  [FAIL] %s %s" % [label, detail])
	return ok


func _wait_for(predicate: Callable, seconds: float) -> bool:
	var end := Time.get_ticks_msec() + int(seconds * 1000.0)
	while Time.get_ticks_msec() < end:
		if predicate.call():
			return true
		await create_timer(0.1).timeout
	return predicate.call()


func _barrier(stage: String) -> bool:
	barrier.rpc("arrive", stage)
	return await _wait_for(func(): return barrier.reached.has(stage), 12.0)


func _run() -> void:
	role = OS.get_environment("K2_E2E_ROLE")
	if not _check(role == "host" or role == "client", "role_configured", role):
		await _finish()
		return
	await process_frame
	session = root.get_node_or_null("LanSession")
	if not _check(session != null, "real_lan_autoload_present"):
		await _finish()
		return
	barrier = Barrier.new()
	barrier.name = "K2E2EBarrier"
	root.add_child(barrier)
	SettingsManager.load_settings()
	var own_idx := 1 if role == "host" else 4
	var other_idx := 4 if role == "host" else 1
	var own_paint := 3 if role == "host" else 5
	var other_paint := 5 if role == "host" else 3
	var own_engine := 1 if role == "host" else 2
	var other_engine := 2 if role == "host" else 1
	var own_cfg := VehicleCustomization.default_config()
	own_cfg["paint_index"] = own_paint
	own_cfg["engine_level"] = own_engine
	SettingsManager.set_selected_vehicle(own_idx)
	SettingsManager.set_vehicle_customization(own_idx, own_cfg, true)
	var err: int = session.host_room() if role == "host" else session.join_room("127.0.0.1")
	if not _check(err == OK, "session_started", "code=%d" % err):
		await _finish()
		return
	var game_ready := await _wait_for(func():
		return current_scene != null and current_scene.scene_file_path == GAME_PATH, 35.0)
	if not _check(game_ready, "real_lan_game_loaded_through_transition"):
		await _finish()
		return
	var game: Node = current_scene
	var both_ready := await _wait_for(func():
		return is_instance_valid(game) and game.get("_local_car") != null and game.get("_remote_car") != null \
			and bool(game.get("_partner_acked")) and bool(game.get("_partner_custom_acked")) \
			and bool(game.get("_remote_has_state")), 18.0)
	if not _check(both_ready, "both_cars_and_reliable_handshakes_ready"):
		await _finish()
		return
	var local_car: Node3D = game.get("_local_car")
	var remote_car: Node3D = game.get("_remote_car")
	var remote_cfg: Dictionary = game.get("_remote_custom")
	_check(int(game.get("_own_idx")) == own_idx and int(game.get("_remote_idx")) == other_idx,
		"different_vehicle_choices_replicated")
	_check(int(remote_cfg.get("paint_index", -1)) == other_paint and int(remote_cfg.get("engine_level", -1)) == other_engine,
		"per_vehicle_customization_replicated", str(remote_cfg))
	_check(local_car.global_transform.is_finite() and remote_car.global_transform.is_finite(), "replica_transforms_finite")
	if not _check(await _barrier("initial_checked"), "both_peers_checked_initial_state"):
		await _finish()
		return

	# A genuine any_peer RPC with malformed input exercises the actual remote
	# handler and sanitizer, not the transport-stubbed unit test.
	if role == "client":
		game.rpc("_announce_customization", {"paint_index": Vector3.ONE, "engine_level": 2})
	var hud = game.get("_hud")
	var throttle = hud.get("btn_throttle") if hud != null else null
	_check(throttle != null and throttle.has_method("set_simulated_press"), "driving_input_available")
	var origin_before: Vector3 = (game.get("_remote_target") as Transform3D).origin
	if throttle != null:
		throttle.call("set_simulated_press", true)
	await create_timer(3.0).timeout
	if throttle != null and is_instance_valid(throttle):
		throttle.call("set_simulated_press", false)
	var moved := await _wait_for(func():
		return is_instance_valid(game) and (game.get("_remote_target") as Transform3D).origin.distance_to(origin_before) > 0.05, 5.0)
	_check(moved, "driving_state_moves_remote_replica")
	if role == "host":
		var sanitized := await _wait_for(func():
			var cfg: Dictionary = game.get("_remote_custom")
			return cfg.get("paint_index", -1) == 0 and cfg.get("engine_level", -1) == 2, 8.0)
		_check(sanitized, "malformed_rpc_defaults_bad_field_preserves_valid_field")
	if not _check(await _barrier("data_checked"), "both_peers_completed_data_checks"):
		await _finish()
		return
	if role == "client":
		# Do not tear down ENet while the last reliable barrier packet is still
		# queued. The host explicitly permits disconnect after it received it.
		var permitted := await _wait_for(func(): return barrier.reached.has("host_ready_to_disconnect"), 12.0)
		_check(permitted, "host_acknowledged_data_checks")
		session.close()
		_check(int(session.get("state")) == 0, "client_disconnects_cleanly")
	else:
		barrier.rpc("arrive", "host_ready_to_disconnect")
		var closed := await _wait_for(func(): return int(session.get("state")) == 0, 12.0)
		_check(closed, "host_returns_idle_after_disconnect")
		var lobby := await _wait_for(func():
			return current_scene != null and current_scene.scene_file_path == LOBBY_PATH, 20.0)
		_check(lobby, "host_returns_to_real_lobby")
	await _finish()


func _finish() -> void:
	# Do not destroy the threaded loader while a transition is in flight.
	await create_timer(0.2).timeout
	var transition := root.get_node_or_null("SceneTransition")
	if transition != null:
		await _wait_for(func(): return not bool(transition.call("is_busy")), 15.0)
	if session != null and is_instance_valid(session):
		session.close()
	await create_timer(0.2).timeout
	var errors := capture.error_count()
	_check(errors == 0, "no_captured_engine_errors", capture.first_error_code())
	print("=== LAN GAME E2E %s: %d passed, %d failed, %d engine errors ===" % [role, passed, failed, errors])
	if errors > 0:
		print(capture.report())
	capture.uninstall()
	quit(1 if failed > 0 else 0)
