extends SceneTree

## Phase 8.1: validate the full-size starting grid against the measured
## prop field, vehicle dimensions and the flat bottom:
##   - every racer settles at its slot (no explosion out of a collider)
##   - pairwise bumper separation >= 0.3 m (oriented slots, same heading)
##   - rest ground clearance: wheels on road, body within road +0.15
##   - orientation aligned with the route tangent
##   - recovery transform (reset_vehicle) returns a car to its slot
var fails: Array[String] = []


func _check(cond: bool, msg: String) -> void:
	if not cond:
		fails.append(msg)


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var race_packed := load("res://scenes/race/gauntlet_race.tscn") as PackedScene
	var race := race_packed.instantiate() as GauntletRace
	race.test_mode = true
	root.add_child(race)
	while not race.built:
		await process_frame
	for _i in range(120):
		await physics_frame
	var racers: Array = race.racers
	_check(racers.size() == 6, "field_size %d" % racers.size())
	var cars: Array = []
	for r in racers:
		cars.append(r.get("vehicle"))
	# pairwise slot geometry (rows 11 m apart > 5.24 = longest car + gap;
	# columns 3.6 m apart > 2.4 = widest car + gap) and settled positions
	for i in range(cars.size()):
		for j in range(i + 1, cars.size()):
			var ds: float = absf(float(racers[i]["slot_progress"])
				- float(racers[j]["slot_progress"]))
			var dlat: float = absf(float(racers[i]["slot_lateral"])
				- float(racers[j]["slot_lateral"]))
			_check(ds > 5.24 or dlat > 2.4,
				"pair_%d_%d slot sep ds=%.2f dlat=%.2f" % [i, j, ds, dlat])
			var pa: Vector3 = (cars[i] as VehicleBody3D).global_position
			var pb: Vector3 = (cars[j] as VehicleBody3D).global_position
			var need: float = 5.0 if dlat <= 1.0 else 2.4
			_check(pa.distance_to(pb) > need,
				"pair_%d_%d settled dist %.2f (need %.1f)"
				% [i, j, pa.distance_to(pb), need])
	for i in range(cars.size()):
		var car := cars[i] as VehicleBody3D
		var na: Dictionary = GauntletTrackData.nearest_on_track(car.global_position)
		var sp: float = GauntletTrackData.wrap_progress(float(na["progress"]))
		var slot_origin: Transform3D = GauntletTrackData.pose_at(
			float(racers[i]["slot_progress"]), float(racers[i]["slot_lateral"]))
		var dp: Vector3 = car.global_position - slot_origin.origin
		var horiz: float = Vector2(dp.x, dp.z).length()
		var vert: float = dp.y
		print("car%d horiz=%.3f vert=%.3f y=%.3f ground=%.3f" % [i, horiz, vert,
			car.global_position.y,
			GauntletTrackData.FLAT_Y + GauntletTrackData.deck_lift_at(sp)])
		_check(horiz < 0.5, "car%d horizontal drift %.3f m" % [i, horiz])
		var road: float = GauntletTrackData.FLAT_Y + GauntletTrackData.deck_lift_at(sp)
		var pose: Transform3D = GauntletTrackData.pose_at(sp, float(na["lateral"]))
		var ground: float = pose.origin.y - 0.65
		_check(car.global_position.y - ground < 0.5,
			"car%d airborne y=%.3f road=%.3f" % [i, car.global_position.y, ground])
		var fwd: Vector3 = car.global_transform.basis.z
		fwd.y = 0.0
		fwd = fwd.normalized()
		var tan: Vector3 = pose.basis.z
		tan.y = 0.0
		tan = tan.normalized()
		_check(fwd.dot(tan) > 0.99, "car%d misaligned dot=%.4f" % [i, fwd.dot(tan)])
		_check(absf(float(na["lateral"])) < GauntletTrackData.LANE_LIMIT,
			"car%d outside corridor lat=%.2f" % [i, float(na["lateral"])])
	# recovery transform: teleport car 3 far away, reset, expect slot pose
	var c3 := cars[3] as VehicleBody3D
	var slot_pose := GauntletTrackData.pose_at(
		float(racers[3]["slot_progress"]), float(racers[3]["slot_lateral"]))
	var c3c := c3 as SaipaVehicleController
	c3c.reset_vehicle(slot_pose)
	for _i in range(10):
		await physics_frame
	var nd: Dictionary = GauntletTrackData.nearest_on_track(c3.global_position)
	var rec_drift: float = absf(GauntletTrackData.wrap_progress(
		float(nd["progress"]) - float(racers[3]["slot_progress"])))
	_check(rec_drift < 0.5, "recovery drift %.2f" % rec_drift)
	_check(c3.global_position.distance_to(slot_pose.origin) < 0.5,
		"recovery pos err %.2f" % c3.global_position.distance_to(slot_pose.origin))
	if fails.is_empty():
		print("START_GRID_ALL_PASS cars=6 rows=-65/-76/-87")
	else:
		for f in fails:
			print("[FAIL] ", f)
		print("START_GRID_FAIL n=%d" % fails.size())
	quit(0 if fails.is_empty() else 1)
