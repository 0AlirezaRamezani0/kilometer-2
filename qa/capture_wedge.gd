extends SceneTree

## Track-only chase views at every 2nd centreline station, to identify the
## bright white wedge on the road in the owner's race screenshot.
## Run: xvfb-run -a -s "-screen 0 1920x1080x24" godot --path . \
##   --rendering-driver opengl3 --resolution 960x540 \
##   --script res://qa/capture_wedge.gd -- --out=/abs/dir [--hide=A,B]

var _out := ""
var _hide: Array[String] = []


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.substr(6)
		elif a.begins_with("--hide="):
			for n in a.substr(7).split(","):
				if n != "":
					_hide.append(n)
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
	root.add_child(track)
	await _frames(6)
	GauntletCollisionBuilder.hide_sky_shells(track)
	if not _hide.is_empty():
		var stack: Array[Node] = [track]
		while not stack.is_empty():
			var n: Node = stack.pop_back()
			if n is MeshInstance3D and _hide.has(n.name):
				(n as MeshInstance3D).visible = false
				print("HID ", n.name)
			for c in n.get_children():
				stack.append(c)

	var cam := Camera3D.new()
	cam.fov = 68.0
	root.add_child(cam)
	cam.current = true

	var samples := GauntletTrackData.centreline_points()
	for si in range(0, samples.size(), 2):
		var c: Vector3 = samples[si]
		var nxt: Vector3 = samples[(si + 1) % samples.size()]
		var prv: Vector3 = samples[(si + samples.size() - 1) % samples.size()]
		var tan := (nxt - prv)
		tan.y = 0.0
		tan = tan.normalized()
		cam.global_position = c - tan * 9.0 + Vector3.UP * 3.4
		cam.look_at(c + tan * 26.0 + Vector3.UP * 0.4, Vector3.UP)
		await _frames(5)
		await RenderingServer.frame_post_draw
		var img := root.get_texture().get_image()
		var path := _out.path_join("station_%02d.png" % si)
		var err := img.save_png(path)
		print("SHOT ", path, " err=", err)
	print("WEDGE CAPTURE COMPLETE")
