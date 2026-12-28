extends SceneTree

## Phase 6 drive validation: a cat-2 car (Megan, the pre-wipe failing car)
## drives each bore / bridge underpass with a simple centreline follower.
## PASS = reaches the exit station of every section without rolling
## (up.up > 0.5) or leaving the corridor (|lateral| < 7 m), including the
## b1 deck climb (DECK_B1 lift 0.86 m at s 823-839).

const SECTIONS: Array = [
	# [name, start_s, must_reach_s]
	["b3_bore", 305.0, 358.0],
	["b2_bore", 450.0, 498.0],
	["b1_deck", 805.0, 848.0],
	["b1_exit_slot", 838.0, 870.0],
]

var _car: SaipaVehicleController
var _max_s := {}
var _rolled := false
var _off_lane := false

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	# real world: race scene builds the ribbon/prop/bridge collision
	var race_packed := load("res://scenes/race/gauntlet_race.tscn") as PackedScene
	var race := race_packed.instantiate() as GauntletRace
	race.test_mode = true
	root.add_child(race)
	var waited := 0
	while not race.built and waited < 2400:
		await process_frame
		waited += 1
	await process_frame
	var entry: Dictionary = VehicleCatalog.get_entry(2)
	var packed := load(str(entry["vehicle_scene"])) as PackedScene
	_car = packed.instantiate() as SaipaVehicleController
	root.add_child(_car)
	_car.read_desktop_input = false
	await process_frame

	var fails := 0
	for sec_v in SECTIONS:
		var sec: Array = sec_v
		var name: String = sec[0]
		var s0: float = sec[1]
		var s_need: float = sec[2]
		var pose: Transform3D = GauntletTrackData.pose_at(s0, 0.0)
		_car.reset_vehicle(pose)
		_car.set_control_inputs(0.0, 0.0, 0.0, false)
		for _i in range(30):
			await physics_frame
		var best := s0
		var done := false
		_rolled = false
		_off_lane = false
		var dbg := 0
		for _tick in range(1400):
			var pos := _car.global_position
			var nd: Dictionary = GauntletTrackData.nearest_on_track(pos)
			var s: float = GauntletTrackData.wrap_progress(float(nd["progress"]))
			var lat: float = float(nd["lateral"])
			if dbg < 3:
				print("   dbg tick=%d pos=(%.1f, %.2f, %.1f) s=%.1f lat=%.1f" % [_tick, pos.x, pos.y, pos.z, s, lat])
				dbg += 1
			best = maxf(best, s) if s >= s0 - 30.0 else best
			# progress may wrap near the seam; sections here are far from it
			if s >= s_need:
				done = true
				break
			if absf(lat) > 7.0:
				_off_lane = true
				break
			if _car.global_transform.basis.y.dot(Vector3.UP) < 0.5:
				_rolled = true
				break
			# centreline follower: aim 9 m ahead at lat 0
			var aim: Vector3 = GauntletTrackData.pose_at(s + 9.0, 0.0).origin
			var to_aim: Vector3 = aim - pos
			var fwd: Vector3 = -_car.global_transform.basis.z
			var flat_aim := Vector3(to_aim.x, 0.0, to_aim.z)
			var flat_fwd := Vector3(fwd.x, 0.0, fwd.z)
			if flat_aim.length() < 0.5 or flat_fwd.length() < 0.5:
				_car.set_control_inputs(1.0, 0.0, 0.0, false)
			else:
				var ang: float = flat_fwd.signed_angle_to(flat_aim, Vector3.UP)
				_car.set_control_inputs(1.0, 0.0, clampf(ang * 1.6, -1.0, 1.0), false)
			await physics_frame
		_max_s[name] = best
		if not done:
			var nd2: Dictionary = GauntletTrackData.nearest_on_track(_car.global_position)
			print("   END %s pos=(%.2f, %.2f, %.2f) s=%.1f lat=%.2f spd=%.1f km/h" %
				[name, _car.global_position.x, _car.global_position.y, _car.global_position.z,
				float(nd2["progress"]), float(nd2["lateral"]), _car.current_speed_kmh])
		var status := "PASS" if done and not _rolled and not _off_lane else "FAIL"
		if status == "FAIL":
			fails += 1
		print("BORE_DRIVE %s best_s=%.1f need=%.1f rolled=%s off_lane=%s -> %s" %
			[name, best, s_need, str(_rolled), str(_off_lane), status])
	_car.queue_free()
	await process_frame
	if fails == 0:
		print("BORE_DRIVE_ALL_PASS")
	else:
		print("BORE_DRIVE_FAILS=%d" % fails)
	quit(0 if fails == 0 else 1)
