extends SceneTree

## Reference frames of the FREE-DRIVE depot map (scenes/map/depot_map.tscn), used
## as the owner's approved lighting reference. Framed like the race chase camera
## (6.4 m back, 2.55 m up, 58 deg) so the comparison is apples to apples.
##   xvfb-run -a godot --path . --rendering-driver opengl3 --resolution 960x540 \
##     --script res://qa/k2g_caps_depot.gd -- --out=/abs/dir

var _out := ""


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


func _run() -> void:
	var s := (load("res://scenes/map/depot_map.tscn") as PackedScene).instantiate() as Node3D
	root.add_child(s)
	for i in range(40):
		await process_frame
	var sp := s.get_node_or_null("SpawnPoint") as Marker3D
	var tf: Transform3D = sp.global_transform if sp != null else Transform3D.IDENTITY
	var fwd := -tf.basis.z
	fwd.y = 0.0
	fwd = fwd.normalized()
	var c := Camera3D.new()
	c.fov = 58.0
	c.near = 0.05
	c.far = 4000.0
	root.add_child(c)
	# chase framing, identical numbers to the race camera profile
	c.global_position = tf.origin - fwd * 6.4 + Vector3.UP * 2.55
	c.look_at(tf.origin + fwd * 6.0 + Vector3.UP * 1.05, Vector3.UP)
	c.current = true
	await _shot("depot_chase_forward")
	# and a 40 m look-back at the yard from the same road
	c.global_position = tf.origin + fwd * 25.0 + Vector3.UP * 2.2
	c.look_at(tf.origin + Vector3.UP * 1.2, Vector3.UP)
	await _shot("depot_chase_back")
	quit(0)
