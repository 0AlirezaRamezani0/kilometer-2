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
	print("GRID built=", race.built, " racers=", race.racers.size())
	for s in [0, 120, 300, 600]:
		await physics_frame
		if s == 120 or s == 600:
			for i in range(race.racers.size()):
				var r: Dictionary = race.racers[i]
				var car := r["vehicle"] as Node3D
				var wheel_txt := ""
				var vw := car.get_node_or_null("VehicleWheels")
				if vw != null:
					for c in vw.get_children():
						if c is VehicleWheel3D:
							wheel_txt += "%s=%s " % [c.name, str((c as VehicleWheel3D).is_in_contact())]
				var vb := car as VehicleBody3D
				print("GRID t=%d car=%d pos=%s vel=%.2f floor=n/a | wheels %s" % [s, i, str(Vector3(snappedf(car.global_position.x,0.01),snappedf(car.global_position.y,0.01),snappedf(car.global_position.z,0.01))), (vb.linear_velocity.length() if vb != null else -1.0), wheel_txt])
				var near := RioTrackData.nearest_on_track(car.global_position)
				print("     near: prog=%.1f lat=%.2f road_y=%.2f car_y=%.2f dy=%.2f" % [float(near["progress"]), float(near["lateral"]), float(near["point"].y), car.global_position.y, car.global_position.y - float(near["point"].y)])
	quit(0)
