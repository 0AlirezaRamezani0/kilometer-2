extends SceneTree
func _initialize() -> void: call_deferred("_run")
func _run() -> void:
	var track := (load("res://assets/race/rio_package/rio_track.glb") as PackedScene).instantiate()
	root.add_child(track)
	await process_frame
	for path in ["Rio_Track/Collision/COL_Terrain","Rio_Track/Collision/COL_Wall_A","Rio_Track/Collision/COL_Wall_B"]:
		var n := track.get_node_or_null(path)
		print("%s class=%s children=%d" % [path, n.get_class() if n else "MISSING", n.get_child_count() if n else -1])
		if n != null:
			for c in n.get_children():
				print("   child %s class=%s" % [c.name, c.get_class()])
	var col := track.get_node_or_null("Rio_Track/Collision")
	print("Collision parent class=", col.get_class(), " children=", col.get_child_count())
	quit(0)
