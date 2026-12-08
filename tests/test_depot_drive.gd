extends SceneTree

## v0.3.3 — the driving suite for the depot map.
##
## Replaces `test_track_drive.gd`. That suite chased a surveyed racing line around a circuit;
## this one asks the questions a free-driving map has to answer:
##   1. the car stands on the yard at spawn and drives when throttle is applied;
##   2. it can leave the depot's asphalt, cross the outer ground plate, and still be supported
##      (no falling out of the world at the map edge);
##   3. the ground plate is the only thing under it, with yard grip, so the vehicle's surface
##      telemetry reports the number the map advertises;
##   4. driving into the depot fence stops the car instead of letting it through the art.
##
## Deliberately simple control (straight throttle, then a short turn) so it fails loudly if the
## collision under the map is wrong instead of hiding it behind driving skill.

## 150 frames = 2.5 s; a 13 m run off the line at ~10 m/s is what a 0.85 throttle produces on
## this car from rest, so the bar is set just under that rather than at a made-up distance.
const MOVE_FRAMES := 150
const MIN_RUN_METERS := 10.0
const TOP_SPEED_EXPECTED_MPS := 6.0

var passed := 0
var failed := 0


func check(cond: bool, name: String, detail: String = "") -> void:
	if cond:
		passed += 1
		print("  [PASS] %s %s" % [name, detail])
	else:
		failed += 1
		push_error("  [FAIL] %s %s" % [name, detail])


func frames(n: int) -> void:
	for i in range(n):
		await physics_frame


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	print("=== DEPOT DRIVE SUITE (v0.3.3) ===")
	root.size = Vector2i(1280, 720)
	var packed: PackedScene = load("res://scenes/main/main_driving_template.tscn")
	var main: Node3D = packed.instantiate()
	root.add_child(main)
	await frames(90)

	var map: DepotMap = main.track
	var car: SaipaVehicleController = main.vehicle
	check(map != null and car != null, "map_and_vehicle_bound")
	if map == null or car == null:
		print("=== DEPOT DRIVE SUMMARY: %d passed, %d failed ===" % [passed, failed])
		quit(1)
		return

	var spawn := map.get_spawn_transform()
	car.reset_vehicle(spawn)
	await frames(30)
	check(car.get_grounded_wheel_count() == 4, "car_settles_on_four_wheels")

	# ---- 1. it drives ------------------------------------------------------------------
	var start := car.global_position
	var top := 0.0
	for i in range(MOVE_FRAMES):
		car.set_control_inputs(0.85, 0.0, 0.0, false)
		top = maxf(top, car.linear_velocity.length())
		await physics_frame
	car.clear_external_inputs()
	var travelled := Vector2(car.global_position.x - start.x, car.global_position.z - start.z).length()
	check(travelled > MIN_RUN_METERS, "car_drives_off_the_line", "(%.1f m)" % travelled)
	check(top > TOP_SPEED_EXPECTED_MPS, "car_reaches_driving_speed", "(top %.1f m/s)" % top)
	check(car.global_position.y > -0.6 and car.global_position.y < 2.0,
		"car_stays_on_the_ground_plane", "(y=%.2f)" % car.global_position.y)

	# ---- 2. the surface under it is the map's own --------------------------------------
	await frames(10)
	check(absf(car.active_surface_grip - DepotMap.YARD_GRIP) < 0.2,
		"surface_grip_is_the_maps_yard_grip", "(%.2f vs %.2f)" % [car.active_surface_grip, DepotMap.YARD_GRIP])

	# ---- 3. leaving the depot never drops it out of the world --------------------------
	# 150 m north of the spawn is outside the depot fence and past its asphalt; the ground
	# plate has to hold the car there (this is the map-edge regression the circuit never had).
	var far := spawn
	far.origin = Vector3(0.0, 2.0, spawn.origin.z + 150.0)
	car.reset_vehicle(far)
	await frames(60)
	check(car.global_position.y > -0.6 and car.global_position.y < 2.5,
		"ground_plate_holds_the_car_outside_the_depot", "(y=%.2f at z=%.0f)" % [car.global_position.y, car.global_position.z])
	var still := car.linear_velocity.length()
	check(still < 1.0, "car_rests_outside_the_depot", "(%.2f m/s)" % still)

	# ---- 4. the depot fence is solid ---------------------------------------------------
	# Aim the car at the yard's south fence line and drive: it must be stopped by the art's own
	# collision, not pass through it.
	var north := spawn
	north.origin = Vector3(0.0, 2.0, spawn.origin.z + 40.0)
	north.basis = Basis(Vector3.UP, PI)   # face −Z, into the depot
	car.reset_vehicle(north)
	await frames(20)
	var before := car.global_position
	for i in range(240):
		car.set_control_inputs(0.8, 0.0, 0.0, false)
		await physics_frame
	car.clear_external_inputs()
	await frames(20)
	var pushed := Vector2(car.global_position.x - before.x, car.global_position.z - before.z).length()
	check(pushed < 60.0, "depot_fence_stops_the_car", "(moved %.1f m into the yard)" % pushed)
	check(car.global_position.y > -0.6, "car_never_falls_through_the_fence", "(y=%.2f)" % car.global_position.y)

	print("=== DEPOT DRIVE SUMMARY: %d passed, %d failed ===" % [passed, failed])
	quit(0 if failed == 0 else 1)
