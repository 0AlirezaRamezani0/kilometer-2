extends SceneTree

## Collider audit v2:
##  1) walls from ledge lat +/-7.5 outward at several heights
##  2) clearance |lat|<=3.5 from just above road surface
##  3) curvature peaks (hairpin apexes for art-vs-ribbon visual audit)

func _initialize() -> void:
	call_deferred("_run")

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
	race.set_process(false)
	race.set_physics_process(false)
	var L: float = GauntletTrackData.track_length()
	var space := race.get_world_3d().direct_space_state
	print("COLSCAN2 L=", L)

	# curvature peaks: sample every 2 m, local maxima above threshold
	var peaks: Array = []
	var prev_c := 0.0
	var s := 0.0
	var samples: Array = []
	while s < L:
		samples.append([s, GauntletTrackData.curvature_at(s)])
		s += 2.0
	for i in range(samples.size()):
		var c0: float = samples[i][1]
		var cp: float = samples[(i - 1 + samples.size()) % samples.size()][1]
		var cn: float = samples[(i + 1) % samples.size()][1]
		if c0 >= cp and c0 >= cn and c0 > 0.012:
			peaks.append([float(samples[i][0]), c0])
	peaks.sort_custom(func(a: Array, b: Array) -> bool: return float(a[1]) > float(b[1]))
	for pk in peaks:
		print("CURVPEAK s=", snappedf(float(pk[0]), 0.1), " curv=", snappedf(float(pk[1]), 4))

	# walls v2
	var wall_miss := 0
	var wall_samples: Array[String] = []
	var s2 := 0.0
	while s2 < L:
		for side in [-1.0, 1.0]:
			var fr: Dictionary = GauntletTrackData.point_at(s2)
			var right: Vector3 = fr["right"]
			var o: Vector3 = (fr["point"] as Vector3) + right * (side * 7.5)
			for hh in [FLAT_H1, FLAT_H2, FLAT_H3]:
				var from := Vector3(o.x, GauntletTrackData.FLAT_Y + hh, o.z)
				var dir: Vector3 = right * side
				var q := PhysicsRayQueryParameters3D.create(from, from + dir * 4.5)
				q.collide_with_bodies = true
				q.collide_with_areas = false
				var hit: Dictionary = space.intersect_ray(q)
				if hit.is_empty():
					wall_miss += 1
					if wall_samples.size() < 40:
						wall_samples.append("s=%.0f side=%.0f h=%.2f" % [s2, side, hh])
		s2 += 3.0
	print("WALL2 miss=", wall_miss)
	for m in wall_samples:
		print("WALL2MISS ", m)

	# clearance v2
	var low := 0
	var low_samples: Array[String] = []
	var s3 := 0.0
	while s3 < L:
		for lat in [-3.5, -1.75, 0.0, 1.75, 3.5]:
			var base3: Vector3 = GauntletTrackData.pose_at(s3, lat).origin
			var from3 := Vector3(base3.x, GauntletTrackData.FLAT_Y + 0.30, base3.z)
			var q3 := PhysicsRayQueryParameters3D.create(from3, from3 + Vector3(0, 6.0, 0))
			q3.collide_with_bodies = true
			q3.collide_with_areas = false
			var hit3: Dictionary = space.intersect_ray(q3)
			if not hit3.is_empty():
				var clearance: float = (hit3["position"] as Vector3).y - GauntletTrackData.FLAT_Y
				if clearance < 1.7:
					low += 1
					if low_samples.size() < 40:
						low_samples.append("s=%.0f lat=%.2f clr=%.2f" % [s3, lat, clearance])
		s3 += 4.0
	print("CLEAR2 low=", low)
	for m in low_samples:
		print("LOWCLR2 ", m)
	print("COLSCAN2_DONE")
	quit(0)

const FLAT_H1 := 1.75
const FLAT_H2 := 2.45
const FLAT_H3 := 3.15
