extends SceneTree

## Post-fix physical verification:
## 1) Wheels: every catalog car settles on a floor; visual wheel pivots must
##    sit at the physics hubs (x/z within 6 cm of spec).
## 2) Prop colliders: a car dropped at spine crest / crate top / ramp slope
##    must come to rest at the measured surface height (no sink, no hover).

func _init() -> void:
	call_deferred("_run")

func _floor() -> StaticBody3D:
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(30.0, 1.0, 30.0)
	cs.shape = box
	cs.position = Vector3(0.0, -0.5, 0.0)
	body.add_child(cs)
	return body

func _run() -> void:
	print("PHYSCHECK_BEGIN")
	# ---- wheels ----
	var floor_body := _floor()
	root.add_child(floor_body)
	var scenes: Array = [
		"res://scenes/vehicle/saipa_pride_vehicle.tscn",
		"res://scenes/vehicle/veh_01_ikco_tara_vehicle.tscn",
		"res://scenes/vehicle/veh_02_megan_vehicle.tscn",
		"res://scenes/vehicle/veh_03_pride_132_vehicle.tscn",
		"res://scenes/vehicle/veh_04_quick_vehicle.tscn",
		"res://scenes/vehicle/veh_05_samand_ef7_vehicle.tscn",
	]
	for si in range(scenes.size()):
		var packed := load(scenes[si]) as PackedScene
		var car := packed.instantiate() as SaipaVehicleController
		root.add_child(car)
		car.reset_vehicle(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.45, 0.0)))
		for _t in range(180):
			await physics_frame
		var worst := 0.0
		for wn in ["WheelFL", "WheelFR", "WheelRL", "WheelRR"]:
			var wheel := car.get_node_or_null(wn) as VehicleWheel3D
			if wheel == null:
				print("WHEEL slot=", si, " ", wn, " MISSING")
				continue
			var piv: Node3D = car.get("vis_wheel_" + wn.trim_prefix("Wheel").to_lower()) as Node3D
			if piv == null:
				piv = car.get_node_or_null("VisualWheels/VisWheel" + wn.trim_prefix("Wheel")) as Node3D
			if piv == null:
				print("WHEEL slot=", si, " ", wn, " NOPIVOT")
				continue
			var lp: Vector3 = car.to_local(piv.global_position)
			var hp: Vector3 = car.to_local(wheel.global_position)
			var err: float = Vector2(lp.x - hp.x, lp.z - hp.z).length()
			worst = maxf(worst, err)
			print("WHEEL slot=", si, " ", wn, " pivot_local=", snappedf(lp.x, 0.01), ",", snappedf(lp.z, 0.01),
				" hub_local=", snappedf(hp.x, 0.01), ",", snappedf(hp.z, 0.01), " err=", snappedf(err, 0.01))
		print("WHEELS car=", si, " worst_err=", snappedf(worst, 0.01))
		car.queue_free()
		await physics_frame
		await physics_frame
	floor_body.queue_free()
	await physics_frame
	# ---- prop collider resting heights ----
	var tpacked := load("res://assets/race/gauntlet.glb") as PackedScene
	var track := tpacked.instantiate() as Node3D
	track.scale = Vector3.ONE * GauntletTrackData.TRACK_SCALE
	root.add_child(track)
	await process_frame
	await process_frame
	GauntletCollisionBuilder.hide_sky_shells(track)
	root.add_child(GauntletCollisionBuilder.build_collision())
	root.add_child(GauntletCollisionBuilder.build_prop_collision())
	for _t in range(4):
		await physics_frame
	var car_packed := load("res://scenes/vehicle/saipa_pride_vehicle.tscn") as PackedScene
	var drops: Array = [
		["spine165", 165.0, 1.5, 1.05],
		["crateC1", 47.0, 0.5, 2.33],
		["rampr6slope", 126.0, 0.0, 0.77],
		["rampr14slope", 494.0, 0.0, 0.97],
		["plainroad", 300.0, 0.0, 0.0],
	]
	for d in drops:
		var car := car_packed.instantiate() as SaipaVehicleController
		root.add_child(car)
		var pose: Transform3D = GauntletTrackData.pose_at(float(d[1]), float(d[2]))
		pose.origin.y += 1.2
		car.reset_vehicle(pose)
		for _t in range(240):
			await physics_frame
		var near: Dictionary = GauntletTrackData.nearest_on_track(car.global_position, float(d[1]))
		var rest_h: float = car.global_position.y - GauntletTrackData.FLAT_Y
		var expect: float = float(d[3])
		print("DROP ", d[0], " rest_h_above_flat=", snappedf(rest_h, 0.01),
			" expected_surface=", expect, " s=", snappedf(float(near["progress"]), 0.1),
			" lat=", snappedf(float(near["lateral"]), 0.1), " spd=", snappedf(car.linear_velocity.length(), 0.01))
		car.queue_free()
		await physics_frame
		await physics_frame
	print("PHYSCHECK_DONE")
	quit(0)
