extends SceneTree

## Round-3 issue 3: is the race start line where the map author put it?
## Compares RioTrackData.START_PROGRESS with the authored MARK_Start_Position /
## TRG_StartFinish / Checkpoint_Gate and prints the nearest centreline arc
## length for each author marker, plus the billboard faces nearest the start.

const GLB := "res://assets/race/rio_package/rio_track.glb"


func _initialize() -> void:
	call_deferred("_run")


func _nearest_progress(p: Vector3) -> Dictionary:
	var pts := RioTrackData.dense_points()
	var best := 0
	var bestd := 1e18
	for i in range(pts.size()):
		var d: float = (pts[i] - p).length_squared()
		if d < bestd:
			bestd = d
			best = i
	var s := float(best) / float(pts.size()) * RioTrackData.track_length()
	return {"index": best, "progress": s, "distance": sqrt(bestd), "point": pts[best]}


func _run() -> void:
	RioTrackData._ensure()
	var pts := RioTrackData.dense_points()
	var n := pts.size()
	var tl := RioTrackData.track_length()
	print("TRACK_LEN=%.3f N=%d FLAT_Y=%.3f START_PROGRESS=%.3f" % [tl, n, RioTrackData.FLAT_Y, RioTrackData.START_PROGRESS])
	var p0 := RioTrackData.pose_at(RioTrackData.START_PROGRESS, 0.0)
	print("POSE_AT_START origin=(%.3f, %.3f, %.3f) forward=(%.3f, %.3f, %.3f)" % [
		p0.origin.x, p0.origin.y, p0.origin.z,
		-p0.basis.z.x, -p0.basis.z.y, -p0.basis.z.z])
	# author markers, read straight from the scene
	var track := (load(GLB) as PackedScene).instantiate() as Node3D
	track.position = Vector3(0, RioTrackData.MAP_Y_OFFSET, 0)
	root.add_child(track)
	await process_frame
	for name in ["Triggers/MARK_Start_Position", "Triggers/TRG_StartFinish", "Render/Checkpoint_Gate"]:
		var node := track.get_node_or_null(name) as Node3D
		if node == null:
			print("MISSING ", name)
			continue
		var gp := node.global_position
		var near := _nearest_progress(gp)
		print("MARK %s world=(%.2f, %.2f, %.2f) -> nearest_progress=%.2f m dist=%.2f centre=(%.2f, %.2f, %.2f)" % [
			name, gp.x, gp.y, gp.z, float(near["progress"]), float(near["distance"]),
			(near["point"] as Vector3).x, (near["point"] as Vector3).y, (near["point"] as Vector3).z])
	# billboard faces: print every face centroid in world space + nearest progress
	var bb := track.get_node_or_null("Rio_Track/Render/Billboards") as MeshInstance3D
	if bb != null and bb.mesh != null:
		print("BILLBOARD_FACES_BEGIN")
		for s in range(bb.mesh.get_surface_count()):
			var arr := bb.mesh.surface_get_arrays(s)
			var verts: Variant = arr[Mesh.ARRAY_VERTEX]
			if not (verts is PackedVector3Array):
				continue
			var v := verts as PackedVector3Array
			var tri := 0
			while tri + 2 < v.size():
				var a: Vector3 = bb.global_transform * v[tri]
				var b: Vector3 = bb.global_transform * v[tri + 1]
				var c: Vector3 = bb.global_transform * v[tri + 2]
				var ctr: Vector3 = (a + b + c) / 3.0
				var size := Vector3(
					maxf(a.x, maxf(b.x, c.x)) - minf(a.x, minf(b.x, c.x)),
					maxf(a.y, maxf(b.y, c.y)) - minf(a.y, minf(b.y, c.y)),
					maxf(a.z, maxf(b.z, c.z)) - minf(a.z, minf(b.z, c.z)))
				var near2 := _nearest_progress(ctr)
				print("BBF face=%d ctr=(%.2f, %.2f, %.2f) size=(%.2f, %.2f, %.2f) progress=%.2f lateral_dist=%.2f" % [
					tri / 3, ctr.x, ctr.y, ctr.z, size.x, size.y, size.z, float(near2["progress"]), float(near2["distance"])])
				tri += 3
		print("BILLBOARD_FACES_END")
	# elevation profile: is the road flat? min/max y along the centreline
	var ymin := 1e9
	var ymax := -1e9
	for p in pts:
		ymin = minf(ymin, p.y)
		ymax = maxf(ymax, p.y)
	print("CENTRELINE_Y range=[%.3f, %.3f] FLAT_Y=%.3f" % [ymin, ymax, RioTrackData.FLAT_Y])
	# lateral half-width of the asphalt: sample the Track_Main mesh near the start
	print("START_POSE_LATERAL_TEST")
	for lat in [-5.0, -4.5, -4.125, -3.0, 0.0, 3.0, 4.125, 4.5, 5.0]:
		var pose := RioTrackData.pose_at(RioTrackData.START_PROGRESS, lat)
		print("  lat=%.3f origin=(%.2f, %.2f, %.2f)" % [lat, pose.origin.x, pose.origin.y, pose.origin.z])
	quit(0)
