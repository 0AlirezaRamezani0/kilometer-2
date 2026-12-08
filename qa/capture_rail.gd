extends SceneTree

## Renders the car-selection rail (garage tab 0) so the layout can be reviewed as an
## image instead of guessed at. Requires a display:
##   xvfb-run -a godot --path . --script res://qa/capture_rail.gd
## Output: res://reports/screenshots/rail_<w>x<h>.png

const OUT_DIR := "res://reports/screenshots/"


func _initialize() -> void:
	await _run()
	quit(0)


func _step(frames: int, render: bool = false) -> void:
	if not render:
		RenderingServer.viewport_set_update_mode(root.get_viewport_rid(), RenderingServer.VIEWPORT_UPDATE_DISABLED)
	for _i in range(frames):
		await physics_frame
	RenderingServer.viewport_set_update_mode(root.get_viewport_rid(), RenderingServer.VIEWPORT_UPDATE_ALWAYS)
	await process_frame
	await process_frame


func _save(filename: String) -> void:
	RenderingServer.viewport_set_update_mode(root.get_viewport_rid(), RenderingServer.VIEWPORT_UPDATE_ALWAYS)
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	var err := img.save_png(ProjectSettings.globalize_path(OUT_DIR + filename))
	print("Captured: %s (err=%d, %dx%d)" % [filename, err, img.get_width(), img.get_height()])


func _shot(size: Vector2i, tag: String, select_index: int) -> void:
	DisplayServer.window_set_size(size)
	root.size = size
	SettingsManager.load_settings()
	SettingsManager.set_selected_vehicle(select_index)
	SettingsManager.graphics_tier = 1
	var menu = (load("res://scenes/ui/main_menu.tscn") as PackedScene).instantiate()
	root.add_child(menu)
	await _step(30, true)
	menu.call("open_garage")
	await _step(20, true)
	menu.call("set_garage_tab", 0)
	await _step(40, true)
	await _save("rail_%s.png" % tag)
	# Scroll the rail to its far end without changing the selected car.
	if menu.has_method("_scroll_carousel_step"):
		for _i in range(6):
			menu.call("_scroll_carousel_step", 1)
	await _step(45, true)
	await _save("rail_%s_scrolled.png" % tag)
	menu.queue_free()
	await _step(4, false)


func _run() -> void:
	await process_frame
	await _shot(Vector2i(1280, 720), "1280x720", 0)
	await _shot(Vector2i(1600, 900), "1600x900", 5)
	await _shot(Vector2i(1920, 1080), "1920x1080", 3)
	await _shot(Vector2i(844, 390), "844x390", 1)
