extends SceneTree

## Renders short review clips of the 2026-12-01 changes (frames only; the shell script
## `qa/make_videos.sh` encodes them with ffmpeg).
##
##   xvfb-run -a godot --path . --script res://qa/capture_videos.gd -- --clip=rail
##   xvfb-run -a godot --path . --script res://qa/capture_videos.gd -- --clip=map
##   xvfb-run -a godot --path . --script res://qa/capture_videos.gd -- --clip=colliders
##
## Frames land in /tmp/k2frames/<clip>/%05d.png at 30 fps.

const FRAMES_ROOT := "/tmp/k2frames/"
const FPS := 30
const SIZE := Vector2i(1280, 720)

var _shot_index := 0
var _clip := ""


func _initialize() -> void:
	_run.call_deferred()


func _parse_args() -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--clip="):
			return a.substr(7)
	return "rail"


func _run() -> void:
	_clip = _parse_args()
	DirAccess.make_dir_recursive_absolute(FRAMES_ROOT + _clip)
	DisplayServer.window_set_size(SIZE)
	root.size = SIZE
	SettingsManager.load_settings()
	SettingsManager.graphics_tier = 1
	match _clip:
		"rail":
			await _clip_rail()
		"map":
			await _clip_map()
		"colliders":
			_clip = "colliders_v1"
			DirAccess.make_dir_recursive_absolute(FRAMES_ROOT + _clip)
			await _clip_colliders("v1")
			_clip = "colliders_v2"
			_shot_index = 0
			DirAccess.make_dir_recursive_absolute(FRAMES_ROOT + _clip)
			await _clip_colliders("v2")
			_clip = "colliders"
	print("== %s frames written: %d" % [_clip, _shot_index])
	quit(0)


## Renders and stores the current viewport.
func _grab() -> void:
	RenderingServer.viewport_set_update_mode(root.get_viewport_rid(), RenderingServer.VIEWPORT_UPDATE_ALWAYS)
	await process_frame
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	var path := "%s%s/%05d.png" % [FRAMES_ROOT, _clip, _shot_index]
	img.save_png(path)
	_shot_index += 1


# --------------------------------------------------------------------------- garage rail
func _clip_rail() -> void:
	var menu = (load("res://scenes/ui/main_menu.tscn") as PackedScene).instantiate()
	root.add_child(menu)
	for _i in range(20):
		await process_frame
	menu.call("open_garage")
	for _i in range(12):
		await process_frame
	menu.call("set_garage_tab", 0)
	for _i in range(30):
		await process_frame

	var car := menu.find_child("VehicleCarousel", true, false) as VehicleCarousel

	# 1. Hold on the first car so the layout reads.
	for _i in range(12):
		await _grab()

	# 2. A real finger drag: press, move in steps, release. Shot between the steps so the
	#    strip is caught mid-drag — this is the gesture the owner could not perform before.
	var mid := Vector2(car.size.x * 0.5, car.size.y * 0.5)
	var touch := InputEventScreenTouch.new()
	touch.index = 0
	touch.pressed = true
	touch.position = mid
	car.feed_event(touch)
	var pos := mid
	for _i in range(6):
		pos.x += 26.0
		var drag := InputEventScreenDrag.new()
		drag.index = 0
		drag.position = pos
		drag.relative = Vector2(26.0, 0.0)
		car.feed_event(drag)
		for _j in range(2):
			await _grab()
	var up := InputEventScreenTouch.new()
	up.index = 0
	up.pressed = false
	up.position = pos
	car.feed_event(up)
	for _i in range(10):
		await _grab()

	# 3. Walk the strip car by car.
	for step in range(6):
		menu.call("_step_car", 1)
		for _i in range(9):
			await _grab()
	# 4. And back two cars.
	for step in range(2):
		menu.call("_step_car", -1)
		for _i in range(9):
			await _grab()
	menu.queue_free()
	await process_frame


# ---------------------------------------------------------------------- shared map helpers
func _make_world() -> Node3D:
	var map := (load("res://scenes/map/depot_map.tscn") as PackedScene).instantiate()
	root.add_child(map)
	var cam := Camera3D.new()
	cam.name = "ClipCam"
	cam.fov = 55.0
	cam.far = 700.0
	root.add_child(cam)
	cam.current = true
	return map


func _spawn_car(map: Node3D) -> Node3D:
	var idx := posmod(SettingsManager.selected_vehicle_index, VehicleCatalog.get_count())
	var entry := VehicleCatalog.get_entry(idx)
	var ps := load(str(entry["vehicle_scene"])) as PackedScene
	if ps == null:
		return null
	var car := ps.instantiate() as Node3D
	map.add_child(car)
	car.set("read_desktop_input", false)
	var tf: Transform3D = map.call("get_spawn_transform")
	tf.origin += Vector3(0.0, 0.8, 0.0)
	car.global_transform = tf
	return car


# ----------------------------------------------------------------------------- map clip
func _clip_map() -> void:
	var map := _make_world()
	var cam := root.get_node("ClipCam") as Camera3D
	await process_frame
	await process_frame

	# 1. Top-down flyover of the whole yard, slowly zooming in and rotating.
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	for i in range(120):
		var t := float(i) / 119.0
		cam.size = lerpf(470.0, 210.0, t)
		var a := deg_to_rad(-12.0 * t)
		var r := 40.0 * t
		cam.position = Vector3(sin(a) * r, 320.0, -60.0 + cos(a) * r)
		cam.rotation_degrees = Vector3(-90.0, 0.0, deg_to_rad(18.0 * t))
		await process_frame
		await _grab()

	# 2. Low drive through the yard: colliders follow the art now, so containers stop the
	#    car and kerbs do not.
	cam.projection = Camera3D.PROJECTION_PERSPECTIVE
	cam.rotation = Vector3.ZERO
	var car := _spawn_car(map)
	for _i in range(20):
		await physics_frame
	for i in range(150):
		var throttle := 1.0 if i < 110 else 0.0
		var steer := 0.35 if i > 45 and i < 95 else 0.0
		car.call("set_control_inputs", throttle, 0.0 if i < 110 else 0.6, steer, false)
		await physics_frame
		await physics_frame
		var back: Vector3 = -car.global_transform.basis.z * 8.0 + Vector3(0.0, 2.8, 0.0)
		cam.position = car.global_position + back
		cam.look_at(car.global_position + Vector3(0.0, 1.0, 0.0), Vector3.UP)
		await _grab()
	map.queue_free()
	await process_frame


# --------------------------------------------------------------- collider plan overlays
func _clip_colliders(plan: String) -> void:
	var path := "res://assets/map/obstacles.json" if plan == "v1" else "res://assets/map/obstacles_v2.json"
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	var boxes: Array = (parsed as Dictionary).get("boxes", []) if typeof(parsed) == TYPE_DICTIONARY else []
	var map := (load("res://scenes/map/depot_map.tscn") as PackedScene).instantiate()
	root.add_child(map)
	await process_frame
	await process_frame
	var obstacles := map.get_node_or_null("MapObstacles")
	if obstacles != null:
		obstacles.visible = false
	(map.get_node("MapModel") as Node3D).visible = false
	var ground := map.get_node_or_null("GroundPlate") as Node3D
	if ground != null:
		ground.visible = false
	RenderingServer.set_default_clear_color(Color(0.04, 0.05, 0.07))

	var yard_y := float(map.call("yard_height"))
	var mesh := BoxMesh.new()
	mesh.size = Vector3.ONE
	var red := StandardMaterial3D.new()
	red.albedo_color = Color(0.93, 0.18, 0.14)
	red.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var amber := StandardMaterial3D.new()
	amber.albedo_color = Color(1.0, 0.70, 0.12)
	amber.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var holder := Node3D.new()
	map.add_child(holder)
	for b in boxes:
		var top := float(b["top"]) if b.has("top") else yard_y + 4.0
		var h := maxf(0.05, top - yard_y)
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.material_override = red if h >= 1.2 else amber
		mi.position = Vector3((float(b["x0"]) + float(b["x1"])) * 0.5, yard_y + h * 0.5,
			(float(b["z0"]) + float(b["z1"])) * 0.5)
		mi.scale = Vector3(float(b["x1"]) - float(b["x0"]), h, float(b["z1"]) - float(b["z0"]))
		holder.add_child(mi)

	var cam := Camera3D.new()
	cam.far = 900.0
	root.add_child(cam)
	cam.current = true
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	for i in range(60):
		var t := float(i) / 59.0
		cam.size = lerpf(480.0, 330.0, t)
		cam.position = Vector3(0.0, 320.0, 0.0)
		cam.rotation_degrees = Vector3(-90.0, 0.0, deg_to_rad(-14.0 * t))
		await process_frame
		await _grab()
	map.queue_free()
	await process_frame
