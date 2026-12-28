extends SceneTree

## Render-isolation: hide each mesh instance overlapping the bridge1
## window one at a time and measure how much of the grey "blob" region
## changes. The owner chunk(s) of the under-bridge obstruction will
## show a large change score.

var _out := ""

func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.substr(6)
	if _out.is_empty():
		push_error("Pass -- --out=/abs/dir")
		quit(2)
		return
	DirAccess.make_dir_recursive_absolute(_out)
	call_deferred("_run")

func _snap(cam: Camera3D) -> Image:
	cam.current = true
	for k in range(3):
		await process_frame
	var img := root.get_texture().get_image()
	img.resize(320, 180)
	return img

func _run() -> void:
	var packed := load("res://scenes/race/gauntlet_race.tscn") as PackedScene
	var race := packed.instantiate() as GauntletRace
	race.test_mode = true
	root.add_child(race)
	var waited := 0
	while not race.built and waited < 2400:
		await process_frame
		waited += 1
	await process_frame
	await process_frame

	# neutralise race camera/HUD/process
	race.set_process(false)
	race.set_physics_process(false)
	var stack3: Array[Node] = [race]
	var cams3: Array[Node] = []
	while not stack3.is_empty():
		var n3: Node = stack3.pop_back()
		n3.set_process(false)
		n3.set_physics_process(false)
		if n3 is CanvasLayer:
			(n3 as CanvasLayer).visible = false
		if n3 is Camera3D:
			cams3.append(n3)
		for c3 in n3.get_children():
			stack3.append(c3)
	for c4 in cams3:
		c4.get_parent().remove_child(c4)
		c4.queue_free()
	var cam := Camera3D.new()
	cam.fov = 62.0
	root.add_child(cam)
	var p: Vector3 = GauntletTrackData.pose_at(172.0, 0.0).origin + Vector3.UP * 2.4
	var t: Vector3 = GauntletTrackData.pose_at(205.0, 0.0).origin + Vector3.UP * 0.6
	cam.global_position = p
	cam.look_at(t, Vector3.UP)

	# candidates overlapping bridge window
	var c_lo: Vector3 = GauntletTrackData.pose_at(160.0, -12.0).origin + Vector3(0, -4, 0)
	var c_hi: Vector3 = GauntletTrackData.pose_at(235.0, 12.0).origin + Vector3(0, 12, 0)
	var box := AABB(c_lo, c_hi - c_lo)
	var cands: Array[MeshInstance3D] = []
	var stack: Array[Node] = [race]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is MeshInstance3D:
			var mi := n as MeshInstance3D
			var ga: AABB = mi.global_transform * mi.get_aabb()
			if ga.intersects(box) and mi.visible:
				cands.append(mi)
		for ch in n.get_children():
			stack.append(ch)
	print("BLOBCANDS ", cands.size())

	var base := await _snap(cam)
	base.save_png(_out.path_join("blob_base.png"))
	# blob mask: grey, low saturation, mid luminance in ROI
	var roi := Rect2i(28, 88, 152, 60)
	var mask: Array[Vector2i] = []
	for y in range(roi.position.y, roi.position.y + roi.size.y):
		for x in range(roi.position.x, roi.position.x + roi.size.x):
			var c: Color = base.get_pixel(x, y)
			var mx: float = maxf(c.r, maxf(c.g, c.b))
			var mn: float = minf(c.r, minf(c.g, c.b))
			var lum: float = (c.r + c.g + c.b) / 3.0
			if mx - mn < 0.10 and lum > 0.24 and lum < 0.62:
				mask.append(Vector2i(x, y))
	print("BLOB_MASK_PX ", mask.size())
	if mask.is_empty():
		quit(3)
		return
	var results: Array = []
	for mi in cands:
		mi.visible = false
		var img := await _snap(cam)
		var changed := 0
		for px in mask:
			var cb: Color = base.get_pixel(px.x, px.y)
			var cn: Color = img.get_pixel(px.x, px.y)
			if absf(cb.r - cn.r) + absf(cb.g - cn.g) + absf(cb.b - cn.b) > 0.15:
				changed += 1
		var frac: float = float(changed) / float(mask.size())
		results.append([frac, str(mi.get_path()), mi.name])
		mi.visible = true
	results.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) > float(b[0]))
	for r in results:
		if float(r[0]) > 0.01:
			print("BLOBSCORE frac=", snappedf(float(r[0]), 0.001), " path=", r[1])
	# visual proof: hide the top chunk, full res capture
	if not results.is_empty() and float(results[0][0]) > 0.05:
		var top_path: String = results[0][1]
		var top_node: Node = race.get_node_or_null(NodePath(top_path.trim_prefix("/root/GauntletRace").trim_prefix("/")))
		if top_node != null and top_node is MeshInstance3D:
			(top_node as MeshInstance3D).visible = false
			cam.current = true
			for k in range(4):
				await process_frame
			var full := root.get_texture().get_image()
			full.save_png(_out.path_join("blob_hidden_top.png"))
			print("BLOBHIDDEN_TOP_SAVED ", top_path)
	print("BLOB_DONE")
	quit(0)
