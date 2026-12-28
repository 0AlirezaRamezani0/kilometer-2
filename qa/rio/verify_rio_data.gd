extends SceneTree

func _init() -> void:
	await process_frame
	var n := RioTrackData.SAMPLE_COUNT
	print("SAMPLE_COUNT = ", n)
	var length := RioTrackData.track_length()
	print("track_length = ", length, " m (expected ~1294)")
	var dense := RioTrackData.dense_points()
	print("dense points = ", dense.size())
	# check corners
	for i in [0, 18, 24, 36, 48, 60]:
		var p := RioTrackData.point_at(float(i) / n * length)
		print("  s=%.0f: point=(%.2f,%.2f,%.2f) tangent=(%.2f,%.2f,%.2f)" % [float(i)/n*length, p["point"].x, p["point"].y, p["point"].z, p["tangent"].x, p["tangent"].y, p["tangent"].z])
	var pose := RioTrackData.pose_at(0.0, 0.0)
	print("pose_at(0,0): origin=(%.2f,%.2f,%.2f) basis_fwd=(%.2f,%.2f,%.2f)" % [pose.origin.x, pose.origin.y, pose.origin.z, pose.basis.z.x, pose.basis.z.y, pose.basis.z.z])
	var near := RioTrackData.nearest_on_track(pose.origin, 0.0)
	print("nearest_on_track(pose): progress=%.1f lateral=%.2f distance=%.2f" % [near["progress"], near["lateral"], near["distance"]])
	var min_t := 0.0
	var max_t := 0.0
	for i in range(n):
		var vv := RioTrackData.curvature_at(float(i) / n * length)
		min_t = min(min_t, vv) if i == 0 else min(min_t, vv)
	print("curvature range check:")
	var curvs: Array = []
	for i in range(200):
		curvs.append(RioTrackData.curvature_at(float(i) / 200.0 * length))
	print("  min curvature: %.4f  max: %.4f" % [curvs.min(), curvs.max()])
	print("target_speed at s=0 (vmax 30):", RioTrackData.target_speed_at(0.0, 30.0))
	quit(0)
