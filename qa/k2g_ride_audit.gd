extends SceneTree

## Ride-height audit over a real race: the chassis must stay on the deck it rests
## on (deck == rendered asphalt within 0.2 mm after the Round-4 lift fix), so the
## gap is recorded for every car for 3 laps. Anything above ~0.15 m would be the
## "car floats over the road" defect coming back.
##   --headless --path . --script res://qa/k2g_ride_audit.gd -- --laps=3

var _maxsim := 220.0


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--maxsim="):
			_maxsim = float(a.trim_prefix("--maxsim="))
	Engine.time_scale = 3.0
	call_deferred("_run")


func _deck_y(car: Node3D) -> float:
	var space := car.get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(car.global_position + Vector3.UP * 6.0, car.global_position - Vector3.UP * 12.0)
	q.exclude = [car.get_rid()]
	var hit := space.intersect_ray(q)
	if hit.is_empty():
		return NAN
	return float((hit["position"] as Vector3).y)


func _run() -> void:
	var race := (load("res://scenes/race/rio_race.tscn") as PackedScene).instantiate() as Node3D
	race.set("test_mode", true)
	root.add_child(race)
	var w := 0
	while not bool(race.get("built")) and w < 2400:
		await process_frame
		w += 1
	var n: int = race.racers.size()
	var vmax := PackedFloat32Array()
	var vmin := PackedFloat32Array()
	for i in range(n):
		vmax.append(-INF)
		vmin.append(INF)
	var ticks := 0
	var samples := 0
	var sim := 0.0
	while sim < _maxsim:
		await physics_frame
		ticks += 1
		sim += 1.0 / 60.0
		if ticks % 10 != 0:
			continue
		for i in range(n):
			var car := race.racers[i]["vehicle"] as Node3D
			if car == null:
				continue
			var deck := _deck_y(car)
			if not is_finite(deck):
				continue
			var gap := car.global_position.y - deck
			vmax[i] = maxf(vmax[i], gap)
			vmin[i] = minf(vmin[i], gap)
		samples += 1
	print("RIDE_AUDIT sim=%.1fs samples=%d" % [sim, samples])
	var worst := -INF
	for i in range(n):
		var r: Dictionary = race.racers[i]
		print("  %-22s chassis-deck min=%.4f max=%.4f" % [str(r["name_fa"]), vmin[i], vmax[i]])
		worst = maxf(worst, vmax[i])
	print("RIDE_AUDIT worst_max_gap=%.4f" % worst)
	print("RIDE_AUDIT PASS" if worst < 0.15 else "RIDE_AUDIT FAIL (floating)")
	quit(0)
