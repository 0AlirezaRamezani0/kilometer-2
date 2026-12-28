extends SceneTree

## Lighting candidate sheet. Renders the same two race views under three grades so
## the owner can point at the one that matches what he wants, instead of the agent
## guessing again. Profile "A" is what 0.3.5 H ships; "B" copies the free-drive
## depot grade (pale haze, low saturation); "C" is the middle.
##   xvfb-run -a godot --path . --rendering-driver opengl3 --resolution 960x540 \
##     --script res://qa/k2g_light_variants.gd -- --out=/abs/dir

var _out := ""
var _race: Node3D
var _env: Environment
var _sun: DirectionalLight3D
var _fill: DirectionalLight3D


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.substr(6)
	DirAccess.make_dir_recursive_absolute(_out)
	call_deferred("_run")


func _shot(n: String) -> void:
	for i in range(3):
		await process_frame
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	print("SHOT ", img.save_png(_out.path_join(n + ".png")), " ", n)


func _apply(profile: String) -> void:
	var p := profile.to_upper()
	# base = the 0.3.5 H values, then per-profile overrides
	_env.adjustment_enabled = false
	_env.fog_depth_begin = 90.0
	_env.fog_depth_end = 1650.0
	_env.fog_depth_curve = 1.3
	_env.fog_light_color = Color(0.784, 0.804, 0.827)
	_env.ambient_light_energy = 0.66
	_env.ambient_light_sky_contribution = 0.72
	_env.tonemap_exposure = 0.66
	_sun.light_energy = 1.00
	_sun.shadow_opacity = 0.55
	_fill.light_energy = 0.20
	var sky := _env.sky.sky_material as ProceduralSkyMaterial
	sky.sky_top_color = Color(0.267, 0.443, 0.678)
	sky.sky_horizon_color = Color(0.722, 0.749, 0.780)
	if p == "B":
		_env.fog_depth_begin = 45.0
		_env.fog_depth_end = 1100.0
		_env.fog_depth_curve = 1.1
		_env.ambient_light_energy = 0.86
		_env.ambient_light_sky_contribution = 0.82
		_env.tonemap_exposure = 0.70
		_sun.light_energy = 0.88
		_sun.shadow_opacity = 0.42
		_fill.light_energy = 0.30
		sky.sky_top_color = Color(0.345, 0.470, 0.650)
		sky.sky_horizon_color = Color(0.780, 0.800, 0.820)
		_env.adjustment_enabled = true
		_env.adjustment_brightness = 1.02
		_env.adjustment_contrast = 0.92
		_env.adjustment_saturation = 0.72
	elif p == "D":
		_env.fog_depth_begin = 45.0
		_env.fog_depth_end = 1100.0
		_env.fog_depth_curve = 1.1
		_env.ambient_light_energy = 0.70
		_env.ambient_light_sky_contribution = 0.80
		_env.tonemap_exposure = 0.60
		_sun.light_energy = 0.86
		_sun.shadow_opacity = 0.42
		_fill.light_energy = 0.26
		sky.sky_top_color = Color(0.345, 0.470, 0.650)
		sky.sky_horizon_color = Color(0.780, 0.800, 0.820)
		_env.adjustment_enabled = true
		_env.adjustment_brightness = 1.00
		_env.adjustment_contrast = 0.93
		_env.adjustment_saturation = 0.76
	elif p == "C":
		_env.fog_depth_begin = 70.0
		_env.fog_depth_end = 1350.0
		_env.ambient_light_energy = 0.76
		_env.ambient_light_sky_contribution = 0.78
		_env.tonemap_exposure = 0.68
		_sun.light_energy = 0.94
		_sun.shadow_opacity = 0.48
		_fill.light_energy = 0.25
		sky.sky_top_color = Color(0.310, 0.455, 0.665)
		sky.sky_horizon_color = Color(0.752, 0.775, 0.800)
		_env.adjustment_enabled = true
		_env.adjustment_brightness = 1.01
		_env.adjustment_contrast = 0.96
		_env.adjustment_saturation = 0.86


func _cam(pos: Vector3, look: Vector3, fov: float) -> Camera3D:
	var c := Camera3D.new()
	c.fov = fov
	c.near = 0.05
	c.far = 6000.0
	root.add_child(c)
	c.global_position = pos
	c.look_at(look, Vector3.UP)
	c.current = true
	return c


func _run() -> void:
	_race = (load("res://scenes/race/rio_race.tscn") as PackedScene).instantiate() as Node3D
	_race.set("test_mode", false)
	root.add_child(_race)
	var w := 0
	while not bool(_race.get("built")) and w < 4000:
		await process_frame
		w += 1
	var rig := _race.get_node_or_null("VehicleCameraRig") as Node
	if rig != null:
		rig.queue_free()
		_race.set("_camera_rig", null)
	var hud := _race.get("_hud") as CanvasLayer
	if hud != null:
		hud.visible = false
	for r in (_race.get("racers") as Array):
		var v := r["vehicle"] as SaipaVehicleController
		if v != null:
			v.freeze = true
	_race.call("reset_race")
	for i in range(6):
		await process_frame
	_env = (_race.get_node("Environment") as WorldEnvironment).environment
	_sun = _race.get_node("Sun") as DirectionalLight3D
	_fill = _race.get_node("SkyFill") as DirectionalLight3D
	var player: Node3D = null
	for r in (_race.get("racers") as Array):
		if bool(r["is_player"]):
			player = r["vehicle"] as Node3D
	for prof in ["A", "B", "D"]:
		_apply(prof)
		for i in range(3):
			await process_frame
		var pose := RioTrackData.pose_at(1290.0, 0.0)
		var f := -pose.basis.z
		f.y = 0.0
		f = f.normalized()
		var c1 := _cam(pose.origin - f * 9.0 + Vector3.UP * 3.2, pose.origin + f * 30.0 + Vector3.UP * 2.0, 64.0)
		await _shot("v%s_boulevard" % prof)
		c1.queue_free()
		var prow: Dictionary = RioTrackData.nearest_on_track(player.global_position, 1066.0)
		var pright: Vector3 = prow["right"]
		var eye: Vector3 = player.global_position - pright * 7.0 + Vector3.UP * 2.0
		var c2 := _cam(eye, player.global_position + Vector3.UP * 0.5, 46.0)
		await _shot("v%s_cars" % prof)
		c2.queue_free()
	quit(0)
