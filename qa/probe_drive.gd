extends SceneTree

## Baseline dynamics: 0-100 km/h time, top speed, brake distance 80->0,
## static ride height. Run before/after vehicle scaling to verify the
## mass/force scaling exponents preserve behaviour.

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var world := Node3D.new()
	root.add_child(world)
	var ground := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(600, 1, 1600)
	shape.shape = box
	shape.position = Vector3(0, -0.5, 0)
	ground.add_child(shape)
	world.add_child(ground)
	await process_frame
	await physics_frame

	for cat in [0, 5]:
		var entry: Dictionary = VehicleCatalog.get_entry(cat)
		var packed := load(str(entry["vehicle_scene"])) as PackedScene
		var car := packed.instantiate() as SaipaVehicleController
		world.add_child(car)
		car.global_transform = Transform3D(Basis.IDENTITY, Vector3(0, 2.0, -160))
		car.set_spawn_transform(car.global_transform)
		car.reset_vehicle(car.global_transform)
		car.read_desktop_input = false
		# settle 1 s, record ride height (origin y at rest)
		car.set_control_inputs(0.0, 0.0, 0.0, true)
		for k in range(60):
			await physics_frame
		var rest_y: float = car.global_position.y
		# launch: full throttle, sample speed
		car.set_control_inputs(1.0, 0.0, 0.0, false)
		var t := 0.0
		var t100 := -1.0
		var top := 0.0
		var samples: Array[String] = []
		for k in range(60 * 25):
			await physics_frame
			t += 1.0 / 60.0
			var kmh: float = car.current_speed_kmh
			top = maxf(top, kmh)
			if t100 < 0.0 and kmh >= 100.0:
				t100 = t
			if k % 30 == 29:
				samples.append("t=%.1f v=%.1f" % [t, kmh])
		# brake from exactly ~80 km/h: lift to 80 first if above
		while car.current_speed_kmh > 82.0:
			car.set_control_inputs(0.0, 0.3, 0.0, false)
			await physics_frame
		car.set_control_inputs(0.0, 0.0, 0.0, true)
		for k in range(30):
			await physics_frame
		car.set_control_inputs(1.0, 0.0, 0.0, false)
		for k in range(60 * 10):
			await physics_frame
			if car.current_speed_kmh >= 80.0:
				break
		var brake_from: float = car.current_speed_kmh
		var start_pos: Vector3 = car.global_position
		car.set_control_inputs(0.0, 1.0, 0.0, false)
		var brake_t := 0.0
		for k in range(60 * 20):
			await physics_frame
			brake_t += 1.0 / 60.0
			if car.current_speed_kmh < 0.5:
				break
		var brake_dist: float = (car.global_position - start_pos).length()
		print("DRIVE cat=", cat, " id=", entry["id"], " rest_y=", snappedf(rest_y, 0.001), " t100=", snappedf(t100, 0.01), " top=", snappedf(top, 0.1), " brake_from=", snappedf(brake_from, 0.1), " brake_d=", snappedf(brake_dist, 0.01), " brake_t=", snappedf(brake_t, 0.01))
		for smp in samples:
			print("  ", smp)
		world.remove_child(car)
		car.queue_free()
		await process_frame
	print("DRIVE_DONE")
	quit(0)
