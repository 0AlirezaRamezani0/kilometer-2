class_name DepotMap
extends Node3D

## Kilometer 2 — «اسکله» (the depot), map pass 4.
##
## Replaces the retired desert circuit. The circuit *game mode* (lap clock, sector gates,
## start-lamp countdown, wrong-way / off-track telemetry) is gone with it: this build ships a
## free-driving map, and the map script no longer owns any race state.
##
## Art: `assets/map/depot_map_v3.glb` — «MAP V3», a walled industrial depot (hangars, oil tanks,
## cargo containers, pallets, pipes, generators) laid out on a seamless-asphalt yard with a
## perimeter road and an inner road loop. Optimised for mobile before it ever reached this repo:
##   1,983 objects / 1,863 draw calls  →  1 MeshInstance3D / 61 surfaces (61 draw calls)
##   255,306 tris kept (nothing decimated), 55 unique textures (JPEG q90 / PNG where alpha is
##   real), every material OPAQUE except two alpha-CLIP cut-outs, and no glTF extension that the
##   Godot 4 importer would refuse (no Draco / meshopt / quantization / KTX2).
## Inside Godot the imported scene is 1 mesh with 61 primitives, so the whole yard costs 61
## draws on a phone; shadows are pruned from it (see `_prune_shadow_casters`).
##
## What this script owns:
##   • the ground: a 1,200 × 1,200 m low-grip asphalt plate that catches the car anywhere past
##     the depot's own asphalt (the yard is flat, so one plate is exact, not an approximation);
##   • the depot: loaded as a child scene, with shadows pruned, MSAA-independent, at the
##     transform the scene file gives it;
##   • collision: `assets/map/obstacles.json` — axis-aligned boxes surveyed from the art by
##     `tools/map_survey/survey.py` (1 m occupancy raster + greedy rectangle cover). Coarse boxes
##     instead of a 255k-triangle trimesh is what keeps the map affordable on a phone, and the
##     whole yard still stops the car;
##   • the spawn: the roomiest straight stretch of the depot's own road, from `ground.json`;
##   • the sun / shadow budget and the graphics tier, unchanged from the map it replaces.
##
## Public API kept from `DesertCircuit` so the HUD, the LAN game and the camera rig need no
## change beyond dropping the race panel:
##   get_spawn_transform() -> Transform3D
##   set_shadow_quality(tier: int) -> void
##   get_track_length() -> float          # 0.0 — this map has no racing line
##   get_lap_state() -> Dictionary        # always idle; kept for the HUD's null-safe path
##   get_spawn_point_node() -> Marker3D

const MAP_PATH := "res://assets/map/depot_map_v3.glb"
## Collision plan. v2 is generated **from the art** by `tools/map_survey.gd` and gives every
## box its own top height; v1 (`obstacles.json`) is the retired hand survey where every
## footprint was extruded to a constant 4 m — 20 cm kerbs became unclimbable invisible walls
## and ~half the surveyed area had no art above it at all. v1 stays only as a fallback.
const OBSTACLES_PATH_V2 := "res://assets/map/obstacles_v2.json"
const OBSTACLES_PATH := "res://assets/map/obstacles.json"
const GROUND_PATH_JSON := "res://assets/map/ground.json"
## Fallback wall height when a box carries no `top` (v1 plan only).
const OBSTACLE_HEIGHT := 4.0
## A collider is sunk this far below the yard so no seam survives a ramp or a step.
const OBSTACLE_SINK := 0.5
## The depot's own asphalt sits at y ≈ −11.5 in map space. The scene file places `MapModel`
## at (0, 11.5, 0), so the yard surface lands on y = 0 and every number below is world-space.
const GROUND_PATH := "res://assets/map/asphalt_ground.jpg"
const GROUND_TILE_METERS := 8.0
## 1,200 m: six times the depot's own 446 × 398 m footprint, so a car that leaves the fence
## never finds the edge of the world. One box = 1 collision shape.
const GROUND_SIZE := 1200.0
## Grip of everything that is not the depot's own asphalt: the outer plate and the unseen
## collision the depot art adds carry this value (the vehicle averages the bodies it touches).
const YARD_GRIP := 0.62
const ASPHALT_GRIP := 1.0

@onready var spawn_point: Marker3D = $SpawnPoint
@onready var sun_light: DirectionalLight3D = $SunLight
@onready var model_root: Node3D = $MapModel

var _spawn_tf := Transform3D.IDENTITY
var _ground_body: StaticBody3D
var _wall_body: StaticBody3D
var _map_instance: Node3D
var _shadow_pruned := 0
var _obstacle_count := 0
var _obstacle_tall_count := 0
var _yard_y := 0.0


func _ready() -> void:
	_load_survey()
	_spawn_tf = _build_spawn_transform()
	if spawn_point == null:
		spawn_point = Marker3D.new()
		spawn_point.name = "SpawnPoint"
		add_child(spawn_point)
	spawn_point.transform = _spawn_tf
	_build_ground()
	_build_obstacles()
	_load_map()
	_prune_shadow_casters()
	apply_graphics_quality(1)


# =========================================================================================
# Public API kept from DesertCircuit
# =========================================================================================

func get_spawn_transform() -> Transform3D:
	return _spawn_tf


func get_spawn_point_node() -> Marker3D:
	return spawn_point


## This map has no timed lap; the HUD asks and hides its race panel when the answer is 0.
func get_track_length() -> float:
	return 0.0


## Idle race state. The HUD reads this once per frame and hides the lap chip on `sectors_total`
## == 0; tests read `sectors_total` to prove the circuit mode really is gone.
func get_lap_state() -> Dictionary:
	return {
		"lap": 0,
		"lap_time": 0.0,
		"best_lap": -1.0,
		"last_lap": -1.0,
		"last_was_best": false,
		"running": false,
		"sector": 0,
		"sectors_total": 0,
		"wrong_way": false,
		"off_track": false,
		"countdown": 0,
	}


func set_shadow_quality(tier: int) -> void:
	if sun_light == null:
		return
	match tier:
		0: # سریع موبایل — سایهٔ جهت‌دار خاموش است و سایهٔ تماسی زیر خودرو (۲ مثلث) خودرو را روی آسفالت می‌نشاند.
			sun_light.shadow_enabled = false
		1: # متعادل — سایهٔ متمرکز با هزینهٔ پایین
			sun_light.shadow_enabled = true
			sun_light.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
			sun_light.directional_shadow_max_distance = 85.0
			sun_light.directional_shadow_fade_start = 0.80
			sun_light.directional_shadow_pancake_size = 25.0
			sun_light.shadow_bias = 0.055
			sun_light.shadow_normal_bias = 1.8
			sun_light.shadow_blur = 1.3
		_: # کیفیت بالا — دو لایهٔ سایه با تمرکز رزولوشن بالا روی خودرو و جادهٔ نزدیک
			sun_light.shadow_enabled = true
			sun_light.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
			sun_light.directional_shadow_split_1 = 0.24
			sun_light.directional_shadow_max_distance = 140.0
			sun_light.directional_shadow_fade_start = 0.80
			sun_light.directional_shadow_pancake_size = 25.0
			sun_light.shadow_bias = 0.055
			sun_light.shadow_normal_bias = 1.8
			sun_light.shadow_blur = 1.4
	# Everything in the yard already has its cast flag pruned; only the shadow *map* is retuned.


## The depot is a daylit yard: keep the key light on the value the art was lit for.
func apply_graphics_quality(tier: int) -> void:
	set_shadow_quality(tier)
	if sun_light != null:
		sun_light.light_energy = [1.20, 1.32, 1.42][clampi(tier, 0, 2)]


## Number of collision boxes the surveyed plan contributed (the suite asserts this stays sane).
func obstacle_count() -> int:
	return _obstacle_count


## Boxes that are actually walls (taller than a kerb), as opposed to drivable steps.
func obstacle_wall_count() -> int:
	return _obstacle_tall_count


## Which collision plan the map is running on (2 = art-derived, 1 = legacy 4 m survey).
func collision_plan_schema() -> int:
	return int(_wall_body.get_meta("collision_plan_schema", 0)) if _wall_body != null else 0


func yard_height() -> float:
	return _yard_y


# =========================================================================================
# Surveyed plan
# =========================================================================================

func _load_survey() -> void:
	if not FileAccess.file_exists(GROUND_PATH_JSON):
		push_warning("DepotMap: ground survey missing at " + GROUND_PATH_JSON)
		return
	var txt := FileAccess.get_file_as_string(GROUND_PATH_JSON)
	var data: Variant = JSON.parse_string(txt)
	if typeof(data) != TYPE_DICTIONARY:
		push_error("DepotMap: ground survey is not valid JSON")
		return
	_yard_y = float(data.get("yard_y", 0.0))
	var sp: Dictionary = data.get("spawn", {})
	if not sp.is_empty():
		_spawn_tf = Transform3D(
			Basis(Vector3.UP, deg_to_rad(float(sp.get("yaw", 0.0)))),
			# +0.06 m: the car's origin sits on the contact plane for this rig, so a spawn 5 cm
			# over the yard drops into place without a visible fall (the retired circuit used
			# +0.05 on its own deck for the same reason).
			Vector3(float(sp["x"]), float(sp["y"]) + 0.06, float(sp["z"])))


## The surveyed spawn if `ground.json` is there, else the yard centre — never IDENTITY, which
## would park the car at the world origin on top of the map's origin geometry.
func _build_spawn_transform() -> Transform3D:
	if _spawn_tf != Transform3D.IDENTITY:
		return _spawn_tf
	return Transform3D(Basis.IDENTITY, Vector3(0.0, _yard_y + 0.06, 0.0))


# =========================================================================================
# Collision for the yard
# =========================================================================================

## The surveyed plan becomes **one** `ConcavePolygonShape3D` holding the 12 triangles of every
## box: one body, one shape, ~10 k triangles for the whole yard.
##
## Why not one `BoxShape3D` per obstacle: it is the obvious build (832 boxes → 832 collision
## shapes) and it is what the first cut of this file did — but every `CollisionShape3D` is a scene
## *node*, and `qa/perf_gate.gd` promptly caught the map growing the driving scene from 572 to
## 1,345 nodes and 3.2 k to 4.9 k objects. Baking the same boxes into a single concave shape keeps
## the exact same collision surface for ~1/25th of the triangles a 255 k-triangle trimesh would
## need, and costs zero extra nodes.
func _build_obstacles() -> void:
	var data := _read_collision_plan()
	if data.is_empty():
		return
	var boxes: Array = data.get("boxes", [])
	if boxes.is_empty():
		push_warning("DepotMap: collision plan has no boxes")
		return
	var base := _yard_y if not is_zero_approx(_yard_y) else float(data.get("yard_y", 0.0))
	var bottom := base - OBSTACLE_SINK
	var faces := PackedVector3Array()
	var tall := 0
	for b in boxes:
		var x0 := float(b["x0"])
		var z0 := float(b["z0"])
		var x1 := float(b["x1"])
		var z1 := float(b["z1"])
		if x1 - x0 < 0.1 or z1 - z0 < 0.1:
			continue
		# v2 boxes know their real height; v1 boxes were all 4 m walls.
		var top := float(b["top"]) if b.has("top") else base + OBSTACLE_HEIGHT
		if top <= base + 0.05:
			continue
		if top > base + 0.35:
			tall += 1
		_append_box_faces(faces, x0, bottom, z0, x1, top, z1)
	_obstacle_count = boxes.size()
	_obstacle_tall_count = tall
	if faces.is_empty():
		push_warning("DepotMap: collision plan produced no faces")
		return
	var shape := ConcavePolygonShape3D.new()
	shape.set_faces(faces)
	shape.backface_collision = true
	_wall_body = StaticBody3D.new()
	_wall_body.name = "MapObstacles"
	_wall_body.set_meta("surface_grip", ASPHALT_GRIP)
	_wall_body.set_meta("obstacle_boxes", _obstacle_count)
	_wall_body.set_meta("collision_plan_schema", int(data.get("schema", 1)))
	add_child(_wall_body)
	var cs := CollisionShape3D.new()
	cs.name = "YardBlocks"
	cs.shape = shape
	_wall_body.add_child(cs)


## Reads the collision plan, preferring the art-derived v2 survey.
func _read_collision_plan() -> Dictionary:
	for path in [OBSTACLES_PATH_V2, OBSTACLES_PATH]:
		if not FileAccess.file_exists(path):
			continue
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
		if typeof(parsed) != TYPE_DICTIONARY:
			push_error("DepotMap: collision plan is not valid JSON at " + path)
			continue
		var data: Dictionary = parsed
		if (data.get("boxes", []) as Array).is_empty():
			continue
		return data
	push_warning("DepotMap: no collision plan found")
	return {}


## 12 triangles of one axis-aligned box (24 triangles when two-sided is not needed — the shape is
## marked `backface_collision`, so one winding per face is enough).
func _append_box_faces(faces: PackedVector3Array, x0: float, y0: float, z0: float,
		x1: float, y1: float, z1: float) -> void:
	var p000 := Vector3(x0, y0, z0)
	var p001 := Vector3(x0, y0, z1)
	var p010 := Vector3(x0, y1, z0)
	var p011 := Vector3(x0, y1, z1)
	var p100 := Vector3(x1, y0, z0)
	var p101 := Vector3(x1, y0, z1)
	var p110 := Vector3(x1, y1, z0)
	var p111 := Vector3(x1, y1, z1)
	# -X, +X, -Y, +Y, -Z, +Z
	_quad(faces, p000, p010, p011, p001)
	_quad(faces, p100, p101, p111, p110)
	_quad(faces, p000, p001, p101, p100)
	_quad(faces, p010, p110, p111, p011)
	_quad(faces, p000, p100, p110, p010)
	_quad(faces, p001, p011, p111, p101)


func _quad(faces: PackedVector3Array, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	faces.append_array([a, b, c, a, c, d])


# =========================================================================================
# Ground plate
# =========================================================================================

## One box, one draw call, one collision shape: the asphalt the depot is built on. It sits 2 cm
## under the imported yard so the art always wins the depth test, and it carries `YARD_GRIP` so
## the car feels a little looser the moment it slides off the depot's own asphalt.
func _build_ground() -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2(GROUND_SIZE, GROUND_SIZE)
	plane.subdivide_width = 0
	plane.subdivide_depth = 0
	var mi := MeshInstance3D.new()
	mi.name = "GroundPlate"
	mi.mesh = plane
	mi.material_override = _build_ground_material()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = Vector3(0.0, _yard_y - 0.02, 0.0)
	add_child(mi)

	_ground_body = StaticBody3D.new()
	_ground_body.name = "GroundStaticBody"
	_ground_body.set_meta("surface_grip", YARD_GRIP)
	add_child(_ground_body)
	var shape := CollisionShape3D.new()
	shape.name = "GroundPlate"
	var box := BoxShape3D.new()
	box.size = Vector3(GROUND_SIZE, 1.0, GROUND_SIZE)
	shape.shape = box
	shape.position = Vector3(0.0, _yard_y - 0.52, 0.0)
	_ground_body.add_child(shape)


## World-scale XZ UVs on a single tiled albedo: one texture fetch per pixel, no triplanar shader,
## and the seams never line up with the depot's grid because the tile is 8 m and prime to it.
func _build_ground_material() -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.resource_name = "DepotGroundAsphalt"
	mat.albedo_color = Color(0.62, 0.63, 0.65, 1.0)
	mat.metallic = 0.02
	mat.metallic_specular = 0.35
	mat.roughness = 0.94
	mat.uv1_scale = Vector3(GROUND_SIZE / GROUND_TILE_METERS, GROUND_SIZE / GROUND_TILE_METERS, 1.0)
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	if ResourceLoader.exists(GROUND_PATH):
		var tex := load(GROUND_PATH) as Texture2D
		if tex != null:
			mat.albedo_texture = tex
	return mat


# =========================================================================================
# The depot
# =========================================================================================

## Resolves the map art. The scene already instances the merged GLB under `MapModel`
## (`MapModel/DepotArt` in `depot_map.tscn`) — loading it a *second* time here used to put
## two identical 255 k-triangle copies in the same place: doubled draw calls, doubled
## vertex work and z-fighting on every coplanar surface, all of it invisible in code review
## because both nodes have the same name. The scene's copy wins; a scene without one still
## gets an instance so the map works standalone.
func _load_map() -> void:
	if model_root == null:
		model_root = Node3D.new()
		model_root.name = "MapModel"
		add_child(model_root)
	var shipped := _find_art_instance()
	if shipped != null:
		_map_instance = shipped
		return
	if not ResourceLoader.exists(MAP_PATH):
		push_error("DepotMap: map art missing at " + MAP_PATH)
		return
	var packed := load(MAP_PATH) as PackedScene
	if packed == null:
		push_error("DepotMap: map art is not a PackedScene: " + MAP_PATH)
		return
	_map_instance = packed.instantiate()
	_map_instance.name = "DepotMapArt"
	model_root.add_child(_map_instance)


## The art instance placed by the scene, if any: the first child of `MapModel` that
## contains a mesh.
func _find_art_instance() -> Node3D:
	for ch in model_root.get_children():
		if ch is Node3D and not (ch as Node3D).find_children("*", "MeshInstance3D", true, false).is_empty():
			return ch as Node3D
	return null


## How many primitives (draw calls) the shipped depot costs. The suite asserts this stays a
## single-digit-system number: the whole point of shipping the merged GLB is 61 instead of 1,863.
func map_surface_count() -> int:
	if _map_instance == null:
		return 0
	var total := 0
	for node in _map_instance.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		if mi.mesh != null:
			total += mi.mesh.get_surface_count()
	return total


func map_instance() -> Node3D:
	return _map_instance


## 255k triangles of yard have no business being in the shadow pass: a directional shadow map
## re-renders every caster per split, and none of these buildings move. Pruning them costs the
## map nothing visually (the sun is high, the yard is flat, and the art ships no baked AO) and
## saves the single most expensive pass on a phone.
func _prune_shadow_casters() -> void:
	if _map_instance == null:
		return
	_shadow_pruned = 0
	for node in _map_instance.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.set_meta("shadow_pruned", true)
		_shadow_pruned += 1


func shadow_pruned_count() -> int:
	return _shadow_pruned


func _process(_delta: float) -> void:
	pass
