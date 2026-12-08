extends SceneTree

## Regenerate `assets/ui/loading/plate_map.png` — the depot aerial shown behind
## the loading screen whenever the driving scene has no vehicle plate (LAN
## sessions, catalog fallbacks). The v0.3.2 plate depicted the retired desert
## circuit, so this replaces it with a clean in-engine «MAP V3» view: no HUD,
## no follow rig, a dedicated hero Camera3D above the yard, default car at the
## surveyed spawn for scale.
##
## Run (dev-only, NOT exported; needs a display — xvfb in CI/sandbox):
##   xvfb-run -a godot --path . --script res://tools/capture_map_plate.gd --rendering-driver opengl3
## Out: res://assets/ui/loading/plate_map.png  (1280×720, matches the plate set)

const OUT := "res://assets/ui/loading/plate_map.png"


func _initialize() -> void:
	await _run()
	quit(0)


func _frames(n: int) -> void:
	for _i in range(n):
		await process_frame


func _run() -> void:
	print("capture_map_plate: loading depot map…")
	var map: Node = (load("res://scenes/map/depot_map.tscn") as PackedScene).instantiate()
	root.add_child(map)
	await _frames(20)

	# Default car at the surveyed spawn — scale reference, like the old plate.
	print("capture_map_plate: spawning car…")
	var car: Node = (load("res://scenes/vehicle/saipa_pride_vehicle.tscn") as PackedScene).instantiate()
	map.add_child(car)
	if map.has_method("get_spawn_transform"):
		var spawn: Transform3D = map.call("get_spawn_transform")
		spawn.origin.y += 0.15
		car.global_transform = spawn
	await _frames(45)

	# Retire every 2D layer and in-scene camera so the plate is pure scenery.
	for node in root.find_children("*", "CanvasLayer", true, false):
		var layer := node as CanvasLayer
		layer.visible = false
		layer.process_mode = Node.PROCESS_MODE_DISABLED
	for node in root.find_children("*", "Camera3D", true, false):
		var c := node as Camera3D
		c.current = false
		c.process_mode = Node.PROCESS_MODE_DISABLED

	# Hero camera: oblique aerial from the south-east, looking across the
	# spawn road and the hangars toward the far wall (composition of the old
	# Blender plate: ~35° down, moderate 50 mm-ish FOV, horizon high).
	var cam := Camera3D.new()
	cam.name = "PlateCamera"
	cam.fov = 48.0
	cam.near = 0.5
	cam.far = 3000.0
	cam.position = Vector3(150.0, 78.0, -190.0)
	cam.look_at_from_position(cam.position, Vector3(10.0, 4.0, -40.0), Vector3.UP)
	root.add_child(cam)
	cam.current = true
	print("capture_map_plate: camera placed, rendering…")

	await _frames(10)
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	var err := img.save_png(ProjectSettings.globalize_path(OUT))
	print("capture_map_plate: saved %s (%dx%d) err=%d" % [
		OUT, img.get_width(), img.get_height(), err])
