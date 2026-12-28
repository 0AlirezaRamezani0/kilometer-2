extends SceneTree
func _init() -> void:
	var pts: PackedVector3Array = GauntletTrackData.centreline_points()
	print("LENGTH=", GauntletTrackData.track_length())
	for i in [8, 14, 15, 16, 17, 24, 25]:
		print("PT ", i, " = ", pts[i])
	quit(0)
