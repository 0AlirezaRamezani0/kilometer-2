extends SceneTree

## Drive-feel probe — measures what a player actually feels, per car, headless.
##
##   godot --headless --path . --script res://qa/drive_feel_probe.gd -- --all
##   godot --headless --path . --script res://qa/drive_feel_probe.gd -- --veh=sport_pride
##
## Per car it reports: 0-100 km/h time, 0-60 m/s, top speed after 20 s of full throttle,
## 100-0 km/h braking distance, how far the car pulls sideways with a fixed steering
## input (steering linearity) and whether it rolls over in a 60 km/h lane change.
## Output: reports/drive_feel.json + stdout table.

const CATALOG := preload("res://scripts/vehicle/vehicle_catalog.gd")
const LOG_CAPTURE := preload("res://qa/support/k2_log_capture.gd")

const FLOOR_Y := -1.0
var _report: Dictionary = {}
var _capture: RefCounted = null


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var target := ""
	var all := false
	for a in args:
		if a.begins_with("--veh="):
			target = a.substr(6)
		elif a == "--all":
			all = true
	_capture = LOG_CAPTURE.new()
	_capture.install()
	var ids: Array = []
	if all:
		for i in range(CATALOG.get_count()):
			ids.append(CATALOG.get_entry(i)["id"])
	elif target != "":
		ids.append(target)
	else:
		ids.append("sport_pride")
	print("== DRIVE FEEL PROBE: %d car(s)" % ids.size())
	for vid in ids:
		await _probe_car(vid)
	_report["engine_log"] = _capture.to_dict()
	_report["engine_errors"] = _capture.error_count()
	_capture.uninstall()
	var f := FileAccess.open("res://reports/drive_feel.json", FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(_report, "  "))
		f.close()
	print("== ENGINE: errors=%d" % _capture.error_count())
	print("== json -> reports/drive_feel.json")
	quit(0)


func _floor() -> void:
	var sb := StaticBody3D.new()
	sb.name = "ProbeFloor"
	sb.position = Vector3(0, FLOOR_Y, 0)
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(2000, 2, 2000)
	cs.shape = sh
	sb.add_child(cs)
	root.add_child(sb)


func _spawn(vid: String) -> Node3D:
	var idx := CATALOG.find_index_by_id(vid)
	if idx < 0:
		return null
	var entry: Dictionary = CATALOG.get_entry(idx)
	var path: String = entry.get("vehicle_scene", "")
	if path == "" or not ResourceLoader.exists(path):
		return null
	var ps := load(path) as PackedScene
	if ps == null:
		return null
	var car := ps.instantiate() as Node3D
	root.add_child(car)
	car.set("read_desktop_input", false)
	return car


func _steps(n: int) -> void:
	for _i in range(n):
		await physics_frame


func _reset(car: Node3D, z: float) -> void:
	car.set("linear_velocity", Vector3.ZERO)
	car.set("angular_velocity", Vector3.ZERO)
	var tf: Transform3D = car.global_transform
	tf.origin = Vector3(0, 0.02, z)
	tf.basis = Basis.IDENTITY
	car.global_transform = tf
	if car.has_method("reset_vehicle"):
		car.call("reset_vehicle")


func _probe_car(vid: String) -> void:
	if root.get_node_or_null("ProbeFloor") == null:
		_floor()
	print("== %s ==" % vid)
	var car := _spawn(vid)
	if car == null:
		print("   [SKIP] scene not found")
		return
	await _steps(30)
	var data := {"id": vid}
	data["mass"] = car.get("mass")
	data["engine_force_n"] = car.get("max_engine_force_n")
	data["top_speed_kmh"] = car.get("max_forward_speed_kmh")

	# ---- acceleration: full throttle, flat ground
	await _reset(car, 0.0)
	await _steps(10)
	var t := 0.0
	var t_100 := -1.0
	var t_60 := -1.0  # 60 m/s is never reached; 0-60 km/h for feel
	var t_60k := -1.0
	var samples: Array[float] = []
	for i in range(1400):  # 23.3 s at 60 Hz
		car.call("set_control_inputs", 1.0, 0.0, 0.0, false)
		await physics_frame
		t += 1.0 / 60.0
		var kmh: float = car.get("current_speed_kmh")
		if kmh >= 60.0 and t_60k < 0.0:
			t_60k = t
		if kmh >= 100.0 and t_100 < 0.0:
			t_100 = t
		if i % 60 == 0:
			samples.append(snappedf(kmh, 0.1))
		if t > 6.0 and t_100 > 0.0 and t_60k > 0.0:
			break
	data["t_0_60_kmh_s"] = snappedf(t_60k, 0.01)
	data["t_0_100_kmh_s"] = snappedf(t_100, 0.01)
	data["speed_curve_kmh"] = samples

	# ---- top speed: 20 s of full throttle
	await _reset(car, 400.0)
	await _steps(10)
	for _i in range(1200):
		car.call("set_control_inputs", 1.0, 0.0, 0.0, false)
		await physics_frame
	var v: Vector3 = car.get("linear_velocity")
	data["vmax_20s_kmh"] = snappedf(absf(v.z) * 3.6, 0.1)

	# ---- braking 100 -> 0 with an artificial start speed
	await _reset(car, 800.0)
	await _steps(10)
	for _i in range(1200):
		car.call("set_control_inputs", 1.0, 0.0, 0.0, false)
		await physics_frame
	var z_start: float = car.global_position.z
	var brake_kmh: float = absf((car.get("linear_velocity") as Vector3).z) * 3.6
	var stopped := false
	var z_stop := z_start
	for _i in range(900):
		car.call("set_control_inputs", 0.0, 1.0, 0.0, false)
		await physics_frame
		if absf((car.get("linear_velocity") as Vector3).z) < 0.4:
			stopped = true
			z_stop = car.global_position.z
			break
	data["brake_from_kmh"] = snappedf(brake_kmh, 0.1)
	data["brake_distance_m"] = snappedf(z_stop - z_start, 0.01) if stopped else -1.0

	# ---- steering linearity + rollover at 60 km/h
	await _reset(car, 1600.0)
	await _steps(10)
	for _i in range(700):
		car.call("set_control_inputs", 1.0 if absf((car.get("linear_velocity") as Vector3).z) * 3.6 < 60.0 else 0.2, 0.0, 0.0, false)
		await physics_frame
	var x0: float = car.global_position.x
	var yaw0: float = car.rotation.y
	for _i in range(120):
		car.call("set_control_inputs", 0.25, 0.0, 1.0, false)
		await physics_frame
	var lateral: float = car.global_position.x - x0
	data["lateral_2s_full_right_m"] = snappedf(lateral, 0.01)
	data["yaw_change_rad"] = snappedf(car.rotation.y - yaw0, 0.001)
	data["up_dot_world_up"] = snappedf((car.global_transform.basis.y.normalized()).dot(Vector3.UP), 0.001)

	# ---- suspension: rest height and pitch under braking
	await _reset(car, 2400.0)
	# rest = settled ride height (velocity gate, same protocol as rig audit;
	# a fixed 60-frame sample catches the suspension mid-bounce on soft setups)
	for _i in range(360):
		await physics_frame
		# min 2.5 s: velocity also passes zero at each bounce turnaround,
		# so accept the gate only after the initial oscillation had time to decay
		if _i < 150:
			continue
		var lv: Vector3 = car.get("linear_velocity") as Vector3
		var av: Vector3 = car.get("angular_velocity") as Vector3
		if lv.length() < 0.01 and av.length() < 0.02:
			break
	data["rest_height_m"] = snappedf(car.global_position.y, 0.0001)
	_report[vid] = data
	print("   0-60 %.2fs  0-100 %.2fs  vmax %.1f km/h  brake(%.0f km/h) %.1f m  lateral %.2f m  up·up %.3f  rest y %.3f"
		% [data["t_0_60_kmh_s"], data["t_0_100_kmh_s"], data["vmax_20s_kmh"], data["brake_from_kmh"],
		data["brake_distance_m"], data["lateral_2s_full_right_m"], data["up_dot_world_up"], data["rest_height_m"]])
	car.queue_free()
	await process_frame
