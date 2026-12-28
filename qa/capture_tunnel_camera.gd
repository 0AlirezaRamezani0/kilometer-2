extends SceneTree

## Phase 7 visual evidence (§16: screenshot paths): one run through the
## b2 underpass at high entry speed, frames at approach / portal /
## interior / exit. Requires a display: xvfb-run + --rendering-driver
## opengl3 (headless never fires frame_post_draw).

const OUT_DIR := "res://reports"

var _car: SaipaVehicleController
var _rig: VehicleCameraRig
var _shots := 0


func _initialize() -> void:
	call_deferred("_run")


func _shoot(tag: String) -> void:
	await RenderingServer.frame_post_draw
	var img: Image = root.get_texture().get_image()
	var path := "%s/tunnel_cam_%s.png" % [OUT_DIR, tag]
	var err := img.save_png(path)
	print("SHOT %s err=%d size=%dx%d" % [tag, err, img.get_width(), img.get_height()])
	_shots += 1


func _run() -> void:
	var race_packed := load("res://scenes/race/gauntlet_race.tscn") as PackedScene
	var race := race_packed.instantiate() as GauntletRace
	race.test_mode = true
	race.player_catalog_override = 2  # Megan (tallest car)
	root.add_child(race)
	while not race.built:
		await process_frame
	await process_frame
	for r in race.racers:
		var d = r.get("driver")
		if d != null:
			(d as Node).set_physics_process(false)
			(d as Node).set_process(false)
		var v := r.get("vehicle") as VehicleBody3D
		if v != null:
			v.freeze = true
	var entry: Dictionary = VehicleCatalog.get_entry(2)
	var packed := load(str(entry["vehicle_scene"])) as PackedScene
	_car = packed.instantiate() as SaipaVehicleController
	root.add_child(_car)
	_car.read_desktop_input = false
	await process_frame
	_rig = race.find_child("VehicleCameraRig", true, false) as VehicleCameraRig
	_rig.bind_vehicle(_car)
	var a := 462.0
	var b := 487.0
	var kmh := 65.0
	var pose := GauntletTrackData.pose_at(311.0 if false else 450.0, 0.0)
	_car.reset_vehicle(pose)
	_car.set_control_inputs(0.0, 0.0, 0.0, false)
	_car.linear_velocity = pose.basis.z * (kmh / 3.6)
	_car.angular_velocity = Vector3.ZERO
	for _i in range(10):
		await physics_frame
	var shot_at := {int(a - 12.0): "approach", int(a + 2): "portal",
		int((a + b) / 2.0): "interior", int(b + 3): "exit"}
	var done: Dictionary = {}
	for tick in range(700):
		await physics_frame
		var pos := _car.global_position
		var nd: Dictionary = GauntletTrackData.nearest_on_track(pos)
		var s := GauntletTrackData.wrap_progress(float(nd["progress"]))
		var aim := GauntletTrackData.pose_at(s + 9.0, 0.0).origin
		var to_aim := aim - pos
		var fwd: Vector3 = -_car.global_transform.basis.z
		var flat_aim := Vector3(to_aim.x, 0.0, to_aim.z)
		var flat_fwd := Vector3(fwd.x, 0.0, fwd.z)
		var steer := 0.0
		if flat_aim.length() >= 0.5 and flat_fwd.length() >= 0.5:
			steer = clampf(flat_fwd.signed_angle_to(flat_aim, Vector3.UP) * 1.6, -1.0, 1.0)
		var pushing := _car.current_speed_kmh < kmh - 3.0
		_car.set_control_inputs(1.0 if pushing else 0.0, 0.0, steer, false)
		var key := int(s)
		if shot_at.has(key) and not done.has(key):
			done[key] = true
			await _shoot(str(shot_at[key]))
		if s > b + 16.0 and done.size() >= shot_at.size():
			break
		if tick == 699:
			print("CAPTURE_INCOMPLETE done=", done.size())
	print("CAPTURE_DONE shots=", _shots)
	quit(0 if _shots >= 4 else 1)
