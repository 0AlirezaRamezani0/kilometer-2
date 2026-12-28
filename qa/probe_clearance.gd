extends SceneTree

## Under-bridge clearance scan: up-ray from road level every 1.25 m through the
## three bridge spans at lat -2/0/+2. First hit distance = free height.
## Also horizontal rays along the tunnel at two heights to find blockers.

func _ray(space: PhysicsDirectSpaceState3D, from: Vector3, dir: Vector3, len: float) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(from, from + dir * len)
	q.collide_with_bodies = true
	q.collide_with_areas = false
	return space.intersect_ray(q)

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
	await physics_frame
	var space := root.world_3d.direct_space_state
	for span in [[168.0, 228.0], [528.0, 584.0], [666.0, 712.0]]:
		for lat in [-2.0, 0.0, 2.0]:
			var line := "CLEAR span=%s lat=%+.0f: " % [str(span), lat]
			var s := float(span[0])
			while s <= float(span[1]):
				var base: Vector3 = GauntletTrackData.pose_at(s, lat).origin
				base.y = GauntletTrackData.FLAT_Y + 0.05
				var hit := _ray(space, base, Vector3.UP, 12.0)
				if hit.has("position"):
					var d: float = (hit["position"] as Vector3).y - base.y
					line += "%.1f@" % d
					line += "%d " % int(s)
				else:
					line += "open@%d " % int(s)
				s += 2.5
			print(line)
	# horizontal tunnel rays at bridge 1
	for hh in [0.6, 1.2]:
		for lat2 in [-2.0, 0.0, 2.0]:
			var from_p: Vector3 = GauntletTrackData.pose_at(172.0, lat2).origin
			from_p.y = GauntletTrackData.FLAT_Y + hh
			var tang: Vector3 = GauntletTrackData.point_at(172.0)["tangent"]
			var hitp := _ray(space, from_p, tang, 55.0)
			var from_m: Vector3 = GauntletTrackData.pose_at(222.0, lat2).origin
			from_m.y = GauntletTrackData.FLAT_Y + hh
			var tangm: Vector3 = GauntletTrackData.point_at(222.0)["tangent"]
			var hitm := _ray(space, from_m, -tangm, 55.0)
			print("TUNNEL h=%.1f lat=%+.0f from172: %s | from222: %s" % [hh, lat2, _fmt(hitp, from_p), _fmt(hitm, from_m)])
	print("CLEARANCE_DONE")
	quit(0)

func _fmt(hit: Dictionary, from: Vector3) -> String:
	if not hit.has("position"):
		return "clear55"
	var d := (hit["position"] as Vector3).distance_to(from)
	var col: Object = hit.get("collider") as Object
	return "%.1fm %s" % [d, str(col.get("name") if col is Object else col)]
