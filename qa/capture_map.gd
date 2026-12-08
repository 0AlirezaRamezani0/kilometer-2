extends SceneTree

## Renders the depot map for review: one orthographic top-down of the whole yard plus
## three low chase-height views around the spawn.
##   xvfb-run -a godot --path . --script res://qa/capture_map.gd
## Output: res://reports/screenshots/map_*.png

const OUT := "res://reports/screenshots/"


func _initialize() -> void:
	await _run()
	quit(0)


func _shot(name: String) -> void:
	RenderingServer.viewport_set_update_mode(root.get_viewport_rid(), RenderingServer.VIEWPORT_UPDATE_ALWAYS)
	for _i in range(3):
		await process_frame
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	var err := img.save_png(ProjectSettings.globalize_path(OUT + name))
	print("Captured: %s (err=%d)" % [name, err])


func _run() -> void:
	DisplayServer.window_set_size(Vector2i(1600, 1000))
	root.size = Vector2i(1600, 1000)
	SettingsManager.load_settings()
	SettingsManager.graphics_tier = 2
	var map := (load("res://scenes/map/depot_map.tscn") as PackedScene).instantiate()
	root.add_child(map)
	var cam := Camera3D.new()
	cam.name = "AuditCam"
	cam.far = 900.0
	root.add_child(cam)
	cam.current = true
	await process_frame
	await process_frame

	# 1. Whole yard from above.
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 470.0
	cam.position = Vector3(0.0, 320.0, 0.0)
	cam.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	await _shot( "map_top.png")

	# 2. Closer top-down of the spawning half of the yard.
	cam.size = 170.0
	cam.position = Vector3(0.0, 200.0, -60.0)
	await _shot( "map_top_spawn.png")

	# 3. Low view from the spawn point, forward.
	cam.projection = Camera3D.PROJECTION_PERSPECTIVE
	cam.fov = 62.0
	cam.position = Vector3(0.1, 2.1, -95.0)
	cam.rotation_degrees = Vector3(-6.0, 0.0, 0.0)
	await _shot( "map_eye_spawn.png")

	# 4. Low view looking back across the yard.
	cam.position = Vector3(0.1, 6.0, 40.0)
	cam.rotation_degrees = Vector3(-12.0, 180.0, 0.0)
	await _shot( "map_eye_back.png")

	# 5. Side view of the mid-yard.
	cam.position = Vector3(120.0, 9.0, 0.0)
	cam.rotation_degrees = Vector3(-8.0, -90.0, 0.0)
	await _shot( "map_eye_side.png")
