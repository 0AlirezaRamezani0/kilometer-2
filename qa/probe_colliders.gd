extends SceneTree

## Full-track collider audit:
##  1) floor: down-rays every 2 m x lat -11..11 vs profile height
##  2) walls: horizontal rays at |lat|=9.5, heights 1.8/2.6/3.4 above FLAT_Y
##  3) clearance: up-rays under structures (first hit < 2.0 m over road)

func _initialize() -> void:
	call_deferred("_run")

func _owner_name(hit: Dictionary) -> String:
	var col: Object = hit.get("collider", null)
	if col == null:
		return "none"
	if col is CollisionObject3D:
		var co := col as CollisionObject3D
		var sid: int = int(hit.get("shape", -1))
		if sid >= 0:
			var ow: int = co.shape_find_owner(sid)
			if ow >= 0:
				var on: Node = co.shape_owner_get_owner(ow)
				return str(on.name) if on != null else "?"
	return str(col)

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
	print("COLSCAN L=", L)
	var space := race.get_world_3d().direct_space_state

	# ---- 1) floor ----
	var miss := 0
	var below := 0
	var miss_samples: Array[String] = []
	var below_samples: Array[String] = []
	var s := 0.0
	while s < L:
		for lat_i in range(-11, 12):
			var lat := float(lat_i)
			var base: Vector3 = GauntletTrackData.pose_at(s, lat).origin
			var top := Vector3(base.x, base.y + 7.0, base.z)
			var bot := Vector3(base.x, base.y - 4.0, base.z)
			var q := PhysicsRayQueryParameters3D.create(top, bot)
			q.collide_with_bodies = true
			q.collide_with_areas = false
			var hit: Dictionary = space.intersect_ray(q)
			var expect_y: float = GauntletCollisionBuilder._profile_y(lat)
			if hit.is_empty():
				miss += 1
				if miss_samples.size() < 40:
					miss_samples.append("s=%.0f lat=%.0f" % [s, lat])
			else:
				var hy: float = (hit["position"] as Vector3).y
				if hy < expect_y - 0.30:
					below += 1
					if below_samples.size() < 40:
						below_samples.append("s=%.0f lat=%.0f hitY=%.2f expY=%.2f own=%s" % [s, lat, hy, expect_y, _owner_name(hit)])
		s += 2.0
	print("FLOOR miss=", miss, " below=", below)
	for m in miss_samples:
		print("FLOORMISS ", m)
	for m in below_samples:
		print("FLOORBELOW ", m)

	# ---- 2) walls ----
	var wall_miss := 0
	var wall_samples: Array[String] = []
	s = 0.0
	while s < L:
		for side in [-1.0, 1.0]:
			var base2: Vector3 = GauntletTrackData.pose_at(s, side * 9.5).origin
			for hh in [1.8, 2.6, 3.4]:
				var from := Vector3(base2.x, GauntletTrackData.FLAT_Y + hh, base2.z)
				var fr: Dictionary = GauntletTrackData.point_at(s)
				var dir: Vector3 = (fr["right"] as Vector3) * side
				var q2 := PhysicsRayQueryParameters3D.create(from, from + dir * 3.0)
				q2.collide_with_bodies = true
				q2.collide_with_areas = false
				var hit2: Dictionary = space.intersect_ray(q2)
				if hit2.is_empty():
					wall_miss += 1
					if wall_samples.size() < 40:
						wall_samples.append("s=%.0f side=%.0f h=%.1f" % [s, side, hh])
		s += 3.0
	print("WALL miss=", wall_miss)
	for m in wall_samples:
		print("WALLMISS ", m)

	# ---- 3) clearance ----
	var low := 0
	var low_samples: Array[String] = []
	s = 0.0
	while s < L:
		for lat in [-6.0, -4.0, -2.0, 0.0, 2.0, 4.0, 6.0]:
			var base3: Vector3 = GauntletTrackData.pose_at(s, lat).origin
			var from3 := Vector3(base3.x, GauntletTrackData.FLAT_Y + 0.15, base3.z)
			var q3 := PhysicsRayQueryParameters3D.create(from3, from3 + Vector3(0, 7.0, 0))
			q3.collide_with_bodies = true
			q3.collide_with_areas = false
			var hit3: Dictionary = space.intersect_ray(q3)
			if not hit3.is_empty():
				var clearance: float = (hit3["position"] as Vector3).y - GauntletTrackData.FLAT_Y
				if clearance < 2.0:
					low += 1
					if low_samples.size() < 40:
						low_samples.append("s=%.0f lat=%.0f clr=%.2f own=%s" % [s, lat, clearance, _owner_name(hit3)])
		s += 4.0
	print("CLEAR low=", low)
	for m in low_samples:
		print("LOWCLR ", m)
	print("COLSCAN_DONE")
	quit(0)
