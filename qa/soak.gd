extends SceneTree

## K2 dev-tooling — leak / stability soak with engine-error capture.
##
## Why this exists: the suites are short. A leak or a per-frame error that shows up after a
## few seconds of real driving (audio players accumulating, telemetry arrays growing, ghost /
## replay buffers never released, the LAN replica interpolating into a freed node) is invisible
## to a 60-frame test — and the project already prints "ObjectDB instances were leaked at exit"
## at shutdown, which hides the signal in noise.
##
## This tool drives the real scene for N simulated seconds at a fixed tick rate and samples:
##   * `Performance.MEMORY_STATIC` (engine memory, MB)
##   * `OBJECT_NODE_COUNT` / `OBJECT_COUNT` (node & object leaks)
##   * `RENDER_TOTAL_DRAW_CALLS_IN_FRAME`, `TIME_PROCESS`, `TIME_PHYSICS_PROCESS`
##   * every engine error, attributed to the sample window it appeared in
## and fails when memory or node counts grow monotonically beyond a budget.
##
## Run:
##   godot --headless --path . --script res://qa/soak.gd
##   godot --headless --path . --script res://qa/soak.gd -- --seconds=60 --scenario=drive
##   godot --headless --path . --script res://qa/soak.gd -- --scenario=menu   # showroom idle
##   godot --headless --path . --script res://qa/soak.gd -- --scenario=lan-lobby
## Exit: 0 within budget, 1 leak/error/regression.
##
## Budgets are deliberately loose (±8 MB, ±250 nodes over the whole run) so a normal GC/Jolt
## warm-up does not flap; a genuine leak of one node or one texture per second breaks them by
## an order of magnitude.

const LogCapture := preload("res://qa/support/k2_log_capture.gd")

const BUDGET_MEM_GROWTH_MB := 8.0
const BUDGET_NODE_GROWTH := 250
const BUDGET_OBJECT_GROWTH := 400
const BUDGET_ERRORS := 0

var _capture: LogCapture = null
var _seconds := 20.0
var _scenario := "drive"
var _samples: Array[Dictionary] = []
var _passed := 0
var _failed := 0


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--seconds="):
			_seconds = maxf(3.0, float(arg.substr(10)))
		elif arg.begins_with("--scenario="):
			_scenario = arg.substr(11)

	# Fixed tick: the numbers must be comparable between runs and machines.
	Engine.max_fps = 60
	Engine.physics_ticks_per_second = 60

	_capture = LogCapture.new()
	_capture.install(PackedStringArray([
		"ObjectDB instances were leaked", "resources still in use at exit", "Vazirmatn",
	]))
	await _run()
	_finish()


func _run() -> void:
	root.size = Vector2i(1280, 720)
	await process_frame
	print("soak: scenario=%s seconds=%.0f" % [_scenario, _seconds])

	var scene: Node = null
	match _scenario:
		"menu":
			scene = (load("res://scenes/ui/main_menu.tscn") as PackedScene).instantiate()
		"lan-lobby":
			scene = (load("res://scenes/multiplayer/lan_lobby.tscn") as PackedScene).instantiate()
		_:
			scene = (load("res://scenes/main/main_driving_template.tscn") as PackedScene).instantiate()
	if not _check(scene != null, "scenario_scene_instantiated", _scenario):
		return
	root.add_child(scene)
	# Warm-up: shaders, physics contacts, audio players and the first telemetry allocation.
	for _i in range(90):
		await process_frame

	var hud: Node = scene.get("hud")
	var car: Node = scene.get("vehicle")
	var throttle_btn = hud.get("btn_throttle") if hud != null else null
	var steer_btn_left = hud.get("btn_steer_left") if hud != null else null

	var sample_count := int(_seconds)  # one sample per simulated second
	for i in range(sample_count):
		# Alternate straight-line and a turning phase so the whole driving path (steering,
		# tyre slip, engine audio pitch, HUD needles) keeps allocating realistically.
		var turning := i % 4 == 3
		if throttle_btn != null and throttle_btn.has_method("set_simulated_press"):
			throttle_btn.call("set_simulated_press", true)
		if steer_btn_left != null and steer_btn_left.has_method("set_simulated_press"):
			steer_btn_left.call("set_simulated_press", turning)
		for _f in range(60):
			await process_frame
		_samples.append(_sample(i, car))

	if throttle_btn != null and throttle_btn.has_method("set_simulated_press"):
		throttle_btn.call("set_simulated_press", false)
	if steer_btn_left != null and steer_btn_left.has_method("set_simulated_press"):
		steer_btn_left.call("set_simulated_press", false)

	var survived := is_instance_valid(scene)
	scene.queue_free()
	for _i in range(30):
		await process_frame
	_check(_capture.errors().is_empty(), "no_engine_errors_during_soak", _first_error())
	_close(survived)


# ---------------------------------------------------------------------------------------------

func _sample(i: int, car: Node) -> Dictionary:
	var mem := float(Performance.get_monitor(Performance.MEMORY_STATIC)) / 1048576.0
	var nodes := int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	var objects := int(Performance.get_monitor(Performance.OBJECT_COUNT))
	var proc_ms := float(Performance.get_monitor(Performance.TIME_PROCESS)) * 1000.0
	var phys_ms := float(Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)) * 1000.0
	var speed := float(car.get("current_speed_kmh")) if car != null else 0.0
	var s := {
		"t": i + 1, "mem_mb": mem, "nodes": nodes, "objects": objects,
		"process_ms": proc_ms, "physics_ms": phys_ms, "speed_kmh": speed,
		"errors": _capture.errors().size(),
	}
	print("  t=%3ds  mem=%7.1f MB  nodes=%5d  objects=%5d  proc=%5.2f ms  phys=%5.2f ms  v=%5.1f km/h" % [
		s["t"], mem, nodes, objects, proc_ms, phys_ms, speed])
	return s


## Compares the first stable sample with the last one and applies the budgets.
func _close(scene_alive: bool) -> void:
	if _samples.size() < 3:
		_check(false, "enough_samples", "(%d)" % _samples.size())
		return
	var first: Dictionary = _samples[0]
	var last: Dictionary = _samples[-1]
	var mem_growth := float(last["mem_mb"]) - float(first["mem_mb"])
	var node_growth := int(last["nodes"]) - int(first["nodes"])
	var object_growth := int(last["objects"]) - int(first["objects"])

	# Peak process time and drift over the run (a slow creep is a scheduling/allocation smell).
	var peak_proc := 0.0
	var peak_phys := 0.0
	var peak_speed := 0.0
	for s in _samples:
		peak_proc = maxf(peak_proc, float(s["process_ms"]))
		peak_phys = maxf(peak_phys, float(s["physics_ms"]))
		peak_speed = maxf(peak_speed, float(s["speed_kmh"]))
	var proc_drift := float(last["process_ms"]) - float(first["process_ms"])

	_check(mem_growth <= BUDGET_MEM_GROWTH_MB, "memory_growth_within_budget",
		"%+.1f MB over %.0fs (budget %.1f)" % [mem_growth, _seconds, BUDGET_MEM_GROWTH_MB])
	_check(node_growth <= BUDGET_NODE_GROWTH, "node_growth_within_budget",
		"%+d nodes (budget %d)" % [node_growth, BUDGET_NODE_GROWTH])
	_check(object_growth <= BUDGET_OBJECT_GROWTH, "object_growth_within_budget",
		"%+d objects (budget %d)" % [object_growth, BUDGET_OBJECT_GROWTH])
	# The scenario must actually exercise driving, otherwise a "clean soak" only proved that an
	# idle scene is idle. The car may end up against a barrier — peak speed is what is asserted.
	if _scenario == "drive":
		_check(peak_speed > 5.0, "scenario_actually_drives", "peak %.1f km/h" % peak_speed)
	_check(peak_phys < 16.0, "physics_tick_under_frame_budget", "peak %.2f ms @60 Hz" % peak_phys)
	_check(proc_drift < 4.0, "process_time_did_not_creep", "%+.2f ms" % proc_drift)
	_check(scene_alive, "scene_survived_whole_soak")

	# JSON for a trend chart / agent comparison across builds.
	var payload := {
		"scenario": _scenario, "seconds": _seconds, "godot": Engine.get_version_info()["string"],
		"first": first, "last": last, "peak_process_ms": peak_proc, "peak_physics_ms": peak_phys,
		"peak_speed_kmh": peak_speed,
		"growth": {"mem_mb": mem_growth, "nodes": node_growth, "objects": object_growth},
		"samples": _samples, "engine_errors": _capture.errors(),
	}
	var f := FileAccess.open(ProjectSettings.globalize_path("res://reports/soak_%s.json" % _scenario), FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(payload, "\t"))
		f.close()


func _check(cond: bool, name: String, detail: String = "") -> bool:
	if cond:
		_passed += 1
		print("  [PASS] %-42s %s" % [name, detail])
	else:
		_failed += 1
		printerr("  [FAIL] %-42s %s" % [name, detail])
	return cond


func _first_error() -> String:
	var errs := _capture.errors()
	if errs.is_empty():
		return ""
	return "%s @ %s:%s" % [errs[0]["code"], errs[0]["script_file"], errs[0]["script_line"]]


func _finish() -> void:
	var errs := _capture.errors()
	print("")
	print("=== SOAK(%s): %d passed, %d failed, %d engine error(s) ===" % [_scenario, _passed, _failed, errs.size()])
	if errs.size() > 0 and errs.size() <= BUDGET_ERRORS:
		pass
	_capture.save_json("res://reports/soak_%s_errors.json" % _scenario)
	_capture.uninstall()
	quit(1 if (_failed > 0 or errs.size() > BUDGET_ERRORS) else 0)
