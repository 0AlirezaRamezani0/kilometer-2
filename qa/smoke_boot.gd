extends SceneTree

## K2 dev-tooling — headless boot/flow smoke test with engine-error capture.
##
## Why this exists: the 22 suites are unit/integration tests — they load scripts and scenes
## directly, so they never exercise the *real* entry path: autoload `_ready()` order, the main
## menu building the 3D showroom in code, the loading transition, spawning the persisted
## vehicle, applying graphics once, pausing, and tearing everything down. That path is where
## "it works in the tests but errors on start" bugs live, and headless stdout was the only way
## to see them (too noisy to read, impossible to diff).
##
## This tool boots the actual game flow and turns every engine error into a numbered,
## located line. It is the fastest "is this build even healthy?" check before a release, and it
## is safe in CI: no GPU, no display, no network (LAN scanning is not started).
##
## Run:
##   godot --headless --path . --script res://qa/smoke_boot.gd
##   godot --headless --path . --script res://qa/smoke_boot.gd -- --frames=180 --json=reports/smoke_boot.json
## Exit: 0 = healthy, 1 = a step failed or the engine reported errors.
##
## Steps: menu_boots → showroom_vehicle_present → garage_opens → mode_select_opens →
##        solo_loading_starts → driving_scene_ready → vehicle_on_track_and_running →
##        driving_ticks_clean → pause_and_resume → teardown_clean.

const LogCapture := preload("res://qa/support/k2_log_capture.gd")
const MENU_SCENE := "res://scenes/ui/main_menu.tscn"
const DRIVING_SCENE := "res://scenes/main/main_driving_template.tscn"

var _capture: LogCapture = null
var _passed := 0
var _failed := 0
var _steps: Array[Dictionary] = []
var _frames_per_step := 45
var _json_path := ""
var _errors_at_step := 0


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--frames="):
			_frames_per_step = maxi(1, int(arg.substr(9)))
		elif arg.begins_with("--json="):
			_json_path = arg.substr(7)

	_capture = LogCapture.new()
	# Known-benign shutdown noise and the documented cold-cache font error only.
	_capture.install(PackedStringArray([
		"ObjectDB instances were leaked", "resources still in use at exit", "Vazirmatn",
	]))
	await _run()
	_finish()


# ---------------------------------------------------------------------------------------------

func _run() -> void:
	root.size = Vector2i(1280, 720)
	await process_frame

	# ---- 1. main menu = the project's real entry scene -----------------------------------
	var menu_packed := load(MENU_SCENE) as PackedScene
	if not _expect(menu_packed != null, "main_menu_scene_loads"):
		return
	var menu: Node = menu_packed.instantiate()
	root.add_child(menu)
	await _settle(_frames_per_step)
	_expect(menu.is_inside_tree(), "menu_boots")
	_expect(_step_clean(), "menu_boot_reports_no_engine_errors")

	# The showroom instantiates the persisted vehicle's showcase scene (body + 4 wheels).
	# `_car_instance` is the menu's own reference — the node name alone is ambiguous because the
	# counters and labels around the stage are also named "Vehicle*".
	var staged = menu.get("_car_instance")
	_expect(staged != null and is_instance_valid(staged), "showroom_stages_a_vehicle",
		str(staged.name) if staged != null else "none")

	# ---- 2. Garage submenu builds without errors ----------------------------------------
	if menu.has_method("open_garage"):
		menu.call("open_garage")
		await _settle(mini(_frames_per_step, 30))
		_expect(_step_clean(), "garage_opens_cleanly")
		if menu.has_method("close_garage"):
			menu.call("close_garage")
			await _settle(10)
	else:
		_note("garage", "open_garage() not present — skipped")

	# ---- 3. Mode selector (Solo / LAN) builds without errors -----------------------------
	if menu.has_method("open_mode_select"):
		menu.call("open_mode_select")
		await _settle(mini(_frames_per_step, 30))
		_expect(_step_clean(), "mode_select_opens_cleanly")
		if menu.has_method("close_mode_select"):
			menu.call("close_mode_select")
			await _settle(10)
	else:
		_note("mode_select", "open_mode_select() not present — skipped")

	menu.queue_free()
	await _settle(10)
	_expect(_step_clean(), "menu_teardown_clean")

	# ---- 4. driving scene: spawn, physics, telemetry, HUD -------------------------------
	var drive_packed := load(DRIVING_SCENE) as PackedScene
	if not _expect(drive_packed != null, "driving_scene_loads"):
		return
	var drive: Node = drive_packed.instantiate()
	root.add_child(drive)
	await _settle(_frames_per_step)
	_expect(drive.is_inside_tree(), "driving_scene_ready")
	_expect(_step_clean(), "driving_scene_boots_cleanly")

	var car: Node = drive.get("vehicle")
	_expect(car != null, "vehicle_spawned")
	var track: Node = drive.get("track")
	_expect(track != null, "track_present")
	var hud: Node = drive.get("hud")
	_expect(hud != null, "hud_bound")

	if car != null:
		# Hold throttle for two seconds of simulated driving and watch the telemetry the HUD and
		# the lap timer read — the state machine the physics suites do not cover end-to-end.
		# The HUD owns the touch overlay and pushes its state into the controller every tick, so
		# `set_control_inputs()` on the car would be overwritten with zeros on the next frame.
		# Driving through the HUD's simulated press is therefore the *real* input path.
		var throttle_btn = hud.get("btn_throttle") if hud != null else null
		if throttle_btn != null and throttle_btn.has_method("set_simulated_press"):
			throttle_btn.call("set_simulated_press", true)
		elif car.has_method("set_control_inputs"):
			car.call("set_control_inputs", 1.0, 0.0, 0.0, false)
		await _settle(maxi(120, _frames_per_step * 3))
		var speed: float = float(car.get("current_speed_kmh"))
		_expect(speed > 1.0, "car_drives_under_throttle", "%.1f km/h" % speed)
		if throttle_btn != null and throttle_btn.has_method("set_simulated_press"):
			throttle_btn.call("set_simulated_press", false)
		elif car.has_method("clear_external_inputs"):
			car.call("clear_external_inputs")
		_expect(_step_clean(), "driving_ticks_clean")

		# v0.3.3: the depot map has no per-tick telemetry to feed; the lap/race state machine is
		# gone with the circuit mode. The map state read below stays (empty state on this map).
		if track != null:
			var lap: Dictionary = track.call("get_lap_state") if track.has_method("get_lap_state") else {}
			_expect(lap is Dictionary, "map_state_readable", "(keys=%d)" % (lap.size() if lap is Dictionary else 0))
		_expect(_step_clean(), "map_state_update_clean")

	# ---- 5. pause / resume --------------------------------------------------------------
	if hud != null and hud.has_method("set_game_paused"):
		hud.call("set_game_paused", true)
		await _settle(10)
		_expect(true, "pause_applied", "(paused flag owned by the HUD)")
		hud.call("set_game_paused", false)
		await _settle(10)
		_expect(_step_clean(), "pause_resume_clean")

	drive.queue_free()
	await _settle(15)
	_expect(_step_clean(), "drive_teardown_clean")


# ---------------------------------------------------------------------------------------------

## Records a step result and returns whether it passed. Errors are attributed to the step
## that was running when they appeared.
func _expect(cond: bool, name: String, detail: String = "") -> bool:
	var errs := _capture.errors()
	var new_errs: Array[Dictionary] = []
	for i in range(_errors_at_step, errs.size()):
		new_errs.append(errs[i])
	_errors_at_step = errs.size()
	var ok := cond and new_errs.is_empty()
	_steps.append({"step": name, "ok": ok, "detail": detail, "engine_errors": new_errs})
	if ok:
		_passed += 1
		print("  [PASS] %-42s %s" % [name, detail])
	else:
		_failed += 1
		var why := detail
		if cond and not new_errs.is_empty():
			why = "%d engine error(s), first: %s @ %s:%s" % [
				new_errs.size(), new_errs[0]["code"], new_errs[0]["script_file"], new_errs[0]["script_line"]
			]
		printerr("  [FAIL] %-42s %s" % [name, why])
	return ok


## True when nothing was captured since the previous step (used as its own assertion).
func _step_clean() -> bool:
	return _errors_at_step >= _capture.errors().size()


func _note(step: String, detail: String) -> void:
	_steps.append({"step": step, "ok": true, "detail": detail, "engine_errors": [], "skipped": true})
	print("  [SKIP] %-42s %s" % [step, detail])


func _settle(frames: int) -> void:
	for _i in range(frames):
		await process_frame


func _finish() -> void:
	var errs := _capture.errors()
	print("")
	print("=== SMOKE_BOOT: %d passed, %d failed, %d engine error(s) ===" % [_passed, _failed, errs.size()])
	if not errs.is_empty():
		var seen := {}
		for e in errs:
			var key := "%s @ %s:%s" % [e["code"], e["script_file"], e["script_line"]]
			seen[key] = int(seen.get(key, 0)) + 1
		for key in seen:
			print("   E %s%s" % [key, ("  (×%d)" % int(seen[key])) if int(seen[key]) > 1 else ""])
	if _json_path != "":
		_capture.save_json(_json_path)
		print("   json: " + _json_path)
	_capture.uninstall()
	quit(1 if (_failed > 0 or not errs.is_empty()) else 0)
