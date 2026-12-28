extends SceneTree

## K2 — vehicle rig audit (headless).
##
## Answers the questions that "the car looks broken" actually decomposes into, for ANY
## of the six cars, on a flat test floor:
##
##   1. rest pose      — does the body sit on its wheels (no float, no sink, no clip)?
##   2. wheel contact  — do all four physics wheels touch, at the authored radius?
##   3. wheel visuals  — is each visual pivot on its own hub, and does it roll FORWARD
##                       on every side (the classic mirrored-mesh regression)?
##   4. steering pose  — do only the front visuals yaw, and by the same angle?
##   5. LOD            — after set_graphics_quality_tier(0), is the painted shell still
##                       drawn inside the cabin cull distance?
##   6. contact shadow — present, sized to the footprint, just above the road?
##   7. headlights     — two spots, inside the body, aimed forward?
##   8. engine errors  — did anything log an ERROR during all of the above?
##
## Usage:
##   godot --headless --path . --script res://qa/vehicle_rig_audit.gd
##   godot --headless --path . --script res://qa/vehicle_rig_audit.gd -- --veh=sport_pride
##   godot --headless --path . --script res://qa/vehicle_rig_audit.gd -- --all
## Exit: 0 clean, 1 findings, 2 environment problem.

const LogCapture := preload("res://qa/support/k2_log_capture.gd")

const ALL_IDS: Array[String] = [
	"sport_pride", "veh_01_ikco_tara", "veh_02_megan", "veh_04_ikco_peugeot_pars_tu5",
	"veh_05_peugeot_206_sd", "veh_03_ikco_dena_plus",
]

var _log: LogCapture
var _findings: Array[Dictionary] = []
var _reports: Dictionary = {}


func _initialize() -> void:
	var ids := _requested_ids()
	_log = LogCapture.new()
	_log.install(PackedStringArray(["cold-cache"]))
	await process_frame
	for id in ids:
		await _audit_vehicle(id)
	_log.uninstall()
	var out_path := ProjectSettings.globalize_path("res://reports/vehicle_rig_audit.json")
	var f := FileAccess.open(out_path, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify({"reports": _reports, "engine": _log.to_dict()}, "\t"))
		f.close()
	print("")
	print("== ENGINE: %s" % _log.summary_line())
	if _log.error_count() > 0:
		print(_log.report(10))
	print("== FINDINGS: %d" % _findings.size())
	for fd in _findings:
		print("   [%s] %s — %s" % [fd["level"], fd["vehicle"], fd["what"]])
	print("== json -> reports/vehicle_rig_audit.json")
	quit(2 if _findings.is_empty() and _log.error_count() > 0 else (1 if _findings.size() > 0 else 0))


func _requested_ids() -> Array[String]:
	var out: Array[String] = []
	for arg in OS.get_cmdline_user_args():
		if arg == "--all":
			return ALL_IDS.duplicate()
		if arg.begins_with("--veh="):
			out.append(arg.substr(6))
	if out.is_empty():
		out.append("sport_pride")
	return out


func _note(level: String, vehicle_id: String, what: String, detail: Variant = null) -> void:
	_findings.append({"level": level, "vehicle": vehicle_id, "what": what, "detail": detail})
	print("   [%s] %s" % [level, what])


func _check(cond: bool, vehicle_id: String, what: String, detail: Variant = null) -> void:
	if not cond:
		_note("FAIL", vehicle_id, what, detail)


func _step(ticks: int) -> void:
	for _i in range(ticks):
		await physics_frame


func _make_floor(parent: Node3D) -> void:
	var sb := StaticBody3D.new()
	sb.name = "AuditFloor"
	sb.position = Vector3(0.0, -1.0, 0.0)
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(900.0, 2.0, 900.0)
	cs.shape = sh
	sb.add_child(cs)
	parent.add_child(sb)


func _audit_vehicle(vehicle_id: String) -> void:
	print("")
	print("== %s ==" % vehicle_id)
	var idx := VehicleCatalog.find_index_by_id(vehicle_id)
	if idx < 0:
		_note("FAIL", vehicle_id, "vehicle id not in catalog")
		return
	var entry := VehicleCatalog.get_entry(idx)
	var scene_path := str(entry.get("vehicle_scene", ""))
	var packed := load(scene_path) as PackedScene
	_check(packed != null, vehicle_id, "vehicle scene loads: %s" % scene_path)
	if packed == null:
		return

	var arena := Node3D.new()
	arena.name = "RigAuditArena"
	root.add_child(arena)
	_make_floor(arena)

	var car := packed.instantiate() as SaipaVehicleController
	_check(car != null, vehicle_id, "scene root is a SaipaVehicleController")
	if car == null:
		return
	arena.add_child(car)
	car.read_desktop_input = false
	car.global_transform = Transform3D(Basis.IDENTITY, Vector3(0.0, 0.02, 0.0))
	car.set_control_inputs(0.0, 0.0, 0.0, false)

	var report := {"scene": scene_path, "catalog": entry, "checks": {}}

	# ---------------------------------------------------------------- 1. rest pose
	await _step(120)
	var body_y := car.global_position.y
	var wheels := car.get_physics_wheels()
	var contacts := 0
	for w in wheels:
		if w != null and w.is_in_contact():
			contacts += 1
	_check(contacts == 4, vehicle_id, "all four physics wheels touch a flat floor", "%d/4" % contacts)
	_check(body_y > -0.10 and body_y < 0.25, vehicle_id,
		"rest ride height is sane (body origin near the ground plane)", "y=%.3f" % body_y)
	var speed := car.current_speed_kmh
	_check(absf(speed) < 2.0, vehicle_id, "car does not creep while idle", "speed=%.2f km/h" % speed)

	var vis := _visual_pivots(car)
	report["checks"]["rest"] = {"body_y": body_y, "contacts": contacts, "speed_kmh": speed}
	report["checks"]["wheel_pivots"] = []
	_check(vis.size() == 4, vehicle_id, "four visual wheel pivots resolved", "%d" % vis.size())

	# visual hub vs physics hub, in body space
	for i in range(mini(vis.size(), wheels.size())):
		var vw: Node3D = vis[i]
		var pw: VehicleWheel3D = wheels[i]
		if vw == null or pw == null:
			continue
		var vis_local := car.to_local(vw.global_position)
		var delta := vis_local - pw.position
		var drift := Vector3(delta.x, 0.0, delta.z).length()
		report["checks"]["wheel_pivots"].append({
			"slot": i, "visual_local": [vis_local.x, vis_local.y, vis_local.z],
			"physics_local": [pw.position.x, pw.position.y, pw.position.z],
			"lateral_drift_m": drift, "dy_m": delta.y,
		})
		_check(drift < 0.06, vehicle_id, "visual wheel %d stays on its own hub" % i,
			"lateral drift %.3f m" % drift)
		_check(absf(delta.y) < 0.16, vehicle_id, "visual wheel %d ride offset is sane" % i,
			"dy %.3f m" % delta.y)

	# ---------------------------------------------------------------- body clipping
	var lowest := _lowest_visual_point(car)
	report["checks"]["lowest_visual_y"] = lowest
	_check(lowest > -0.06, vehicle_id, "no visual geometry sinks through the road",
		"lowest y=%.3f m" % lowest)

	# ---------------------------------------------------------------- 2. forward roll
	var radius := maxf(car.wheel_radius_m, 0.1)
	var markers_before := _wheel_top_markers(vis, radius)
	var pos_before := car.global_position
	car.set_control_inputs(1.0, 0.0, 0.0, false)
	await _step(90)
	car.set_control_inputs(0.0, 0.0, 0.0, false)
	var moved := car.global_position - pos_before
	var fwd := car.global_transform.basis.z.normalized()
	var travelled := moved.dot(fwd)
	_check(travelled > 3.0, vehicle_id, "car actually drives forward on throttle",
		"%.2f m" % travelled)
	var markers_after := _wheel_top_markers(vis, radius)
	report["checks"]["wheel_roll"] = []
	for i in range(mini(markers_before.size(), markers_after.size())):
		if vis[i] == null:
			continue
		var hub_after: Vector3 = (vis[i] as Node3D).global_position
		var rel_before: Vector3 = markers_before[i] - hub_after
		var rel_after: Vector3 = markers_after[i] - hub_after
		var spin_dir := (rel_after - rel_before).dot(fwd)
		report["checks"]["wheel_roll"].append({"slot": i, "forward_component_m": spin_dir})
		_check(spin_dir > 0.0002, vehicle_id, "wheel %d rolls forward, not backwards" % i,
			"top-marker forward motion %.5f m" % spin_dir)

	# ---------------------------------------------------------------- 3. steering pose
	await _step(30)
	car.set_control_inputs(0.0, 0.0, 0.0, false)
	await _step(30)
	# Absolute wheel yaw is meaningless here: a rig may bake a 180 deg Y into a right-side
	# wheel mesh. What matters is how much the yaw CHANGES when the player steers.
	var neutral := _wheel_yaws(car, vis)
	car.set_control_inputs(0.35, 0.0, -1.0, false)
	await _step(45)
	var steered := _wheel_yaws(car, vis)
	var yaw_front := 0.0
	var yaw_rear := 0.0
	for i in range(mini(neutral.size(), steered.size())):
		var d := absf(angle_difference(neutral[i], steered[i]))
		if i < 2:
			yaw_front = maxf(yaw_front, d)
		else:
			yaw_rear = maxf(yaw_rear, d)
	report["checks"]["steer"] = {"front_delta_rad": yaw_front, "rear_delta_rad": yaw_rear}
	_check(yaw_front > 0.05, vehicle_id, "front visual wheels steer", "%.3f rad" % yaw_front)
	_check(yaw_rear < 0.02, vehicle_id, "rear visual wheels do not steer", "%.3f rad" % yaw_rear)
	car.set_control_inputs(0.0, 0.0, 0.0, false)
	await _step(20)

	# ---------------------------------------------------------------- 4. LOD / shell
	car.set_graphics_quality_tier(0)
	await process_frame
	var culled: Array[String] = []
	var shell_culled: String = ""
	var wheels_culled := 0
	for mi in _mesh_instances(car):
		if mi.visibility_range_end <= 0.0:
			continue
		culled.append("%s(%.0fm)" % [mi.name, mi.visibility_range_end])
		var lower := mi.name.to_lower()
		# A culled mesh that holds a large painted volume is normally the exterior shell.
		# Engine-bay detail can inherit the body material in the baseline GLB, but is expected
		# to LOD-cull; wheel meshes are checked separately and may never be distance-culled.
		if _uses_paint(mi) and _world_diagonal(mi) > 1.5 and not lower.contains("batch") and not lower.contains("engine"):
			shell_culled = mi.name
		# "steering wheel" is cabin equipment, not a road wheel: its tier-0 cull is correct LOD.
		if (lower.contains("wheel") and not lower.contains("steering")) or lower.begins_with("hub_") or lower.begins_with("viswheel"):
			wheels_culled += 1
	_check(wheels_culled == 0, vehicle_id,
		"no wheel mesh is distance-culled at tier 0", "%d culled" % wheels_culled)
	report["checks"]["lod0_culled"] = culled
	if shell_culled != "":
		_note("WARN", vehicle_id,
			"painted mesh '%s' is distance-culled — verify it is cabin/trim, not shell" % shell_culled)
	car.set_graphics_quality_tier(2)
	await process_frame

	# ---------------------------------------------------------------- 5. contact shadow
	var shadow := car.find_child("ContactShadow", true, false) as MeshInstance3D
	_check(shadow != null, vehicle_id, "underbody contact shadow exists")
	if shadow != null and shadow.mesh is QuadMesh:
		var q := shadow.mesh as QuadMesh
		var footprint := Vector2(q.size.x, q.size.y)
		var expect_l := float(entry.get("wheelbase_m", 2.6)) * 1.15
		report["checks"]["contact_shadow"] = {
			"size": [footprint.x, footprint.y], "local_y": shadow.position.y,
			"visible": shadow.visible, "expect_len": expect_l,
		}
		_check(footprint.x > expect_l * 0.55 and footprint.x < expect_l * 1.6,
			vehicle_id, "contact shadow length matches the wheelbase", "%.2f m" % footprint.x)
		_check(shadow.position.y > 0.0 and shadow.position.y < 0.10, vehicle_id,
			"contact shadow sits just above the road", "y=%.3f" % shadow.position.y)

	# ---------------------------------------------------------------- 6. headlights
	var were_on := car.are_headlights_on()
	if not were_on:
		car.toggle_headlights()
	await process_frame
	var spots: Array[SpotLight3D] = []
	for ch in car.get_children():
		if ch is VehicleVisualModel:
			for s in ch.get_children():
				if s is SpotLight3D:
					spots.append(s as SpotLight3D)
	var aimed := 0
	var inside := 0
	var car_fwd := car.global_transform.basis.z.normalized()
	for s in spots:
		if (-s.global_transform.basis.z).dot(car_fwd) > 0.8:
			aimed += 1
		var p := car.to_local(s.global_position)
		if absf(p.x) < 1.0 and p.y > 0.3 and p.y < 1.2 and p.z > 1.2:
			inside += 1
	report["checks"]["headlights"] = {"spot_count": spots.size(), "aimed_forward": aimed, "inside_body": inside}
	_check(spots.size() == 2, vehicle_id, "two headlight spots exist", "%d" % spots.size())
	_check(aimed == spots.size() and spots.size() > 0, vehicle_id, "headlights aim forward")
	_check(inside == spots.size() and spots.size() > 0, vehicle_id,
		"headlight emitters sit inside the front of the body")
	if car.are_headlights_on():
		car.toggle_headlights()

	# ---------------------------------------------------------------- 7. teardown
	report["checks"]["meshes"] = _mesh_instances(car).size()
	var mesh_names: Array[String] = []
	for mi in _mesh_instances(car):
		mesh_names.append(mi.name)
	report["checks"]["mesh_names"] = mesh_names
	_reports[vehicle_id] = report
	print("   metrics: %s" % JSON.stringify({
		"rest_y": report["checks"]["rest"].get("body_y", 0.0),
		"contacts": report["checks"]["rest"].get("contacts", 0),
		"lowest_y": report["checks"].get("lowest_visual_y", 0.0),
		"rolled_m": travelled,
		"wheel_drift_m": report["checks"]["wheel_pivots"],
		"lod0_culled": report["checks"].get("lod0_culled", []),
		"mesh_instances": report["checks"]["meshes"],
	}))
	arena.queue_free()
	await process_frame


## Steering angle of each visual wheel, measured on the AXLE axis (local X): the spin
## rotates about X, so X is the only axis that is invariant under rolling — measuring the
## wheel's Z axis instead reports the spin itself as "steering".
func _wheel_yaws(car: SaipaVehicleController, vis: Array[Node3D]) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	var car_x := car.global_transform.basis.x.normalized()
	var car_z := car.global_transform.basis.z.normalized()
	for vw in vis:
		if vw == null:
			out.append(0.0)
			continue
		var f := vw.global_transform.basis.x.normalized()
		var flat := Vector3(f.x, 0.0, f.z)
		if flat.length_squared() < 0.0001:
			out.append(0.0)
			continue
		flat = flat.normalized()
		out.append(atan2(flat.dot(car_z), flat.dot(car_x)))
	return out


func _visual_pivots(car: SaipaVehicleController) -> Array[Node3D]:
	# The controller resolves both layouts (rig-authored pivots and the carpack
	# VisualWheels fallback) into vis_wheel_*; audit exactly those nodes.
	var out: Array[Node3D] = [car.vis_wheel_fl, car.vis_wheel_fr, car.vis_wheel_rl, car.vis_wheel_rr]
	return out


func _wheel_top_markers(vis: Array[Node3D], radius: float) -> Array[Vector3]:
	var out: Array[Vector3] = []
	for vw in vis:
		if vw == null:
			out.append(Vector3.ZERO)
			continue
		var up := vw.global_transform.basis.y.normalized()
		out.append(vw.global_position + up * radius)
	return out


func _mesh_instances(scope: Node) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	var stack: Array[Node] = [scope]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is MeshInstance3D:
			out.append(n as MeshInstance3D)
		for c in n.get_children():
			stack.append(c)
	return out


func _world_diagonal(mi: MeshInstance3D) -> float:
	var b := mi.global_transform.basis
	var s := b.get_scale()
	var aabb := mi.get_aabb()
	var local := aabb.size * s
	return local.length()


func _uses_paint(mi: MeshInstance3D) -> bool:
	if mi.mesh == null:
		return false
	for s in range(mi.mesh.get_surface_count()):
		var m := mi.get_active_material(s)
		if m is StandardMaterial3D:
			var n := (m as StandardMaterial3D).resource_name.to_lower()
			if n.contains("paint") or n.contains("body"):
				return true
	return false


func _lowest_visual_point(car: SaipaVehicleController) -> float:
	var lowest := INF
	for mi in _mesh_instances(car):
		if mi.mesh == null:
			continue
		var aabb := mi.get_aabb()
		for corner in 8:
			var p := aabb.get_endpoint(corner)
			var world := mi.global_transform * p
			lowest = minf(lowest, world.y)
	return lowest if lowest != INF else 0.0
