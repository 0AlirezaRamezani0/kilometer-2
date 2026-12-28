extends SceneTree

## Per-vehicle gameplay evidence capture (real Jolt driving on a flat arena):
## spawns the catalog vehicle, drives it with set_control_inputs through a
## gentle S-curve with a follow camera, then captures a collider-debug frame.
## Run (xvfb): godot --path . --rendering-driver opengl3 --resolution 1280x720 \
##   --script res://qa/capture_migration_gameplay.gd -- --veh=3 --out=/abs/dir

var _out := ""
var _veh := 3

const SLUGS := {3: "pars_tu5", 4: "206_sd", 5: "dena_plus", 0: "sport_pride", 1: "tara", 2: "megan"}

func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.substr(6)
		elif a.begins_with("--veh="):
			_veh = int(a.substr(6))
	if _out.is_empty():
		push_error("Pass -- --out=/absolute/dir --veh=N")
		quit(2)
		return
	DirAccess.make_dir_recursive_absolute(_out)
	call_deferred("_run")

func _shot(file_name: String) -> void:
	var img := root.get_texture().get_image()
	var path := _out.path_join(file_name + ".png")
	var err := img.save_png(path)
	print("SHOT ", path, " err=", err)

func _run() -> void:
	var entry := VehicleCatalog.get_entry(_veh)
	var slug := str(SLUGS.get(_veh, "veh%d" % _veh))
	# environment + light
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.45, 0.62, 0.85)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.75, 0.8, 0.9)
	env.ambient_light_energy = 0.7
	we.environment = env
	root.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-52, 35, 0)
	sun.light_energy = 1.1
	root.add_child(sun)
	# flat arena floor
	var floor_body := StaticBody3D.new()
	var fshape := CollisionShape3D.new()
	var fbox := BoxShape3D.new()
	fbox.size = Vector3(80, 1, 80)
	fshape.shape = fbox
	fshape.position = Vector3(0, -0.5, 0)
	floor_body.add_child(fshape)
	root.add_child(floor_body)
	# grid helper stripes so motion reads in stills
	for gx in range(-2, 3):
		var stripe := MeshInstance3D.new()
		var quad := QuadMesh.new()
		quad.size = Vector2(0.18, 80)
		quad.orientation = QuadMesh.FACE_Y
		stripe.mesh = quad
		var sm := StandardMaterial3D.new()
		sm.albedo_color = Color(0.9, 0.9, 0.9)
		sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		stripe.material_override = sm
		stripe.position = Vector3(float(gx) * 8.0, 0.02, 0)
		root.add_child(stripe)
	# vehicle
	var packed := load(str(entry["vehicle_scene"])) as PackedScene
	var car := packed.instantiate() as SaipaVehicleController
	car.read_desktop_input = false
	root.add_child(car)
	car.global_transform = Transform3D(Basis.IDENTITY, Vector3(0, 1.2, -14))
	var cam := Camera3D.new()
	cam.fov = 55.0
	root.add_child(cam)
	cam.current = true
	var cam_off := Vector3(3.6, 1.9, -6.2)
	# settle
	for k in range(45):
		await physics_frame
	# drive an S-curve
	car.set_control_inputs(0.85, 0.0, 0.30, false)
	var shot_done := false
	for tick in range(210):
		await physics_frame
		if tick == 90:
			car.set_control_inputs(0.85, 0.0, -0.30, false)
		if tick == 150:
			car.set_control_inputs(0.7, 0.0, 0.0, false)
		var yaw := car.global_transform.basis.get_euler().y
		cam.global_position = car.global_position + Basis(Vector3.UP, yaw) * cam_off
		var fwd: Vector3 = car.global_transform.basis.z
		cam.look_at(car.global_position + Vector3.UP * 0.7 + fwd * 2.0, Vector3.UP)
		if tick == 120 and not shot_done:
			shot_done = true
			_shot("gameplay_" + slug)
	car.set_control_inputs(0.0, 0.0, 0.0, false)
	for k in range(30):
		await physics_frame
	# debug overlay: translucent volumes traced from the real collision shapes
	for node_name in ["CollisionLowerHull", "CollisionUpperCabin"]:
		var cs := car.get_node_or_null(node_name) as CollisionShape3D
		if cs != null and cs.shape is BoxShape3D:
			var mi2 := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = (cs.shape as BoxShape3D).size
			mi2.mesh = bm
			var mat2 := StandardMaterial3D.new()
			mat2.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			mat2.albedo_color = Color(1.0, 0.25, 0.15, 0.35)
			mat2.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			mat2.cull_mode = BaseMaterial3D.CULL_DISABLED
			mi2.material_override = mat2
			mi2.position = cs.position
			car.add_child(mi2)
	for wname in ["WheelFL", "WheelFR", "WheelRL", "WheelRR"]:
		var wnode := car.get_node_or_null(wname) as Node3D
		if wnode != null:
			var smi := MeshInstance3D.new()
			var sph := SphereMesh.new()
			sph.radius = 0.09
			sph.height = 0.18
			smi.mesh = sph
			var smat := StandardMaterial3D.new()
			smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			smat.albedo_color = Color(0.2, 0.9, 1.0)
			smi.material_override = smat
			smi.position = wnode.position
			car.add_child(smi)
	var yaw2 := car.global_transform.basis.get_euler().y
	cam.global_position = car.global_position + Basis(Vector3.UP, yaw2) * Vector3(4.4, 3.0, -6.8)
	cam.look_at(car.global_position + Vector3.UP * 0.6, Vector3.UP)
	for k in range(8):
		await process_frame
	_shot("debug_colliders_" + slug)
	print("GAMEPLAY CAPTURE DONE veh=", _veh, " id=", str(entry["id"]))
	quit(0)
