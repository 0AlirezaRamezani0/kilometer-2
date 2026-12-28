extends SceneTree

## Single-car lane-change transit measurement: one AI car, no traffic,
## driven through a prop gauntlet from a fixed start pose. Prints the
## (s, lat, speed, target) trajectory so transit speed can be measured.

var _race: GauntletRace
var _car: SaipaVehicleController
var _driver: AiRaceDriver

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	var case_name := "A"
	var s_start := 70.0
	var lat_start := 3.2
	var s_stop := 140.0
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--case="):
			case_name = a.trim_prefix("--case=")
	if case_name == "B":
		s_start = 977.0
		lat_start = -1.8
		s_stop = 60.0
	elif case_name == "C":
		s_start = 20.0
		lat_start = 0.0
		s_stop = 75.0
	var packed := load("res://scenes/race/gauntlet_race.tscn") as PackedScene
	_race = packed.instantiate() as GauntletRace
	_race.test_mode = true
	root.add_child(_race)
	var waited := 0
	while not _race.built and waited < 1200:
		await process_frame
		waited += 1
	# freeze race orchestration; drive slot 0 manually, remove the rest
	_race.set_physics_process(false)
	_car = _race.racers[0]["vehicle"] as SaipaVehicleController
	_driver = _race.racers[0]["driver"] as AiRaceDriver
	_driver.base_lane = 0.0
	for i in range(1, _race.racers.size()):
		(_race.racers[i]["vehicle"] as Node).queue_free()
		(_race.racers[i]["driver"] as Node).queue_free()
	await physics_frame
	await physics_frame
	_car.reset_vehicle(GauntletTrackData.pose_at(s_start, lat_start))
	_driver.reset_driver_state(true)
	print("TRANSIT case=", case_name, " start s=", s_start, " lat=", lat_start)
	var prog: float = s_start
	var ticks := 0
	var unwrapped := s_start
	while ticks < 2400:
		await physics_frame
		ticks += 1
		var near: Dictionary = GauntletTrackData.nearest_on_track(_car.global_position, prog)
		var new_prog: float = float(near["progress"])
		unwrapped += GauntletTrackData.progress_delta(prog, new_prog)
		prog = new_prog
		var lat: float = float(near["lateral"])
		_driver.update_driver(1.0 / 60.0, _car, [], AiRaceDriver.Phase.RACING, prog, lat, false)
		if ticks % 30 == 0:
			var spd: float = _car.linear_velocity.length()
			print("T=", ticks, " s=", snappedf(GauntletTrackData.wrap_progress(unwrapped), 0.1),
				" lat=", snappedf(lat, 0.2), " spd=", snappedf(spd, 0.1),
				" tgt=", snappedf(_driver.target_lateral, 0.2),
				" latch=", snappedf(_driver._prop_latch_lane, 0.2) if is_finite(_driver._prop_latch_lane) else "off",
				" rec=", _driver.recovery_count)
		var rel_stop: float = GauntletTrackData.progress_delta(prog, s_stop)
		if rel_stop < 0.0 and ticks > 120:
			break
		if _driver.recovery_count > 0 and ticks % 30 == 0:
			pass
	print("TRANSIT_DONE case=", case_name, " ticks=", ticks, " recoveries=", _driver.recovery_count)
	quit(0)
