extends SceneTree

## Phase 6 acceptance: collision body tri counts + overhead clearance at the
## three bore stations (vertical ray against render meshes). Pre-wipe
## reference: clearances b1@831=2.68, b2@475=3.54, b3@330=3.54.

const STATIONS: Array = [
	# [name, s, expected_clearance]
	["b3_at_330", 330.0, 3.54],
	["b2_at_475", 475.0, 3.54],
	["b1_at_831", 831.0, 2.68],
]

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var race_packed := load("res://scenes/race/gauntlet_race.tscn") as PackedScene
	var race := race_packed.instantiate() as GauntletRace
	race.test_mode = true
	root.add_child(race)
	var waited := 0
	while not race.built and waited < 2400:
		await process_frame
		waited += 1
	await process_frame

	# ---- collider tri counts (bodies may hold several shapes) ----
	for spec in [["GauntletCollision/BankedRibbon", "ribbon_L1"],
			["GauntletPropCollision", "props_L1"],
			["BridgeArtCollision/BridgeProtrusions", "bridge_L2"],
			["WingCameraCollision/PortalWings", "wing_L4"]]:
		var root_node := race.get_node_or_null(str(spec[0]))
		if root_node == null:
			print("COUNT %s MISSING" % spec[1])
			continue
		var tris := 0
		var shapes: Array[CollisionShape3D] = []
		if root_node is CollisionShape3D:
			shapes.append(root_node as CollisionShape3D)
		else:
			for ch in root_node.find_children("*", "CollisionShape3D", true, false):
				shapes.append(ch as CollisionShape3D)
		for cs in shapes:
			var sh: Shape3D = cs.shape
			if sh is ConcavePolygonShape3D:
				tris += (sh as ConcavePolygonShape3D).get_faces().size() / 3
			elif sh is BoxShape3D:
				tris += 12
		print("COUNT %s tris=%d shapes=%d" % [spec[1], tris, shapes.size()])

	# ---- collect visible render faces near the stations (skip hidden + wedge) ----
	var station_xz: Array[Vector2] = []
	for st_v in STATIONS:
		var o: Vector3 = GauntletTrackData.pose_at(float(st_v[1]), 0.0).origin
		station_xz.append(Vector2(o.x, o.z))
	var all_faces: Array[Vector3] = []   # flat: p0,p1,p2 per face
	var all_names: PackedStringArray = []
	var stack: Array[Node] = [race]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is MeshInstance3D:
			var mi := n as MeshInstance3D
			if mi.mesh != null and mi.visible and mi.name != "WedgeRepairPatches":
				var gt: Transform3D = mi.global_transform
				for si in range(mi.mesh.get_surface_count()):
					var arrs: Array = mi.mesh.surface_get_arrays(si)
					var verts: PackedVector3Array = arrs[Mesh.ARRAY_VERTEX]
					var idx_raw = arrs[Mesh.ARRAY_INDEX]
					var idx: PackedInt32Array = PackedInt32Array()
					if idx_raw != null:
						idx = idx_raw
					var indexed: bool = idx.size() > 0
					var tri_count: int = (idx.size() / 3) if indexed else (verts.size() / 3)
					for t in range(tri_count):
						var i0: int = idx[t * 3] if indexed else t * 3
						var i1: int = idx[t * 3 + 1] if indexed else t * 3 + 1
						var i2: int = idx[t * 3 + 2] if indexed else t * 3 + 2
						var w0: Vector3 = gt * verts[i0]
						var w1: Vector3 = gt * verts[i1]
						var w2: Vector3 = gt * verts[i2]
						var cxz := Vector2((w0.x + w1.x + w2.x) / 3.0, (w0.z + w1.z + w2.z) / 3.0)
						var near := false
						for sxz in station_xz:
							if cxz.distance_squared_to(sxz) < 900.0:  # 30 m radius
								near = true
								break
						if not near:
							continue
						all_faces.append(w0)
						all_faces.append(w1)
						all_faces.append(w2)
						all_names.append(mi.name)
		for ch in n.get_children():
			stack.append(ch)
	print("COUNT render_faces=%d" % (all_faces.size() / 3))

	# ---- vertical-ray clearance per station ----
	var fails := 0
	for st_v in STATIONS:
		var st: Array = st_v
		var s: float = st[1]
		var expect: float = st[2]
		var origin: Vector3 = GauntletTrackData.pose_at(s, 0.0).origin
		var road_y: float = GauntletTrackData.FLAT_Y + GauntletTrackData.deck_lift_at(s)
		var px: float = origin.x
		var pz: float = origin.z
		# Two probes: art clearance from just above the road (documents the
		# camera-only wing sheets) and STRUCTURE clearance from above the car
		# envelope (road+2.0, Megan roof ~1.6 abs on flat, deck roof ~2.48) --
		# the pre-wipe reference numbers (3.54/3.54/2.68) measure the soffit
		# over the car, not the wing sheets cars are meant to pass under.
		var start_y: float = road_y + 2.0
		var art_start_y: float = road_y + 0.30
		var best_y := 1e9
		var art_y := 1e9
		var hit_name := "?"
		for f in range(0, all_faces.size(), 3):
			var a: Vector3 = all_faces[f]
			var b: Vector3 = all_faces[f + 1]
			var c: Vector3 = all_faces[f + 2]
			# XZ barycentric: vertical ray hits the face iff (px,pz) inside
			var d00x: float = b.x - a.x
			var d00z: float = b.z - a.z
			var d01x: float = c.x - a.x
			var d01z: float = c.z - a.z
			var d20x: float = px - a.x
			var d20z: float = pz - a.z
			var den: float = d00x * d01z - d01x * d00z
			if absf(den) < 1e-9:
				continue
			var u: float = (d20x * d01z - d01x * d20z) / den
			var v: float = (d00x * d20z - d20x * d00z) / den
			if u < -0.001 or v < -0.001 or u + v > 1.001:
				continue
			var y: float = a.y + u * (b.y - a.y) + v * (c.y - a.y)
			if y >= art_start_y and y < art_y:
				art_y = y
			if y >= start_y and y < best_y:
				best_y = y
				hit_name = all_names[f / 3]
		var clearance: float = (best_y - road_y) if best_y < 1e8 else -1.0
		var art_clear: float = (art_y - road_y) if art_y < 1e8 else -1.0
		var ok: bool = absf(clearance - expect) <= 0.2
		if not ok:
			fails += 1
		print("CLEARANCE %s road_y=%.3f structure=%.3f (expected %.2f, hit=%s) art=%.3f -> %s" %
			[st[0], road_y, clearance, expect, hit_name, art_clear, "PASS" if ok else "FAIL"])
	if fails == 0:
		print("CLEARANCE_ALL_PASS")
	else:
		print("CLEARANCE_FAILS=%d" % fails)
	quit(0 if fails == 0 else 1)
