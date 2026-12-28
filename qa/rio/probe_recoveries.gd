extends SceneTree

## Where do the AI recoveries happen on the package map?

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	Engine.time_scale = 4.0
	var race := (load("res://scenes/race/rio_race.tscn") as PackedScene).instantiate() as Node3D
	race.test_mode = true
	root.add_child(race)
	var w := 0
	while not race.built and w < 3000:
		await process_frame
		w += 1
	var racers: Array = race.get("racers")
	var last := PackedInt32Array()
	for i in range(racers.size()):
		last.append(0)
	var t := 0.0
	while t < 240.0:
		await physics_frame
		t += get_root().get_process_delta_time() / maxf(Engine.time_scale, 0.001)
		for i in range(racers.size()):
			var r: Dictionary = racers[i]
			var d := r["driver"] as AiRaceDriver
			if d == null:
				continue
			if d.recovery_count > last[i]:
				last[i] = d.recovery_count
				var car := r["vehicle"] as Node3D
				var near := RioTrackData.nearest_on_track(car.global_position)
				print("REC car=%d progress=%.1f lateral=%.2f speed=%.2f pos=%s road_y=%.2f car_y=%.2f" % [
					i, float(near["progress"]), float(near["lateral"]),
					(car as VehicleBody3D).linear_velocity.length(),
					str(car.global_position.round()), float(near["point"].y), car.global_position.y])
		if race.all_finished():
			break
	print("REC_DONE")
	quit(0)
