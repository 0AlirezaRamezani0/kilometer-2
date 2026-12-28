extends SceneTree

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	var race := (load("res://scenes/race/rio_race.tscn") as PackedScene).instantiate() as Node3D
	race.test_mode = true
	root.add_child(race)
	var w := 0
	while not race.built and w < 3000:
		await process_frame
		w += 1
	var r0: Dictionary = race.racers[0]
	var car := r0["vehicle"] as VehicleBody3D
	var d := r0["driver"] as AiRaceDriver
	print("PHASE initial=", race.phase, " layer=", car.collision_layer, " mask=", car.collision_mask)
	for s in [60, 300, 480]:
		for i in range(s):
			await physics_frame
		print("--- t=%.2f phase=%d clock=%.2f" % [float(s) / 60.0, race.phase, race.race_clock])
		print("    driver state=%s thr=%.2f brk=%.2f steer=%.2f rec=%d" % [str(d.state), d.throttle_out, d.brake_out, d.steer_out, d.recovery_count])
		for wn in ["WheelFL", "WheelFR", "WheelRL", "WheelRR"]:
			var wh := car.get_node_or_null(wn) as VehicleWheel3D
			if wh == null:
				print("    ", wn, " MISSING"); continue
			var gp := wh.global_position
			var q := PhysicsRayQueryParameters3D.create(gp + Vector3.UP * 3.0, gp - Vector3.UP * 3.0)
			var hit := root.world_3d.direct_space_state.intersect_ray(q)
			var hy := (hit["position"] as Vector3).y if not hit.is_empty() else NAN
			print("    %s contact=%s skid=%.2f gp_y=%.2f ground_y=%.2f engine=%s" % [wn, str(wh.is_in_contact()), wh.get_skidinfo(), gp.y, hy, str(wh.engine_force)])
	print("    body pos=", car.global_position, " vel=", car.linear_velocity)
	quit(0)
