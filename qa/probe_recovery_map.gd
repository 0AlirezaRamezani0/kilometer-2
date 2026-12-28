extends SceneTree

## Polls AI recovery counters during a live race and maps every recovery
## (wrapped progress + lateral) so prop-crash hotspots are visible.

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
	var length := GauntletTrackData.track_length()
	var last_counts: Array[int] = []
	for r in race.racers:
		last_counts.append(0)
	print("RECMAP start length=", length)
	var ticks := 0
	var sim_t := 0.0
	while sim_t < 150.0:
		await physics_frame
		ticks += 1
		sim_t += 1.0 / 60.0
		if ticks % 15 != 0:
			continue
		for i in range(race.racers.size()):
			var r: Dictionary = race.racers[i]
			var d: AiRaceDriver = r["driver"]
			if d == null:
				continue
			if d.recovery_count > last_counts[i]:
				var s_wrapped: float = GauntletTrackData.wrap_progress(float(r["progress"]))
				print("REC slot=", i, " t=", snappedf(sim_t, 1.0), " s=", snappedf(s_wrapped, 0.1),
					" lat=", snappedf(float(r["lateral"]), 0.1), " count=", d.recovery_count)
				last_counts[i] = d.recovery_count
	print("RECMAP final counts=", last_counts)
	print("RECMAP_DONE")
	quit(0)
