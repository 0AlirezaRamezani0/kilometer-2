extends SceneTree

const TrackData := preload("res://scripts/race/gauntlet_track_data.gd")

func _init() -> void:
	print("PH4 len=", snappedf(TrackData.track_length(), 0.01))
	print("PH4 FLAT_Y=", TrackData.FLAT_Y)
	print("PH4 deck@830=", snappedf(TrackData.deck_lift_at(830.0), 0.01))
	print("PH4 deck@100=", snappedf(TrackData.deck_lift_at(100.0), 0.01))
	print("PH4 profile@830,0=", snappedf(TrackData.profile_y_at(830.0, 0.0), 0.001))
	print("PH4 profile@100,0=", snappedf(TrackData.profile_y_at(100.0, 0.0), 0.001))
	print("PH4_DONE")
	quit()
