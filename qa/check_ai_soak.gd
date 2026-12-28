extends SceneTree

## Phase 8.3: AI field soak from the new grid - all six cars (AI-driven
## incl. test_mode player) must clear the start-area crate field without
## falling through, wedging off-route, or exploding.
var fails: Array[String] = []


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var race_packed := load("res://scenes/race/gauntlet_race.tscn") as PackedScene
	var race := race_packed.instantiate() as GauntletRace
	race.test_mode = true
	root.add_child(race)
	while not race.built:
		await process_frame
	var cars: Array = []
	for r in race.racers:
		cars.append(r.get("vehicle"))
		var d = r.get("driver")
		if d != null:
			(d as Node).set_physics_process(true)
	for tick in range(900):
		await physics_frame
		if tick % 150 == 0:
			var s_list: Array = []
			for c in cars:
				var nd: Dictionary = GauntletTrackData.nearest_on_track(
					(c as VehicleBody3D).global_position)
				s_list.append("%+.0f" % GauntletTrackData.wrap_progress(
					float(nd["progress"])))
			print("t=%3d s=[%s]" % [tick, " ".join(s_list)])
	for i in range(cars.size()):
		var car := cars[i] as VehicleBody3D
		var nd: Dictionary = GauntletTrackData.nearest_on_track(car.global_position)
		var lat: float = float(nd["lateral"])
		var road: float = GauntletTrackData.FLAT_Y + GauntletTrackData.deck_lift_at(
			GauntletTrackData.wrap_progress(float(nd["progress"])))
		_check(absf(lat) < GauntletTrackData.LANE_LIMIT + 2.0,
			"car%d off-route lat=%.2f" % [i, lat])
		_check(car.global_position.y > road - 0.5,
			"car%d fell through y=%.2f road=%.2f" % [i, car.global_position.y, road])
		_check(car.linear_velocity.length() < 60.0,
			"car%d exploded speed=%.1f" % [i, car.linear_velocity.length()])
	if fails.is_empty():
		print("AI_SOAK_ALL_PASS cars=6 ticks=900")
	else:
		for f in fails:
			print("[FAIL] ", f)
		print("AI_SOAK_FAIL n=%d" % fails.size())
	quit(0 if fails.is_empty() else 1)


func _check(cond: bool, msg: String) -> void:
	if not cond:
		fails.append(msg)
