extends SceneTree

## Builds the depot's collision survey **from the art**, not by hand.
##
##   godot --headless --path . --script res://tools/map_survey.gd
##   → assets/map/obstacles_v2.json
##
## Why this exists: `obstacles.json` (v1) is a hand/occupancy survey of MAP V3's
## footprints, and `depot_map.gd` extrudes every footprint to a constant 4 m. Three
## things go wrong with that and all three are visible in game:
##
##   * a 20 cm kerb becomes a 4 m invisible wall you cannot see or climb;
##   * a footprint with nothing above the yard (an overhead pipe, a roof edge, a
##     ground decal) becomes an invisible wall in open space;
##   * anything the survey missed is drive-through geometry.
##
## The art is the authority. For every 1 m cell this tool looks at the **vertical**
## triangles (|normal.y| < 0.45 — walls, container sides, kerb faces) and records the
## highest point they reach. A cell becomes collision only when that point is at least
## `STEP_M` above the yard *and* the vertical art reaches down toward the ground, which
## is what separates a container from a pipe hanging six metres in the air. Cells are
## then merged into maximal rectangles so the baked shape stays small.
##
## Output schema v2 — each box carries its own `top`, and `depot_map.gd` honours it.

const MAP_SCENE := "res://scenes/map/depot_map.tscn"
const OUT_PATH := "res://assets/map/obstacles_v2.json"

## Cell size of the raster. 1 m matches the v1 survey and is finer than a tyre.
const CELL_M := 1.0
## Anything lower than this above the yard is a kerb you drive over, not a wall.
const STEP_M := 0.35
## Vertical art whose lowest point is higher than this hangs in the air: drive under it.
const OVERHEAD_M := 1.2
## A collider is sunk this far under the yard so no seam can be squeezed through.
const SINK_M := 0.5
## Heights closer than this are merged into one box.
const QUANT_M := 0.05

var _verts_by_mesh: Array = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var scene := (load(MAP_SCENE) as PackedScene).instantiate()
	root.add_child(scene)
	await process_frame
	await process_frame
	var art := scene.get_node_or_null("MapModel") as Node3D
	if art == null:
		push_error("map_survey: MapModel missing")
		quit(1)
		return
	var yard_y := float(scene.call("yard_height"))
	print("== MAP SURVEY: yard_y=%.3f  cell=%.2f m" % [yard_y, CELL_M])

	# ---- raster of vertical art, in WORLD space
	var cells: Dictionary = {}
	var tris := 0
	var vertical_tris := 0
	var bounds_min := Vector3(1e9, 1e9, 1e9)
	var bounds_max := Vector3(-1e9, -1e9, -1e9)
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
			var total: int = (idx.size() if idx != null else verts.size()) / 3
			for t in range(total):
				var i0 := int(idx[t * 3]) if idx != null else t * 3
				var i1 := int(idx[t * 3 + 1]) if idx != null else t * 3 + 1
				var i2 := int(idx[t * 3 + 2]) if idx != null else t * 3 + 2
				var a := xf * verts[i0]
				var b := xf * verts[i1]
				var c := xf * verts[i2]
				tris += 1
				bounds_min = Vector3(
					minf(bounds_min.x, minf(a.x, minf(b.x, c.x))),
					minf(bounds_min.y, minf(a.y, minf(b.y, c.y))),
					minf(bounds_min.z, minf(a.z, minf(b.z, c.z))))
				bounds_max = Vector3(
					maxf(bounds_max.x, maxf(a.x, maxf(b.x, c.x))),
					maxf(bounds_max.y, maxf(a.y, maxf(b.y, c.y))),
					maxf(bounds_max.z, maxf(a.z, maxf(b.z, c.z))))
				var nrm: Vector3 = (b - a).cross(c - a)
				if nrm.length_squared() <= 1e-9:
					continue
				nrm = nrm.normalized()
				if absf(nrm.y) >= 0.45:
					continue  # floor, roof, ramp deck: not a wall
				vertical_tris += 1
				_raster(cells, a, b, c)
	print("   triangles=%d vertical=%d cells=%d" % [tris, vertical_tris, cells.size()])

	# ---- classify cells
	var heights: Dictionary = {}
	var skipped_low := 0
	var skipped_overhead := 0
	for key in cells.keys():
		var cell: Dictionary = cells[key]
		var top := float(cell["top"])
		var bottom := float(cell["bottom"])
		if top - yard_y < STEP_M:
			skipped_low += 1
			continue
		if bottom > yard_y + OVERHEAD_M:
			skipped_overhead += 1
			continue
		heights[key] = snappedf(top, QUANT_M)
	print("   collider cells=%d (skipped: %d too low, %d overhead)" % [heights.size(), skipped_low, skipped_overhead])

	# ---- merge cells into maximal rectangles with equal height
	var boxes := _merge_rectangles(heights)
	print("   merged boxes=%d  (%.1f tris at 12 per box)" % [boxes.size(), boxes.size() * 12.0])

	var out := {
		"schema": 2,
		"source": "MAP V3 (depot_map_v3.glb) vertical-art raster, %.1f m grid, world space" % CELL_M,
		"grid": CELL_M,
		"yard_y": yard_y,
		"step_m": STEP_M,
		"overhead_m": OVERHEAD_M,
		"sink_m": SINK_M,
		"count": boxes.size(),
		"art_bounds": {"min": [bounds_min.x, bounds_min.y, bounds_min.z],
			"max": [bounds_max.x, bounds_max.y, bounds_max.z]},
		"boxes": boxes,
	}
	var f := FileAccess.open(OUT_PATH, FileAccess.WRITE)
	if f == null:
		push_error("map_survey: cannot write " + OUT_PATH)
		quit(1)
		return
	f.store_string(JSON.stringify(out))
	f.close()
	print("== wrote %s" % OUT_PATH)
	quit(0)


func _meshes(node: Node) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	var stack: Array[Node] = [node]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is MeshInstance3D:
			out.append(n as MeshInstance3D)
		for ch in n.get_children():
			stack.append(ch)
	return out


## Rasterizes one vertical triangle into every cell its XZ bounding box touches and
## keeps the highest top / lowest bottom seen.
func _raster(cells: Dictionary, a: Vector3, b: Vector3, c: Vector3) -> void:
	var min_x := minf(a.x, minf(b.x, c.x))
	var max_x := maxf(a.x, maxf(b.x, c.x))
	var min_z := minf(a.z, minf(b.z, c.z))
	var max_z := maxf(a.z, maxf(b.z, c.z))
	var top := maxf(a.y, maxf(b.y, c.y))
	var bottom := minf(a.y, minf(b.y, c.y))
	var c0 := int(floor(min_x / CELL_M))
	var c1 := int(floor(max_x / CELL_M))
	var r0 := int(floor(min_z / CELL_M))
	var r1 := int(floor(max_z / CELL_M))
	if (c1 - c0 + 1) * (r1 - r0 + 1) > 20000:
		return
	for cx in range(c0, c1 + 1):
		for cz in range(r0, r1 + 1):
			var key := "%d|%d" % [cx, cz]
			var e: Dictionary = cells.get(key, {"top": -1e9, "bottom": 1e9})
			if top > float(e["top"]):
				e["top"] = top
			if bottom < float(e["bottom"]):
				e["bottom"] = bottom
			cells[key] = e


## Greedy maximal-rectangle merge: walk the grid in row-major order, grow a run along +X
## while the height matches, then grow along +Z while every cell of the next row matches.
## Collinear boxes are what keeps the baked shape at a few thousand triangles.
func _merge_rectangles(heights: Dictionary) -> Array:
	var keys: Array = heights.keys()
	keys.sort()
	var visited: Dictionary = {}
	var boxes: Array = []
	var grid: Dictionary = {}
	for key in keys:
		var parts := str(key).split("|")
		grid[Vector2i(int(parts[0]), int(parts[1]))] = heights[key]

	var ordered: Array = []
	for k in grid.keys():
		ordered.append(k)
	ordered.sort_custom(func(x: Vector2i, y: Vector2i) -> bool:
		if x.y == y.y:
			return x.x < y.x
		return x.y < y.y)

	for cell in ordered:
		if visited.has(cell):
			continue
		var h: float = grid[cell]
		var x_end: int = cell.x
		while grid.has(Vector2i(x_end + 1, cell.y)) and not visited.has(Vector2i(x_end + 1, cell.y)) \
				and is_equal_approx(float(grid[Vector2i(x_end + 1, cell.y)]), h):
			x_end += 1
		var z_end: int = cell.y
		while true:
			var row_ok := true
			for x in range(cell.x, x_end + 1):
				var nk := Vector2i(x, z_end + 1)
				if not grid.has(nk) or visited.has(nk) or not is_equal_approx(float(grid[nk]), h):
					row_ok = false
					break
			if not row_ok:
				break
			z_end += 1
		for x in range(cell.x, x_end + 1):
			for z in range(cell.y, z_end + 1):
				visited[Vector2i(x, z)] = true
		boxes.append({
			"x0": snappedf(cell.x * CELL_M, 0.001),
			"z0": snappedf(cell.y * CELL_M, 0.001),
			"x1": snappedf((x_end + 1) * CELL_M, 0.001),
			"z1": snappedf((z_end + 1) * CELL_M, 0.001),
			"top": snappedf(h, 0.01),
		})
	return boxes
