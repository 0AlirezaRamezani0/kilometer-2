extends SceneTree

## Diagnostic: which mesh draws the large flat white surface over the bay seen in
## the group shot? Instantiates the package alone at the racing offset, puts a
## camera on the same centreline pose the group capture uses, screenshots, then
## hides one Render/* mesh at a time and reports the pixel change inside the
## region that is white in the reference frame.
##
## Run:
##   xvfb-run -a godot --path . --resolution 1280x720 \
##     --script res://qa/probe_white_slab.gd

var _cam: Camera3D
var _track: Node3D
const REGION := Rect2i(180, 300, 320, 90)   # the white band, in 1280x720


func _initialize() -> void:
	call_deferred("_run")


func _region_mean(img: Image) -> Color:
	var total := Color(0, 0, 0, 0)
	var n := 0
	for y in range(REGION.position.y, REGION.end.y):
		for x in range(REGION.position.x, REGION.end.x):
			total += img.get_pixel(x, y)
			n += 1
	return total / float(n)


func _shot() -> Image:
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	return root.get_viewport().get_texture().get_image()


func _run() -> void:
	RioTrackData._ensure()
	_track = (load("res://assets/race/rio_package/rio_track.glb") as PackedScene).instantiate()
	_track.position = Vector3(0, RioTrackData.MAP_Y_OFFSET, 0)
	root.add_child(_track)

	var cam_pose := RioTrackData.pose_at(1002.0, 0.0)
	var target := RioTrackData.pose_at(1028.0, 0.0).origin + Vector3.UP * 0.8
	_cam = Camera3D.new()
	_cam.fov = 60.0
	_cam.near = 0.05
	_cam.far = 4000.0
	root.add_child(_cam)
	_cam.global_position = cam_pose.origin + Vector3.UP * 6.5
	_cam.look_at(target, Vector3.UP)
	_cam.current = true

	var base: Image = await _shot()
	print("BASE region_mean=", _region_mean(base))
	base.save_png("/tmp/white_slab_base.png")

	var render := _track.get_node_or_null("Rio_Track/Render") as Node3D
	if render == null:
		print("no Render node")
		quit(0)
		return
	for child in render.get_children():
		var mi := child as MeshInstance3D
		if mi != null:
			mi.visible = false
	await process_frame
	var no_render: Image = await _shot()
	print("ALL_RENDER_HIDDEN region_mean=", _region_mean(no_render))
	no_render.save_png("/tmp/white_slab_norender.png")

	for child in render.get_children():
		var mi2 := child as MeshInstance3D
		if mi2 == null:
			continue
		mi2.visible = true
		await process_frame
		var img: Image = await _shot()
		# bbox of pixels that this mesh changes relative to "everything hidden"
		var x0 := 99999
		var y0 := 99999
		var x1 := -1
		var y1 := -1
		var changed := 0
		for y in range(0, no_render.get_height(), 4):
			for x in range(0, no_render.get_width(), 4):
				var a := no_render.get_pixel(x, y)
				var b := img.get_pixel(x, y)
				if absf(a.r - b.r) + absf(a.g - b.g) + absf(a.b - b.b) > 0.02:
					changed += 1
					x0 = mini(x0, x); y0 = mini(y0, y); x1 = maxi(x1, x); y1 = maxi(y1, y)
		print("MESH %-22s pixels_changed=%5d bbox=(%d,%d)-(%d,%d)" % [str(child.name), changed * 16, x0, y0, x1, y1])
		img.save_png("/tmp/slab_only_%s.png" % str(child.name))
		mi2.visible = false
	print("PROBE_WHITE_SLAB_DONE")
	quit(0)
