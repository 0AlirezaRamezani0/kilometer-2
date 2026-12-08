extends SceneTree

## Renders the collision plan as translucent volumes over the art, top-down, so the
## difference between the legacy 4 m survey and the art-derived plan is visible:
##   xvfb-run -a godot --path . --script res://qa/capture_collider_overlay.gd
## Output: reports/screenshots/colliders_v1.png / colliders_v2.png
##
## Red = a wall at least 1.2 m tall (something you must drive around).
## Amber = a low step under 1.2 m (a kerb, drivable-ish, and the whole point of v2).

const OUT := "res://reports/screenshots/"
const V1 := "res://assets/map/obstacles.json"
const V2 := "res://assets/map/obstacles_v2.json"


func _initialize() -> void:
	await _run()
	quit(0)


func _boxes_from(path: String) -> Array:
	if not FileAccess.file_exists(path):
		return []
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if typeof(parsed) != TYPE_DICTIONARY:
		return []
	return (parsed as Dictionary).get("boxes", [])


func _render(tag: String, boxes: Array, yard_y: float, fallback_top: float, hide_art: bool = false) -> void:
	var map := (load("res://scenes/map/depot_map.tscn") as PackedScene).instantiate()
	root.add_child(map)
	await process_frame
	await process_frame
	# Hide the map's own collision so only the overlay volumes are visible.
	var obstacles := map.get_node_or_null("MapObstacles")
	if obstacles != null:
		obstacles.visible = false
	if hide_art:
		# Collision silhouettes on their own: with the art visible a 30 % tint over a
		# bright yard is unreadable, and the point is the *shape* of the collision.
		(map.get_node("MapModel") as Node3D).visible = false
		var ground := map.get_node_or_null("GroundPlate") as Node3D
		if ground != null:
			ground.visible = false
		RenderingServer.set_default_clear_color(Color(0.05, 0.06, 0.08))

	var red := StandardMaterial3D.new()
	red.albedo_color = Color(0.95, 0.16, 0.12, 1.0 if hide_art else 0.30)
	red.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	red.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	red.cull_mode = BaseMaterial3D.CULL_DISABLED
	var amber := StandardMaterial3D.new()
	amber.albedo_color = Color(1.0, 0.72, 0.10, 1.0 if hide_art else 0.34)
	amber.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	amber.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	amber.cull_mode = BaseMaterial3D.CULL_DISABLED

	var holder := Node3D.new()
	holder.name = "ColliderOverlay"
	map.add_child(holder)
	var mesh := BoxMesh.new()
	mesh.size = Vector3.ONE
	var tall_mi := MeshInstance3D.new()
	tall_mi.mesh = mesh
	tall_mi.material_override = red
	var low_mi := MeshInstance3D.new()
	low_mi.mesh = mesh
	low_mi.material_override = amber
	# Multimesh would be faster but a few thousand boxes render fine offscreen.
	var count_tall := 0
	var count_low := 0
	for b in boxes:
		var top := float(b["top"]) if b.has("top") else yard_y + fallback_top
		var h := maxf(0.05, top - yard_y)
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.material_override = red if h >= 1.2 else amber
		mi.position = Vector3((float(b["x0"]) + float(b["x1"])) * 0.5, yard_y + h * 0.5, (float(b["z0"]) + float(b["z1"])) * 0.5)
		mi.scale = Vector3(float(b["x1"]) - float(b["x0"]), h, float(b["z1"]) - float(b["z0"]))
		holder.add_child(mi)
		if h >= 1.2:
			count_tall += 1
		else:
			count_low += 1

	var cam := Camera3D.new()
	cam.far = 900.0
	root.add_child(cam)
	cam.current = true
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 470.0
	cam.position = Vector3(0.0, 320.0, 0.0)
	cam.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	RenderingServer.viewport_set_update_mode(root.get_viewport_rid(), RenderingServer.VIEWPORT_UPDATE_ALWAYS)
	for _i in range(4):
		await process_frame
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	var err := img.save_png(ProjectSettings.globalize_path(OUT + "colliders_%s.png" % tag))
	print("Captured: colliders_%s.png (err=%d)  boxes=%d  walls=%d  low=%d"
		% [tag, err, boxes.size(), count_tall, count_low])
	cam.queue_free()
	map.queue_free()
	await process_frame
	await process_frame


func _run() -> void:
	DisplayServer.window_set_size(Vector2i(1600, 1000))
	root.size = Vector2i(1600, 1000)
	SettingsManager.load_settings()
	SettingsManager.graphics_tier = 1
	await _render("v1", _boxes_from(V1), 0.063, 4.0, true)
	await _render("v2", _boxes_from(V2), 0.063, 4.0, true)
