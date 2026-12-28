extends SceneTree

## Visual-vs-collision surface probe.
## The wheels rest on `RioPackageDrivable/DeckAndBarriers`; the driver SEES
## `RioTrack/Rio_Track/Render/Track_Main`. If those two surfaces differ, the car
## looks like it floats over (or sinks into) the road. Measures both under every
## car plus the player's lowest rendered wheel point.
##   --headless --path . --script res://qa/k2g_visual_road.gd

const LAYER := 20  # temp visual-collision layer, queried only by this probe

var _race: Node3D
var _vis_body: StaticBody3D


func _initialize() -> void:
	call_deferred("_run")


func _make_visual_collider() -> void:
	var mi := _race.get_node("RioTrack/Rio_Track/Render/Track_Main") as MeshInstance3D
	_vis_body = StaticBody3D.new()
	_vis_body.name = "VISUAL_ONLY"
	_vis_body.collision_layer = 1 << (LAYER - 1)
	_vis_body.collision_mask = 0
	var cs := CollisionShape3D.new()
	cs.shape = mi.mesh.create_trimesh_shape()
	_vis_body.add_child(cs)
	_vis_body.global_transform = mi.global_transform
	_race.add_child(_vis_body)


func _ray(space: PhysicsDirectSpaceState3D, from: Vector3, to: Vector3, mask: int, exclude: Array) -> float:
	var q := PhysicsRayQueryParameters3D.create(from, to, mask)
	q.exclude = exclude
	q.collide_with_areas = false
	var hit := space.intersect_ray(q)
	if hit.is_empty():
		return NAN
	return float((hit["position"] as Vector3).y)


func _lowest_visual_wheel(car: Node3D) -> float:
	var lo := INF
	var stack: Array = [car]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		var nm := str(n.name)
		if nm.begins_with("VisWheel") or nm.begins_with("WheelMesh") or nm.begins_with("wheel_"):
			var s2: Array = [n]
			while not s2.is_empty():
				var m: Node = s2.pop_back()
				if m is MeshInstance3D and (m as MeshInstance3D).mesh != null:
					var mi := m as MeshInstance3D
					for si in range(mi.mesh.get_surface_count()):
						var vv: PackedVector3Array = mi.mesh.surface_get_arrays(si)[Mesh.ARRAY_VERTEX]
						var xf := mi.global_transform
						for v in vv:
							lo = minf(lo, (xf * v).y)
				for c in m.get_children():
					s2.append(c)
		for c in n.get_children():
			stack.append(c)
	return lo


func _report(tag: String) -> void:
	print("--- ", tag, " ---")
	print("  %-20s %9s %9s %9s %9s %9s" % ["car", "coll", "visual", "c-v", "chassis-v", "viswheel-v"])
	for r in _race.racers:
		var car := r["vehicle"] as Node3D
		if car == null:
			continue
		var space := car.get_world_3d().direct_space_state
		var y := car.global_position.y
		var coll := _ray(space, Vector3(car.global_position.x, y + 6.0, car.global_position.z), Vector3(car.global_position.x, y - 12.0, car.global_position.z), 0xFFFFFFFF, [car.get_rid()])
		var vis := _ray(space, Vector3(car.global_position.x, y + 6.0, car.global_position.z), Vector3(car.global_position.x, y - 12.0, car.global_position.z), 1 << (LAYER - 1), [])
		var wv := _lowest_visual_wheel(car)
		print("  %-20s %9.4f %9.4f %9.4f %9.4f %9.4f" % [
			str(r.get("name_fa", car.name)), coll, vis, coll - vis, y - vis, wv - vis])


func _run() -> void:
	_race = (load("res://scenes/race/rio_race.tscn") as PackedScene).instantiate() as Node3D
	_race.set("test_mode", true)
	root.add_child(_race)
	var w := 0
	while not bool(_race.get("built")) and w < 2400:
		await process_frame
		w += 1
	_make_visual_collider()
	for i in range(60):
		await physics_frame
	_report("GRID settled (coll=collision under car, visual=rendered asphalt)")
	for i in range(240):
		await physics_frame
	_report("DRIVING 4 s later")
	print("VISUAL_ROAD DONE layer=", LAYER)
	quit(0)
