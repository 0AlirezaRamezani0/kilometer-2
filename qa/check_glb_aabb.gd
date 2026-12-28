extends SceneTree
func _init() -> void:
	call_deferred("_run")
func _global_aabb(mi: MeshInstance3D) -> AABB:
	var a := mi.get_aabb()
	var t := mi.global_transform
	var out := AABB()
	var first := true
	for ix in [0.0, 1.0]:
		for iy in [0.0, 1.0]:
			for iz in [0.0, 1.0]:
				var c: Vector3 = t * Vector3(lerpf(a.position.x, a.end.x, ix), lerpf(a.position.y, a.end.y, iy), lerpf(a.position.z, a.end.z, iz))
				if first:
					out = AABB(c, Vector3.ZERO)
					first = false
				else:
					out = out.expand(c)
	return out
func _walk(n: Node, depth: int) -> void:
	if n is MeshInstance3D:
		var mi := n as MeshInstance3D
		var ga := _global_aabb(mi)
		print("MESH node=", mi.name, " parent=", mi.get_parent().name if mi.get_parent() else "-", " global_min=", ga.position, " global_max=", ga.end, " size=", ga.size)
	for c in n.get_children():
		_walk(c, depth + 1)
func _run() -> void:
	var packed := load("res://assets/race/gauntlet.glb") as PackedScene
	print("packed null: ", packed == null)
	if packed == null:
		quit(1)
		return
	var inst := packed.instantiate()
	root.add_child(inst)
	await process_frame
	await process_frame
	_walk(inst, 0)
	quit(0)
