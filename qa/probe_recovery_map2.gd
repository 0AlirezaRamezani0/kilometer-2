extends SceneTree

## Like probe_recovery_map but records each car's position the tick BEFORE
## its recovery teleport (the true stuck point) vs the landing point.

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	Engine.time_scale = 3.0
	var packed := load("res://scenes/race/gauntlet_race.tscn") as PackedScene
	var race := packed.instantiate() as GauntletRace
	race.test_mode = true
	root.add_child(race)
	var waited := 0
	while not race.built and waited < 1200:
		await process_frame
		waited += 1
	var last_counts: Array[int] = []
	var prev_s: Array[float] = []
	var prev_lat: Array[float] = []
	var prev_spd: Array[float] = []
	for r in race.racers:
		last_counts.append(0)
		prev_s.append(0.0)
		prev_lat.append(0.0)
		prev_spd.append(0.0)
	print("RECMAP2 start")
	var ticks := 0
	var sim_t := 0.0
	while sim_t < 120.0:
		await physics_frame
		ticks += 1
		sim_t += 1.0 / 60.0
		for i in range(race.racers.size()):
			var r: Dictionary = race.racers[i]
			var d: AiRaceDriver = r["driver"]
			if d == null:
				continue
			var s_now: float = GauntletTrackData.wrap_progress(float(r["progress"]))
			if d.recovery_count > last_counts[i]:
				print("STUCK slot=", i, " t=", snappedf(sim_t, 1.0),
					" at s=", snappedf(prev_s[i], 0.1), " lat=", snappedf(prev_lat[i], 0.1),
					" spd=", snappedf(prev_spd[i], 0.1),
					" -> land s=", snappedf(s_now, 0.1), " lat=", snappedf(float(r["lateral"]), 0.1),
					" count=", d.recovery_count)
				last_counts[i] = d.recovery_count
			prev_s[i] = s_now
			prev_lat[i] = float(r["lateral"])
			prev_spd[i] = float(r["speed"])
	print("RECMAP2 final=", last_counts)
	print("RECMAP2_DONE")
	quit(0)
