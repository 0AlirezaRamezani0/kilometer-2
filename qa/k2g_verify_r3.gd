extends SceneTree

## Round-3 acceptance probe (headless, no rendering): checks the four fixes in
## numbers, not in prose.
##
##   1. AI field = in-game catalog cars (no AI variant asset attached, no
##      AiVariantBody/AiVariantWheel node anywhere, 6 distinct catalog ids).
##   2. Colliders: hull boxes vs measured visual shell per car, grid-to-start
##      distance, and the invisible barrier distance from the centreline.
##   3. Start: grid slots relative to START_PROGRESS, banner node + texture.
##   4. Lighting + camera: environment values and the rig's per-map framing.
##
##   --headless --path . --script res://qa/k2g_verify_r3.gd

const EXPECT_WALL := 4.35


func _initialize() -> void:
	call_deferred("_run")


func _aabb_of(node: Node, base: Transform3D, skip_wheels: bool, car: Node, first: bool, acc: AABB) -> AABB:
	var box := acc
	if node is MeshInstance3D and node.mesh != null:
		var mi := node as MeshInstance3D
		var wheel := false
		var n := node
		while n != null and n != car:
			var low := str(n.name).to_lower()
			if low.begins_with("wheel_") or low.begins_with("viswheel") or low.begins_with("wheelmesh") or low.contains("_pivot"):
				wheel = true
			if str(n.name) == "VisualWheels" or str(n.name) == "Wheels":
				wheel = true
			n = n.get_parent()
		if not (skip_wheels and wheel):
			var l: AABB = mi.get_aabb()
			var xf: Transform3D = base.affine_inverse() * mi.global_transform
			for ix in range(2):
				for iy in range(2):
					for iz in range(2):
						var c: Vector3 = xf * Vector3(l.position.x + l.size.x * float(ix), l.position.y + l.size.y * float(iy), l.position.z + l.size.z * float(iz))
						if first:
							box = AABB(c, Vector3.ZERO)
							first = false
						else:
							box = box.expand(c)
	for ch in node.get_children():
		var r := _aabb_of(ch, base, skip_wheels, car, first, box)
		box = r
		first = false
	return box


## Vertex-accurate shell bounds. MeshInstance3D.get_aabb() is a padded bound (the
## imported GLBs carry skinned/loose bounds up to ~0.3 m larger than the geometry),
## so the shell is measured from the actual vertices, which is also what the hull
## planner used. Wheels are excluded by node name so mirrors/arches stay in.
func _shell_vertices(car: Node, base: Transform3D) -> AABB:
	var box := AABB()
	var first := true
	var stack: Array[Node] = [car]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		for c in n.get_children():
			stack.append(c)
		if not (n is MeshInstance3D) or (n as MeshInstance3D).mesh == null:
			continue
		var wheel := false
		var walk: Node = n
		while walk != null and walk != car:
			var low := str(walk.name).to_lower()
			if low.begins_with("wheel_") or low.begins_with("viswheel") or low.begins_with("wheelmesh") or low.contains("_pivot"):
				wheel = true
			if str(walk.name) == "VisualWheels" or str(walk.name) == "Wheels" or str(walk.name) == "ContactShadow":
				wheel = true
			walk = walk.get_parent()
		if wheel:
			continue
		var mi := n as MeshInstance3D
		var xf: Transform3D = base.affine_inverse() * mi.global_transform
		for si in range(mi.mesh.get_surface_count()):
			var arr := mi.mesh.surface_get_arrays(si)
			var v: Variant = arr[Mesh.ARRAY_VERTEX]
			if not (v is PackedVector3Array):
				continue
			for p in (v as PackedVector3Array):
				var w: Vector3 = xf * p
				if first:
					box = AABB(w, Vector3.ZERO)
					first = false
				else:
					box = box.expand(w)
	return box


## Widest |x| of the body in the door band (0.42..0.85 m above the sills): this is
## the real body width, with the door mirrors excluded because they sit higher.
func _band_width(car: Node, base: Transform3D) -> float:
	var widest := 0.0
	var stack: Array[Node] = [car]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		for c in n.get_children():
			stack.append(c)
		if not (n is MeshInstance3D) or (n as MeshInstance3D).mesh == null:
			continue
		var skip := false
		var walk: Node = n
		while walk != null and walk != car:
			var low := str(walk.name).to_lower()
			if low.begins_with("wheel_") or low.begins_with("viswheel") or low.begins_with("wheelmesh") or low.contains("_pivot"):
				skip = true
			if str(walk.name) == "VisualWheels" or str(walk.name) == "Wheels" or str(walk.name) == "ContactShadow":
				skip = true
			walk = walk.get_parent()
		if skip:
			continue
		var mi := n as MeshInstance3D
		var xf: Transform3D = base.affine_inverse() * mi.global_transform
		for si in range(mi.mesh.get_surface_count()):
			var arr := mi.mesh.surface_get_arrays(si)
			var v: Variant = arr[Mesh.ARRAY_VERTEX]
			if not (v is PackedVector3Array):
				continue
			for p in (v as PackedVector3Array):
				var w: Vector3 = xf * p
				if w.y > 0.42 and w.y < 0.90:
					widest = maxf(widest, absf(w.x))
	return widest * 2.0


func _run() -> void:
	RioTrackData._ensure()
	print("=== 1. AI FIELD = IN-GAME CARS ===")
	print("catalog_count=", VehicleCatalog.get_count())
	var ai_asset_nodes := 0
	var ids: Array[String] = []

	print("")
	print("=== 2. COLLIDERS vs VISUAL SHELL (metres, car-local) ===")
	for idx in range(VehicleCatalog.get_count()):
		var entry: Dictionary = VehicleCatalog.get_entry(idx)
		ids.append(str(entry["id"]))
		var packed := load(str(entry["vehicle_scene"])) as PackedScene
		var car := packed.instantiate() as SaipaVehicleController
		root.add_child(car)
		car.global_position = Vector3(idx * 30.0, 1.0, 0.0)
		for i in range(4):
			await physics_frame
		var base: Transform3D = car.global_transform
		var shell := _shell_vertices(car, base)
		var hull_w := 0.0
		var hull_len := 0.0
		var hull_top := -99.0
		var hull_bottom := 99.0
		var cab_top := -99.0
		for c in car.get_children():
			if c is CollisionShape3D and (c as CollisionShape3D).shape is BoxShape3D:
				var cs := c as CollisionShape3D
				var bs := cs.shape as BoxShape3D
				hull_w = maxf(hull_w, bs.size.x)
				hull_len = maxf(hull_len, bs.size.z)
				hull_top = maxf(hull_top, cs.position.y + bs.size.y * 0.5)
				hull_bottom = minf(hull_bottom, cs.position.y - bs.size.y * 0.5)
				cab_top = maxf(cab_top, cs.position.y + bs.size.y * 0.5)
		var band := _band_width(car, base)
		var shell_w: float = shell.size.x
		var shell_len: float = shell.size.z
		var shell_top: float = shell.position.y + shell.size.y
		print("%-26s shell w=%.3f len=%.3f top=%.3f band_w=%.3f | hull w=%.3f len=%.3f y=[%.3f..%.3f] | dw=%+.3f dlen=%+.3f dtop=%+.3f" % [
			str(entry["id"]), shell_w, shell_len, shell_top, band, hull_w, hull_len, hull_bottom, hull_top,
			hull_w - band, hull_len - shell_len, hull_top - shell_top])
		# AI variant markers must be gone
		for probe in ["AiVariantBody", "AiVariantWheel"]:
			if car.get_node_or_null(probe) != null:
				ai_asset_nodes += 1
		car.queue_free()
		await process_frame
	print("ai_variant_nodes_found=", ai_asset_nodes, " (must be 0)")
	print("distinct_catalog_ids=", ids.size(), " ", ids)

	print("")
	print("=== 3. START LINE + GRID ===")
	print("START_PROGRESS=", RioTrackData.START_PROGRESS, " TRACK_LEN=", RioTrackData.track_length())
	var race := (load("res://scenes/race/rio_race.tscn") as PackedScene).instantiate() as Node3D
	race.set("test_mode", true)
	root.add_child(race)
	var waited := 0
	while not bool(race.get("built")) and waited < 2400:
		await process_frame
		waited += 1
	var start := float(race.get("_start_progress"))
	var racers: Array = race.get("racers")
	for r in racers:
		var sp := float(r["slot_progress"])
		var back := start - sp
		print("slot=%d car=%-26s is_player=%s back_from_line=%.2f m lat=%.2f" % [
			int(r["slot"]), str(r["vehicle"].name), str(r["is_player"]), back, float(r["slot_lateral"])])
	var track := race.get_node_or_null("RioTrack") as Node3D
	var gate := track.find_child("Checkpoint_Gate", true, false) as MeshInstance3D
	print("gate_found=", gate != null)
	if gate != null:
		var mat := gate.get_surface_override_material(0) as StandardMaterial3D
		print("gate_material_override=", mat != null, " texture=", (mat.albedo_texture.resource_path if mat != null and mat.albedo_texture != null else "-"))
	# barrier distance check: cast sideways from the centreline on the built body
	var body := race.get_node_or_null("RioPackageDrivable") as Node3D
	print("drivable_body_present=", body != null)
	for i in range(4):
		await physics_frame
	var space := (root as Viewport).world_3d.direct_space_state
	var checked := 0
	var measured: Array[float] = []
	for s in [120.0, 300.0, 700.0, 1000.0, 1093.4, 1300.0]:
		for side in [1.0, -1.0]:
			var p := RioTrackData.pose_at(s, 0.0)
			var from := p.origin - Vector3.UP * RioTrackData.SPAWN_CLEARANCE + Vector3.UP * 0.5
			var q := PhysicsRayQueryParameters3D.create(from, from + p.basis.x.normalized() * side * 9.0)
			var hit := space.intersect_ray(q)
			if hit.is_empty():
				continue
			var d: float = from.distance_to(hit["position"])
			measured.append(d)
			checked += 1
	var worst := 0.0
	for d in measured:
		worst = maxf(worst, absf(d - EXPECT_WALL))
	print("barrier_rays=%d distances=%s worst_deviation=%.3f (target %.2f m = asphalt edge)" % [checked, str(measured), worst, EXPECT_WALL])

	print("")
	print("=== 4. LIGHTING + CAMERA ===")
	var we := race.get_node_or_null("Environment") as WorldEnvironment
	if we != null:
		var env := we.environment
		print("tonemap=", env.tonemap_mode, " exposure=%.2f white=%.1f" % [env.tonemap_exposure, env.tonemap_white])
		print("ambient=%.2f sky_contrib=%.2f fog=%s depth=[%.0f..%.0f] ssao=%s glow=%s adjust=%s" % [
			env.ambient_light_energy, env.ambient_light_sky_contribution, str(env.fog_enabled),
			env.fog_depth_begin, env.fog_depth_end, str(env.ssao_enabled), str(env.glow_enabled), str(env.adjustment_enabled)])
	var sun := race.get_node_or_null("Sun") as DirectionalLight3D
	if sun != null:
		print("sun energy=%.2f colour=(%.2f,%.2f,%.2f) pitch=%.0f yaw=%.0f angular=%.1f" % [
			sun.light_energy, sun.light_color.r, sun.light_color.g, sun.light_color.b,
			sun.rotation_degrees.x, sun.rotation_degrees.y, sun.light_angular_distance])
		print("shadow opacity=%.2f blur=%.1f bias=%.3f normal_bias=%.1f maxdist=%.0f mode=%d" % [
			sun.shadow_opacity, sun.shadow_blur, sun.shadow_bias, sun.shadow_normal_bias,
			sun.directional_shadow_max_distance, sun.directional_shadow_mode])
	var fill := race.get_node_or_null("SkyFill") as DirectionalLight3D
	print("fill_light=", fill != null, " energy=", fill.light_energy if fill != null else 0.0)
	var rig := race.get_node_or_null("VehicleCameraRig")
	if rig != null:
		print("camera distance=%.2f height=%.2f look=%.2f fov=%.1f yaw_rate=%.1f" % [
			rig.get("follow_distance_m"), rig.get("follow_height_m"), rig.get("look_target_height_m"),
			rig.get("base_fov_deg"), rig.get("smooth_yaw_rate")])
	print("")
	print("R3_VERIFY_DONE")
	quit(0)
