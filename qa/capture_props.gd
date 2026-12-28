extends SceneTree

## Close-up captures of on-road props (crates/traps) at the scaled track:
## chase + side views at 6 target s positions, with a frozen car visual for scale.
## Run: xvfb-run -a -s "-screen 0 1920x1080x24" godot --path . \
##   --rendering-driver opengl3 --resolution 960x540 \
##   --script res://qa/capture_props.gd -- --out=/abs/dir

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

func _frame_at(s: float) -> Dictionary:
	var pts: Array = GauntletTrackData.centreline_points()
	var total: float = GauntletTrackData.track_length()
	var f: float = fmod(s, total) / total * float(pts.size())
	var i0: int = int(floor(f)) % pts.size()
	var i1: int = (i0 + 1) % pts.size()
	var t: float = f - floor(f)
	var p0: Vector3 = pts[i0]
	var p1: Vector3 = pts[i1]
	var point: Vector3 = p0.lerp(p1, t)
	var ahead: Vector3 = pts[(i0 + 2) % pts.size()]
	var behind: Vector3 = pts[(i0 + pts.size() - 2) % pts.size()]
	var tan: Vector3 = ahead - behind
	tan.y = 0.0
	tan = tan.normalized()
	var right: Vector3 = tan.cross(Vector3.UP).normalized()
	return {"point": point, "tangent": tan, "right": right}

func _shot(viewport: Viewport, path: String) -> void:
	await _frames(3)
	var img: Image = viewport.get_texture().get_image()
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

	var targets: Array = [
		["c1", 50.4], ["c2", 118.0], ["c3", 195.9],
		["c5", 501.5], ["spA", 388.2], ["spB", 1003.0],
	]
	for tg in targets:
		var label: String = str(tg[0])
		var s: float = float(tg[1])
		var fr: Dictionary = _frame_at(s)
		var p: Vector3 = fr["point"]
		var tan: Vector3 = fr["tangent"]
		var right: Vector3 = fr["right"]
		# frozen car visual 9 m before the target, for scale
		var car := car_packed.instantiate() as VehicleBody3D
		root.add_child(car)
		car.freeze = true
		car.global_position = p - tan * 9.0 + Vector3(0.0, 1.2, 0.0)
		car.global_transform.basis = Basis.looking_at(tan, Vector3.UP)
		# chase cam
		cam.global_position = p - tan * 15.0 + Vector3(0.0, 3.4, 0.0)
		cam.look_at(p + tan * 4.0 + Vector3(0.0, 0.6, 0.0), Vector3.UP)
		await _shot(root, _out + "/" + label + "_chase.png")
		# side cam
		cam.global_position = p + right * 11.0 - tan * 3.0 + Vector3(0.0, 6.5, 0.0)
		cam.look_at(p + Vector3(0.0, 0.4, 0.0) - right * 1.0, Vector3.UP)
		await _shot(root, _out + "/" + label + "_side.png")
		car.queue_free()
		await _frames(2)
	print("CAPTURE PROPS DONE")
