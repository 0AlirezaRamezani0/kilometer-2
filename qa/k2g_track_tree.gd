extends SceneTree

## Dumps the ACTIVE package map tree: every node, its class, mesh triangle
## count, world AABB (in metres, after the MAP_Y_OFFSET lift) and the nearest
## centreline arc length of the AABB centre. Used for round-3 work:
##   * find the big billboard / start banner and its arc length  (issue 3)
##   * find the visible road + wall/kerb meshes                 (issue 2)

const GLB := "res://assets/race/rio_package/rio_track.glb"


func _initialize() -> void:
	call_deferred("_run")


func _walk(node: Node, depth: int) -> void:
	var pad := ""
	for i in range(depth):
		pad += "  "
	var line := pad + str(node.name) + " [" + node.get_class() + "]"
	if node is Node3D:
		var n3 := node as Node3D
		line += " pos=(%.2f, %.2f, %.2f)" % [n3.global_position.x, n3.global_position.y, n3.global_position.z]
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh != null:
			var tri := 0
			for s in range(mi.mesh.get_surface_count()):
				var arr := mi.mesh.surface_get_arrays(s)
				var idx: Variant = arr[Mesh.ARRAY_INDEX]
				if idx is PackedInt32Array:
					tri += (idx as PackedInt32Array).size() / 3
				else:
					var varr: Variant = arr[Mesh.ARRAY_VERTEX]
					if varr is PackedVector3Array:
						tri += (varr as PackedVector3Array).size() / 3
			var aabb := mi.global_transform * mi.get_aabb()
			line += " tris=%d aabb_size=(%.1f, %.1f, %.1f) aabb_ctr=(%.1f, %.1f, %.1f)" % [
				tri, aabb.size.x, aabb.size.y, aabb.size.z,
				aabb.get_center().x, aabb.get_center().y, aabb.get_center().z]
			var mats: Array[String] = []
			for s2 in range(mi.mesh.get_surface_count()):
				var m := mi.get_active_material(s2)
				mats.append(m.resource_name if m != null else "-")
			line += " mats=" + str(mats)
		else:
			line += " (no mesh)"
	print(line)
	for c in node.get_children():
		_walk(c, depth + 1)


func _run() -> void:
	RioTrackData._ensure()
	var packed := load(GLB) as PackedScene
	if packed == null:
		print("LOAD_FAIL")
		quit(1)
		return
	var track := packed.instantiate() as Node3D
	track.position = Vector3(0, RioTrackData.MAP_Y_OFFSET, 0)
	root.add_child(track)
	await process_frame
	print("TRACK_LEN=%.2f SAMPLES=%d FLAT_Y=%.2f LANE_LIMIT=%.2f WALL_OFFSET=%.2f START_PROGRESS=%.2f" % [
		RioTrackData.track_length(), RioTrackData.dense_points().size(), RioTrackData.FLAT_Y,
		RioTrackData.LANE_LIMIT, RioTrackData.WALL_OFFSET, RioTrackData.START_PROGRESS])
	print("TREE_BEGIN")
	_walk(track, 0)
	print("TREE_END")
	quit(0)
