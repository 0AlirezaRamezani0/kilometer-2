extends SceneTree

## Driver-POV captures of ramps r6 (s~124), r14 (s~492), r1 (s~25) to confirm
## face orientation before collider design.

var _out := ""

func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.substr(6)
	if _out.is_empty():
		push_error("Pass -- --out=/absolute/directory")
		quit(2)
		return
	DirAccess.make_dir_recursive_absolute(_out)
	await _run()
	quit(0)

func _frames(n: int) -> void:
	for _i in range(n):
		await process_frame

func _shot(path: String) -> void:
	await _frames(3)
	var img: Image = root.get_texture().get_image()
	img.save_png(path)
	print("SHOT ", path)

func _run() -> void:
	var we := WorldEnvironment.new()
	var env := Environment.new()
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.25, 0.45, 0.75)
	sky_mat.sky_horizon_color = Color(0.75, 0.82, 0.9)
	sky_mat.ground_bottom_color = Color(0.3, 0.28, 0.25)
	sky_mat.ground_horizon_color = Color(0.75, 0.82, 0.9)
	sky.sky_material = sky_mat
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.background_mode = Environment.BG_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	we.environment = env
	root.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-52.0, -35.0, 0.0)
	sun.light_energy = 1.15
	sun.shadow_enabled = true
	root.add_child(sun)
	var packed := load("res://assets/race/gauntlet.glb") as PackedScene
	var track := packed.instantiate() as Node3D
	track.scale = Vector3.ONE * GauntletTrackData.TRACK_SCALE
	root.add_child(track)
	await _frames(6)
	GauntletCollisionBuilder.hide_sky_shells(track)
	var cam := Camera3D.new()
	cam.fov = 62.0
	root.add_child(cam)
	cam.current = true
	var car_packed := load("res://scenes/vehicle/saipa_pride_vehicle.tscn") as PackedScene
	var views: Array = [
		["c51", 39.0, 51.0], ["c104", 92.0, 104.0], ["c500", 488.0, 501.0],
	]
	for v in views:
		var label: String = str(v[0])
		var s_cam: float = float(v[1])
		var s_tgt: float = float(v[2])
		var car := car_packed.instantiate() as VehicleBody3D
		root.add_child(car)
		car.freeze = true
		car.global_transform = GauntletTrackData.pose_at(fmod(s_cam + 4.0, GauntletTrackData.track_length()), 0.0)
		var frc: Dictionary = GauntletTrackData.point_at(s_cam)
		var frt: Dictionary = GauntletTrackData.point_at(s_tgt)
		cam.global_position = (frc["point"] as Vector3) + Vector3(0.0, 2.6, 0.0)
		cam.look_at((frt["point"] as Vector3) + Vector3(0.0, 1.0, 0.0), Vector3.UP)
		await _shot(_out + "/" + label + "_driver.png")
		var frs: Dictionary = GauntletTrackData.point_at(s_tgt + 3.0)
		cam.global_position = (frs["point"] as Vector3) + (frs["right"] as Vector3) * 12.0 + Vector3(0.0, 5.0, 0.0)
		cam.look_at((frt["point"] as Vector3) + Vector3(0.0, 0.8, 0.0), Vector3.UP)
		await _shot(_out + "/" + label + "_side.png")
		car.queue_free()
		await _frames(2)
	print("RAMPS CAPTURE DONE")
