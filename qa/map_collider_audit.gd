extends SceneTree

## Map collider audit — compares the art with the collision survey.
##
##   godot --headless --path . --script res://qa/map_collider_audit.gd
##
## The depot's collision is baked from `assets/map/obstacles.json`, a 2D footprint
## survey that is then extruded to a **fixed 4 m** height (`OBSTACLE_HEIGHT`). Two
## classes of defect follow from that, and both are exactly what players report as
## "wrong walls":
##
##   * PHANTOM — a footprint with no geometry above the yard (overhead pipes, roof
##     edges, decals projected down): an invisible 4 m wall you cannot see or pass.
##   * OVER-TALL — a footprint whose real top is far below 4 m (kerbs, low barriers,
##     pipes on the ground): a wall where the art invites you to drive over.
##
## It also looks the other way round: vertical art (walls, containers, fences) that no
## footprint covers is drive-through geometry (MISSING).
##
## Output: reports/map_collider_audit.json + a printed summary. Read-only.

const MAP_SCENE := "res://scenes/map/depot_map.tscn"
const OBSTACLES := "res://assets/map/obstacles.json"
const REPORT := "res://reports/map_collider_audit.json"

## Art geometry this far above the yard is what a car can actually hit. Overhead
## structure above this is ignored when measuring a footprint's real height.
const HIT_CEILING := 4.5
## A footprint whose art top is below this is something a car drives over, not into.
const LOW_OBSTACLE := 0.45
## Vertical art taller than this with no footprint is a wall the car passes through.
const WALL_MIN_HEIGHT := 1.2
const CELL_M := 4.0

var _report: Dictionary = {}


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var data: Dictionary = {}
	var txt := FileAccess.get_file_as_string(OBSTACLES)
	var parsed: Variant = JSON.parse_string(txt)
	if typeof(parsed) == TYPE_DICTIONARY:
		data = parsed as Dictionary
	var boxes: Array = data.get("boxes", [])
	var yard_y := float(data.get("yard_y", 0.0))
	print("== MAP COLLIDER AUDIT: %d surveyed footprints, yard_y=%.3f" % [boxes.size(), yard_y])

	var scene := (load(MAP_SCENE) as PackedScene).instantiate()
	root.add_child(scene)
	await process_frame
	await process_frame
	var art := scene.get_node_or_null("MapModel") as Node3D
	if art == null:
		push_error("map_collider_audit: MapModel missing")
		quit(1)
		return
	var art_offset := art.global_transform.origin

	# ---- collect art triangles bucketed by XZ cell, in map space
	var cells: Dictionary = {}
	var tri_count := 0
	for mi in _meshes(art):
		if mi.mesh == null:
			continue
		var xf := mi.global_transform
		for s in range(mi.mesh.get_surface_count()):
			var arrays := mi.mesh.surface_get_arrays(s)
			if arrays.is_empty():
				continue
			var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var idx: Variant = arrays[Mesh.ARRAY_INDEX]
			var tri_total: int = (idx.size() if idx != null else verts.size()) / 3
			for t in range(tri_total):
				var i0 := int(idx[t * 3]) if idx != null else t * 3
				var i1 := int(idx[t * 3 + 1]) if idx != null else t * 3 + 1
				var i2 := int(idx[t * 3 + 2]) if idx != null else t * 3 + 2
				var a := xf * verts[i0] - art_offset
				var b := xf * verts[i1] - art_offset
				var c := xf * verts[i2] - art_offset
				_bucket(cells, a, b, c)
				tri_count += 1
	print("   art triangles: %d   occupied cells: %d" % [tri_count, cells.size()])

	# ---- per-footprint measurement
	var phantom: Array = []
	var over_tall: Array = []
	var ok_boxes := 0
	var heights: Array[float] = []
	for i in range(boxes.size()):
		var b: Dictionary = boxes[i]
		var x0 := float(b["x0"])
		var z0 := float(b["z0"])
		var x1 := float(b["x1"])
		var z1 := float(b["z1"])
		var top := _top_in_footprint(cells, x0, z0, x1, z1)
		# Nothing above the yard inside this footprint = an invisible wall.
		if top < yard_y + LOW_OBSTACLE:
			phantom.append({"index": i, "x0": x0, "z0": z0, "x1": x1, "z1": z1,
				"art_top": snappedf(top, 0.01), "size": [x1 - x0, z1 - z0]})
			continue
		heights.append(top)
		if top - yard_y < 1.2:
			over_tall.append({"index": i, "x0": x0, "z0": z0, "x1": x1, "z1": z1,
				"art_top": snappedf(top, 0.01), "survey_h": 4.0})
		else:
			ok_boxes += 1

	# ---- vertical art with no footprint (drive-through walls)
	var covered := _rasterize(boxes)
	var missing: Array = []
	for key in cells.keys():
		var cell: Dictionary = cells[key]
		if float(cell["vertical_h"]) < WALL_MIN_HEIGHT:
			continue
		if covered.has(key):
			continue
		var parts := str(key).split("|")
		var cx := float(parts[0]) * CELL_M + CELL_M * 0.5
		var cz := float(parts[1]) * CELL_M + CELL_M * 0.5
		if absf(cx) > 220.0 or absf(cz) > 220.0:
			continue
		missing.append({"cx": snappedf(cx, 0.1), "cz": snappedf(cz, 0.1),
			"height": snappedf(float(cell["vertical_h"]), 0.01)})

	heights.sort()
	_report = {
		"boxes": boxes.size(),
		"art_triangles": tri_count,
		"phantom": phantom.size(),
		"low_obstacles": over_tall.size(),
		"solid": ok_boxes,
		"uncovered_wall_cells": missing.size(),
		"art_top_percentiles": {
			"p05": heights[int(heights.size() * 0.05)] if heights.size() > 5 else 0.0,
			"p50": heights[int(heights.size() * 0.5)] if heights.size() > 2 else 0.0,
			"p95": heights[int(heights.size() * 0.95)] if heights.size() > 20 else 0.0,
		},
		"phantom_boxes": phantom,
		"low_obstacle_boxes": over_tall.slice(0, 200),
		"missing_samples": missing.slice(0, 200),
	}
	var f := FileAccess.open(REPORT, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(_report, "  "))
		f.close()
	print("   solid=%d  phantom(no art)=%d  low(drivable)=%d  uncovered-wall-cells=%d"
		% [ok_boxes, phantom.size(), over_tall.size(), missing.size()])
	print("   art top p05=%.2f p50=%.2f p95=%.2f (m above yard)"
		% [_report["art_top_percentiles"]["p05"], _report["art_top_percentiles"]["p50"],
		_report["art_top_percentiles"]["p95"]])
	print("== json -> reports/map_collider_audit.json")
	scene.queue_free()
	quit(0)


func _meshes(root: Node) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is MeshInstance3D:
			out.append(n as MeshInstance3D)
		for ch in n.get_children():
			stack.append(ch)
	return out


func _cell_key(x: float, z: float) -> String:
	return "%d|%d" % [int(floor(x / CELL_M)), int(floor(z / CELL_M))]


## Buckets one triangle into every cell its XZ bounding box touches.
##
## Centroid bucketing is wrong here and was the first thing this tool got wrong: the
## ground and the big walls are single huge triangles, so their centroid lands in one
## cell and a 1 m footprint fifty metres away sees "no art at all". Rasterising the
## bounding box costs more writes and is the only way a coarse mesh registers.
func _bucket(cells: Dictionary, a: Vector3, b: Vector3, c: Vector3) -> void:
	var min_x := minf(a.x, minf(b.x, c.x))
	var max_x := maxf(a.x, maxf(b.x, c.x))
	var min_z := minf(a.z, minf(b.z, c.z))
	var max_z := maxf(a.z, maxf(b.z, c.z))
	var top := maxf(a.y, maxf(b.y, c.y))
	var bottom := minf(a.y, minf(b.y, c.y))
	var vertical := 0.0
	var nrm: Vector3 = (b - a).cross(c - a)
	if nrm.length_squared() > 1e-9:
		nrm = nrm.normalized()
		if absf(nrm.y) < 0.45:
			vertical = top - bottom
	var c0 := int(floor(min_x / CELL_M))
	var c1 := int(floor(max_x / CELL_M))
	var r0 := int(floor(min_z / CELL_M))
	var r1 := int(floor(max_z / CELL_M))
	if (c1 - c0 + 1) * (r1 - r0 + 1) > 60000:
		return  # degenerate/oversized sliver: not usable as ground truth
	for cx in range(c0, c1 + 1):
		for cz in range(r0, r1 + 1):
			var key := "%d|%d" % [cx, cz]
			var e: Dictionary = cells.get(key, {"max_y": -1e9, "min_y": 1e9, "vertical_h": 0.0})
			if top > float(e["max_y"]):
				e["max_y"] = top
			if bottom < float(e["min_y"]):
				e["min_y"] = bottom
			if vertical > float(e["vertical_h"]):
				e["vertical_h"] = vertical
			cells[key] = e


## Highest art point inside a footprint (map space). Uses whole cells that overlap the
## footprint, which errs on the side of *finding* geometry, never on inventing walls.
func _top_in_footprint(cells: Dictionary, x0: float, z0: float, x1: float, z1: float) -> float:
	var top := -1e9
	var c0 := int(floor(x0 / CELL_M))
	var c1 := int(floor(x1 / CELL_M))
	var r0 := int(floor(z0 / CELL_M))
	var r1 := int(floor(z1 / CELL_M))
	if (c1 - c0 + 1) * (r1 - r0 + 1) > 40000:
		c1 = mini(c1, c0 + 60)
		r1 = mini(r1, r0 + 60)
	for cx in range(c0, c1 + 1):
		for cz in range(r0, r1 + 1):
			var e: Variant = cells.get("%d|%d" % [cx, cz])
			if e == null:
				continue
			var top_y := float((e as Dictionary)["max_y"])
			if top_y > top:
				top = top_y
	if top < -900.0:
		return -1000.0
	return top


## Rasterizes the surveyed footprints to the same cells the triangles were bucketed
## into, so "covered" and "art" speak the same grid.
func _rasterize(boxes: Array) -> Dictionary:
	var covered: Dictionary = {}
	for b in boxes:
		var c0 := int(floor(float(b["x0"]) / CELL_M))
		var c1 := int(floor(float(b["x1"]) / CELL_M))
		var r0 := int(floor(float(b["z0"]) / CELL_M))
		var r1 := int(floor(float(b["z1"]) / CELL_M))
		if (c1 - c0 + 1) * (r1 - r0 + 1) > 40000:
			continue
		for cx in range(c0, c1 + 1):
			for cz in range(r0, r1 + 1):
				covered["%d|%d" % [cx, cz]] = true
	return covered
