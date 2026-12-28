extends SceneTree

## Race soak (v0.3.5): all six catalog cars, 3 laps on the surveyed Gauntlet
## loop, every car driven by AiRaceDriver through the real Jolt vehicle
## inputs (test-only player driver; never used in ordinary play).
## Success = all six finish. Reports finish times, best laps, Marshal
## Recovery counts, worst lateral excursion and worst stall per car.
## User args: --k2-seed=N --k2-timescale=F --k2-maxsim=SECONDS

var _seed := 12345
var _timescale := 3.0
var _maxsim := 900.0


func _init() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--k2-seed="):
			_seed = int(a.trim_prefix("--k2-seed="))
		elif a.begins_with("--k2-timescale="):
			_timescale = maxf(float(a.trim_prefix("--k2-timescale=")), 0.25)
		elif a.begins_with("--k2-maxsim="):
			_maxsim = maxf(float(a.trim_prefix("--k2-maxsim=")), 60.0)
	seed(_seed)
	Engine.time_scale = _timescale
	call_deferred("_run")


func _run() -> void:
	print("RACE_SOAK start seed=", _seed, " timescale=", _timescale, " maxsim=", _maxsim)
	var packed := load("res://scenes/race/gauntlet_race.tscn") as PackedScene
	if packed == null:
		push_error("RACE_SOAK FAIL: cannot load race scene")
		quit(2)
		return
	var race := packed.instantiate() as GauntletRace
	race.test_mode = true
	root.add_child(race)
	var waited := 0
	while not race.built and waited < 2400:
		await process_frame
		waited += 1
	if not race.built:
		push_error("RACE_SOAK FAIL: race scene never built")
		quit(2)
		return
	var n := race.racers.size()
	var max_lat := PackedFloat32Array()
	var stall_worst := PackedFloat32Array()
	var last_prog := PackedFloat32Array()
	var last_prog_tick := PackedInt32Array()
	for i in range(n):
		max_lat.append(0.0)
		stall_worst.append(0.0)
		last_prog.append(float(race.racers[i]["progress"]))
		last_prog_tick.append(0)
	var ticks := 0
	var wall_start := Time.get_ticks_msec()
	var finished_all := false
	while true:
		await physics_frame
		ticks += 1
		if ticks % 300 == 0:
			# 5 sim-seconds elapsed: update excursion + stall stats, print status.
			var parts: Array[String] = []
			for i in range(n):
				var r := race.racers[i]
				var lat := absf(float(r["lateral"]))
				if lat > max_lat[i]:
					max_lat[i] = lat
				var prog := float(r["progress"])
				if prog > last_prog[i] + 0.5:
					last_prog[i] = prog
					last_prog_tick[i] = ticks
				else:
					var stall := float(ticks - last_prog_tick[i]) / 60.0
					if stall > stall_worst[i]:
						stall_worst[i] = stall
				var d := r["driver"] as AiRaceDriver
				parts.append("%s: p=%.0f lap=%d v=%.0f rec=%d %s" % [
					str(r["name_fa"]), prog, clampi(int(r["max_lap_index"]) + 1, 1, 3),
					float(r["speed"]) * 3.6, d.recovery_count if d != null else -1,
					"FIN" if bool(r["finished"]) else ""])
			print("SOAK t=%.1f | %s" % [race.race_clock, " · ".join(parts)])
		if race.all_finished():
			finished_all = true
			break
		if race.race_clock > _maxsim:
			print("RACE_SOAK ABORT: sim cap %.0fs reached without all finishing" % _maxsim)
			break
		if Time.get_ticks_msec() - wall_start > 25 * 60 * 1000:
			print("RACE_SOAK ABORT: wall-clock cap reached")
			break
	print("RACE_SOAK centreline_length=%.2f sim_ticks=%d" % [GauntletTrackData.track_length(), ticks])
	var rows := race.get_results()
	var unrecoverable := 0
	for i in range(n):
		var r := race.racers[i]
		var d := r["driver"] as AiRaceDriver
		var rec := d.recovery_count if d != null else -1
		if not bool(r["finished"]):
			unrecoverable += 1
		print("RESULT car=%s catalog=%d player=%s finished=%s finish=%.2f best=%.2f progress=%.1f recoveries=%d max_lat=%.2f worst_stall=%.1fs" % [
			str(r["name_fa"]), int(r["catalog_index"]), str(bool(r["is_player"])),
			str(bool(r["finished"])), float(r["finish_clock"]), float(r["best_lap"]),
			float(r["progress"]), rec, max_lat[i], stall_worst[i]])
	for row in rows:
		print("ORDER rank=%d car=%s finish=%.2f best=%.2f recoveries=%d" % [
			int(row["rank"]), str(row["name_fa"]), float(row["finish_clock"]),
			float(row["best_lap"]), int(row["recoveries"])])
	print("RACE_SOAK %s unfinished=%d" % ["PASS" if finished_all else "FAIL", unrecoverable])
	quit(0 if finished_all else 1)
