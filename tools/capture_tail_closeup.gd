extends SceneTree

## Dev/QA tool (Xvfb, NOT headless): close-up tail shots of each replacement car
## with no HUD and no lights — pure lens-emission evidence for the brake-light
## rework. Captures rest / braking / headlamps-on states from a fixed rear
## camera. The car rests on an added floor (bare vehicle scenes have none).
## Run: xvfb-run godot --path . --script res://tools/capture_tail_closeup.gd
## Output: res://reports/screenshots/tail_<tag>_{rest,brake,run}.png

const CARS := [
	["veh_03_ikco_dena_plus", "dena"],
	["veh_04_ikco_peugeot_pars_tu5", "pars"],
	["veh_05_peugeot_206_sd", "206"],
]
const OUT_DIR := "res://reports/screenshots/"


func _initialize() -> void:
	await _run()
	quit(0)


func _shot(filename: String) -> void:
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	var err := img.save_png(ProjectSettings.globalize_path(OUT_DIR + filename))
	print("Captured: %s (err=%d, %dx%d)" % [filename, err, img.get_width(), img.get_height()])


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	await process_frame
	DisplayServer.window_set_size(Vector2i(1280, 720))
	root.size = Vector2i(1280, 720)
	# Bare vehicle scenes have no floor: add one so the car rests on its wheels
	# during the settle wait instead of falling out of frame.
	var floor_body := StaticBody3D.new()
	var floor_col := CollisionShape3D.new()
	var floor_shape := BoxShape3D.new()
	floor_shape.size = Vector3(80.0, 1.0, 80.0)
	floor_col.shape = floor_shape
	floor_body.add_child(floor_col)
	floor_body.position = Vector3(0.0, -0.5, 0.0)
	root.add_child(floor_body)
	SettingsManager.load_settings()
	for car in CARS:
		var idx := VehicleCatalog.find_index_by_id(car[0])
		var scene := load(VehicleCatalog.get_entry(idx)["vehicle_scene"]) as PackedScene
		var veh := scene.instantiate()
		root.add_child(veh)
		for _settle in range(30):
			await physics_frame
		var ctrl := veh as SaipaVehicleController
		# Emission-only evidence: no lights — the body renders black, so any red
		# in the frame IS lens emission.
		var cam := Camera3D.new()
		cam.fov = 34.0
		cam.near = 0.1
		cam.position = Vector3(0.0, 1.35, -7.2)
		cam.look_at_from_position(Vector3(0.0, 1.35, -7.2), Vector3(0.0, 0.72, -1.6), Vector3.UP)
		root.add_child(cam)
		cam.current = true
		await process_frame
		await process_frame

		# Braking must come through the CONTROLLER's own input path — it
		# rewrites the visual's telemetry every physics frame. The handbrake
		# lights the brake lamps from standstill (like a held footbrake).
		await _shot("tail_%s_rest.png" % car[1])
		ctrl.set_control_inputs(0.0, 0.0, 0.0, true)
		await physics_frame
		await physics_frame
		await process_frame
		await _shot("tail_%s_brake.png" % car[1])
		ctrl.set_control_inputs(0.0, 0.0, 0.0, false)
		ctrl.toggle_headlights()
		await physics_frame
		await physics_frame
		await process_frame
		await _shot("tail_%s_run.png" % car[1])

		cam.queue_free()
		veh.queue_free()
		for _f in range(4):
			await physics_frame
	print("TAIL CLOSEUP DONE")
