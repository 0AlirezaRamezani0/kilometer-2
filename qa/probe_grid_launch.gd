extends SceneTree

## Replicates the test_race_mode live run (720 physics ticks after RACING)
## and prints per-racer progress/lateral/state to find the stuck car.

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	var packed := load("res://scenes/race/gauntlet_race.tscn") as PackedScene
	var race := packed.instantiate() as GauntletRace
	race.test_mode = true
	root.add_child(race)
	var waited := 0
	while not race.built and waited < 1200:
		await process_frame
		waited += 1
	print("BUILT waited=", waited, " racers=", race.racers.size())
	var start_progress: Array[float] = []
	for r in race.racers:
		start_progress.append(float(r["progress"]))
	var ticks := 0
	while ticks < 1500 and race.phase != GauntletRace.Phase.RACING:
		await physics_frame
		ticks += 1
	print("PHASE RACING after ticks=", ticks)
	ticks = 0
	while ticks < 720:
		await physics_frame
		ticks += 1
		if ticks % 120 == 0:
			for i in range(race.racers.size()):
				var r: Dictionary = race.racers[i]
				var d: AiRaceDriver = r["driver"]
				var tel: Dictionary = {}
				print("T=", ticks, " slot=", i, " prog=", snappedf(float(r["progress"]) - start_progress[i], 0.1),
					" lat=", snappedf(float(r["lateral"]), 0.1), " spd=", snappedf(float(r["speed"]), 0.1),
					" state=", d.state if d != null else -9,
					" tgtlat=", snappedf(d.target_lateral, 0.1) if d != null else 0.0,
					" haz=", snappedf(d.hazard_rel if d != null else -1.0, 0.1),
					" thr=", snappedf(d.throttle_out if d != null else 0.0, 0.1),
					" stuck=", snappedf(d.stuck_timer if d != null else 0.0, 0.1),
					" rec=", d.recovery_count if d != null else -1)
	print("LAUNCH_PROBE_DONE")
	quit(0)
