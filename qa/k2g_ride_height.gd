extends SceneTree

## Ride-height probe (owner report: "the cars sit higher than the road").
## Measures, per car, the asphalt surface under it (real raycast), the chassis
## origin height above that surface, and the visual wheel bottom, both at the
## moment the grid is built and after the suspension has settled.
##   --headless --path . --script res://qa/k2g_ride_height.gd

var _race: Node3D


func _initialize() -> void:
	call_deferred("_run")


func _lowest_mesh_y(node: Node, out: Array) -> void:
	if node is MeshInstance3D and (node as MeshInstance3D).mesh != null:
		var mi := node as MeshInstance3D
		var arr := mi.mesh.surface_get_arrays(0)
		var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var xf := mi.global_transform
		var lo := INF
		for v in verts:
			var wy := (xf * v).y
			if wy < lo:
				lo = wy
		if lo < INF:
			out.append(lo)
	for c in node.get_children():
		_lowest_mesh_y(c, out)


func _wheel_bottom(car: Node3D) -> float:
	var lo := INF
	for c in car.get_children():
		var nm := str(c.name)
		if nm.begins_with("VisWheel") or nm.begins_with("Wheel"):
			var found: Array = []
			_lowest_mesh_y(c, found)
			for f in found:
				lo = minf(lo, float(f))
	return lo


func _asphalt_y(car: Node3D) -> float:
	var space := (car as Node3D).get_world_3d().direct_space_state
	var from := car.global_position + Vector3.UP * 6.0
	var to := car.global_position - Vector3.UP * 12.0
	var q := PhysicsRayQueryParameters3D.create(from, to)
	q.exclude = [car.get_rid()]
	if car is CollisionObject3D:
		pass
	q.collision_mask = 0xFFFFFFFF
	var hit := space.intersect_ray(q)
	if hit.is_empty():
		return NAN
	return float((hit["position"] as Vector3).y)


func _report(tag: String) -> void:
	print("--- ", tag, " ---")
	var n := 0
	var sum_chassis := 0.0
	var sum_wheel := 0.0
	for r in _race.racers:
		var car := r["vehicle"] as Node3D
		if car == null:
			continue
		var road := _asphalt_y(car)
		var ch := car.global_position.y - road
		var wb := _wheel_bottom(car)
		var wc := wb - road
		var wy := INF
		for c in car.get_children():
			if c is VehicleWheel3D:
				var w := c as VehicleWheel3D
				wy = minf(wy, w.global_position.y - w.wheel_radius)
		var nm := str(r.get("name_fa", car.name))
		print("  %-22s catalog=%d road=%.4f chassis=%.4f (origin-road) wheelvis_top=%.4f physwheel_bottom=%.4f" % [
			nm, int(r["catalog_index"]), road, ch, wc, wy - road])
		sum_chassis += ch
		sum_wheel += wc
		n += 1
	if n > 0:
		print("  AVG chassis-above-road=%.4f  AVG visual-wheel-bottom-above-road=%.4f" % [sum_chassis / float(n), sum_wheel / float(n)])


func _run() -> void:
	var packed := load("res://scenes/race/rio_race.tscn") as PackedScene
	if packed == null:
		push_error("RIDE FAIL: no race scene")
		quit(2)
		return
	_race = packed.instantiate() as Node3D
	_race.set("test_mode", true)
	root.add_child(_race)
	var waited := 0
	while not bool(_race.get("built")) and waited < 2400:
		await process_frame
		waited += 1
	if not bool(_race.get("built")):
		push_error("RIDE FAIL: race never built")
		quit(2)
		return
	await physics_frame
	_report("GRID (first physics frame)")
	for i in range(50):
		await physics_frame
	_report("SETTLED (50 physics frames)")
	for i in range(120):
		await physics_frame
	_report("LATER (170 physics frames)")
	print("RIDE_PROBE DONE spawn_clearance=", RioTrackData.SPAWN_CLEARANCE)
	quit(0)
