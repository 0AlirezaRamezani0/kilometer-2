class_name RaceMinimap
extends Control

## Top-down minimap: surveyed centreline loop + all six vehicles.

static var track_data = GauntletTrackData

var _race: Node = null
var _pts: Array[Vector2] = []
var _start_marker := Vector2.ZERO
var _min := Vector2.ZERO
var _range := Vector2.ONE


func bind(race_node: Node) -> void:
	_race = race_node
	_pts.clear()
	var min_x := INF
	var max_x := -INF
	var min_z := INF
	var max_z := -INF
	var centre: PackedVector3Array = track_data.centreline_points()
	for p in centre:
		_pts.append(Vector2(p.x, p.z))
		min_x = minf(min_x, p.x)
		max_x = maxf(max_x, p.x)
		min_z = minf(min_z, p.z)
		max_z = maxf(max_z, p.z)
	_min = Vector2(min_x, min_z)
	_range = Vector2(maxf(max_x - min_x, 1.0), maxf(max_z - min_z, 1.0))
	# Start/finish marker sits on the START/FINISH banner when the track data
	# declares its arc length; survey sample 0 (the seam) is not the line.
	_start_marker = Vector2(centre[0].x, centre[0].z)
	var script_obj: Script = track_data
	var consts: Dictionary = script_obj.get_script_constant_map()
	if consts.has("START_PROGRESS"):
		var at_line: Dictionary = track_data.point_at(float(consts["START_PROGRESS"]))
		var p_line: Vector3 = at_line["point"]
		_start_marker = Vector2(p_line.x, p_line.z)
	custom_minimum_size = Vector2(210, 210)
	queue_redraw()


func _map(world_xz: Vector2) -> Vector2:
	var pad := 10.0
	var rect := Rect2(Vector2(pad, pad), size - Vector2(pad, pad) * 2.0)
	var u := (world_xz.x - _min.x) / _range.x
	var v := (world_xz.y - _min.y) / _range.y
	return rect.position + Vector2(u, v) * rect.size


func _draw() -> void:
	if _pts.size() < 2:
		return
	for i in range(_pts.size()):
		var a := _pts[i]
		var b := _pts[(i + 1) % _pts.size()]
		draw_line(_map(a), _map(b), Color(1, 1, 1, 0.85), 2.0)
	# Start/finish marker.
	draw_circle(_map(_start_marker), 4.0, Color(1.0, 0.8, 0.2))
	if _race == null or not _race.has_method("get_racers_snapshot"):
		return
	for r in _race.get_racers_snapshot():
		var car := r["vehicle"] as Node3D
		if car == null:
			continue
		var p := _map(Vector2(car.global_position.x, car.global_position.z))
		if bool(r["is_player"]):
			draw_circle(p, 6.0, Color(1.0, 0.25, 0.2))
			draw_arc(p, 8.0, 0.0, TAU, 24, Color(1, 1, 1), 1.5)
		else:
			draw_circle(p, 4.5, Color(0.3, 0.8, 1.0))
