extends SceneTree
func _initialize() -> void:
	call_deferred("_run")
func _run() -> void:
	print("delta(991.2, 982.7)=", GauntletTrackData.progress_delta(991.2, 982.7))
	print("delta(23.6, 6.361)=", GauntletTrackData.progress_delta(23.6, 6.361))
	print("delta(23.6, 0.061)=", GauntletTrackData.progress_delta(23.6, 0.061))
	print("L=", GauntletTrackData.track_length())
	# mirrored old scenario A: car at L-23.6 lane -1.0 target 0
	print("A mirror991 lane-1 tgt0 -> ", AiRaceDriver.prop_avoidance_lane(991.2, -1.0, 0.0))
	# start-area scenario: travel -s toward ASC ramp [0.061,6.361] lat[1.1,3.4]
	print("B s23.6 lane3.2 tgt3.2 -> ", AiRaceDriver.prop_avoidance_lane(23.6, 3.2, 3.2))
	print("C s23.6 lane1.0 tgt1.0 -> ", AiRaceDriver.prop_avoidance_lane(23.6, 1.0, 1.0))
	print("D s30 lane2.2 tgt2.2 -> ", AiRaceDriver.prop_avoidance_lane(30.0, 2.2, 2.2))
	# mirrored old scenario B: progress L-100 lane +3 target +3
	print("E mirror914.76 lane3 tgt3 -> ", AiRaceDriver.prop_avoidance_lane(914.76128482819-100.0, 3.0, 3.0))
	# near new-ASC ramp2 [134.261,140.661] lat[-2.6,-0.7]: car before it in travel (-s from higher s)
	print("F s160 lane-1.6 tgt-1.6 -> ", AiRaceDriver.prop_avoidance_lane(160.0, -1.6, -1.6))
	print("G s997.46 lane2.2 tgt2.2 -> ", AiRaceDriver.prop_avoidance_lane(997.46, 2.2, 2.2))
	print("G2 s997.46 lane2.2 tgt0 -> ", AiRaceDriver.prop_avoidance_lane(997.46, 2.2, 0.0))
	print("H s480 lane-3 tgt-3 -> ", AiRaceDriver.prop_avoidance_lane(480.0, -3.0, -3.0))
	print("I s480 lane0 tgt0 -> ", AiRaceDriver.prop_avoidance_lane(480.0, 0.0, 0.0))
	print("J s117 lane-3 tgt-3 -> ", AiRaceDriver.prop_avoidance_lane(117.0, -3.0, -3.0))
	print("K s880 lane-2.5 tgt-2.5 -> ", AiRaceDriver.prop_avoidance_lane(880.0, -2.5, -2.5))
	print("DONE")
	quit(0)
