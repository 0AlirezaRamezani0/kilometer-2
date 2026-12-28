class_name RioPackageCollision
extends RefCounted

## Drivable surface + barriers for the ACTIVE package map.
##
## Why this exists (measured, see 03_SOURCE_AND_ASSET_AUDIT/):
##   * The delivered package `rio_track.glb` ships simplified collision
##     (COL_Terrain / COL_Wall_A / COL_Wall_B). Standalone it is fine, but two
##     spots make a lap impossible for a 4 m car:
##       - s ~= 1064 m: a COL_Wall_B segment runs ACROSS the road (rays from the
##         centreline hit it 4.0 m left AND 4.2 m right of the centre, 19 m ahead);
##       - s ~= 112 m : a dissolved COL_Terrain facet protrudes ~0.4 m above the
##         asphalt and stops every car dead (worst_stall = infinite, recoveries).
##   * The game's own architecture never relied on the diorama for physics: the
##     race always drove a game-built ribbon + safety walls.
## So the race keeps the package as the visual world and rebuilds the drivable
## ribbon and the two barriers from the package centreline
## (`DOCS/Track_Centerline.csv`, 8.25 m asphalt). The GLB itself is not edited.

## Round 3 (owner report: "the colliders are not synced with the car / the map")
## retuned the drivable volume so it matches the road the player can see:
##   * the deck now ends exactly at the painted asphalt edge (4.125 m half width,
##     the same number the package uses for its own barriers) instead of at 4.0 m;
##   * the 0.9 m graded shoulder ramp is gone. It was invisible and it lifted the
##     car ~0.9 m whenever it drifted wide, which read as "the car is not on the
##     road any more";
##   * the barrier moved from 5.0 m (on the sidewalk, 0.9 m outside the asphalt)
##     to 4.35 m, so the car is stopped where the kerb is, not in the middle of a
##     pavement nobody can see a wall on.
const DECK_HALF_WIDTH := 4.125
const APRON_HALF_WIDTH := 4.35      ## flat lip outside the paint, no ramp
const WALL_OFFSET := 4.35
const WALL_HEIGHT := 1.0
const WALL_FOOT_DEPTH := 0.6        ## barrier starts under the deck: no gap at the seam
## Round 4 (owner report: "the cars sit higher than the road"): this used to be
## +0.02, which put the drivable deck ~23 mm ABOVE the rendered asphalt (the
## visual Track_Main mesh sits ~3 mm under the centreline samples), so every car
## rested on an invisible plane and its wheels visibly floated over the paint.
## Measured with qa/k2g_visual_road.gd: deck-visual was +0.0229..+0.0242 m.
## -0.004 puts the wheels on the paint itself (a 4 mm sink is invisible and
## removes the last bit of daylight under the tyres).
const DECK_LIFT := -0.004


static func _quad(faces: PackedVector3Array, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	faces.append_array(PackedVector3Array([a, b, c, b, d, c]))
	faces.append_array(PackedVector3Array([a, c, b, b, c, d]))


static func build() -> StaticBody3D:
	var points := RioTrackData.dense_points()
	var rights := RioTrackData.dense_rights()
	var n := points.size()
	var faces := PackedVector3Array()
	for i in range(n):
		var j := (i + 1) % n
		var pi: Vector3 = points[i]
		var pj: Vector3 = points[j]
		var ri: Vector3 = rights[i]
		var rj: Vector3 = rights[j]
		var lift := Vector3.UP * DECK_LIFT
		# flat deck, exactly the painted asphalt
		_quad(faces,
			pi + ri * DECK_HALF_WIDTH + lift, pi - ri * DECK_HALF_WIDTH + lift,
			pj + rj * DECK_HALF_WIDTH + lift, pj - rj * DECK_HALF_WIDTH + lift)
		for side in [1.0, -1.0]:
			# flat apron between the paint and the barrier (no invisible ramp)
			_quad(faces,
				pi + ri * DECK_HALF_WIDTH * side + lift, pi + ri * APRON_HALF_WIDTH * side + lift,
				pj + rj * DECK_HALF_WIDTH * side + lift, pj + rj * APRON_HALF_WIDTH * side + lift)
			# barrier: vertical ribbon sitting on the apron edge
			var wall_bot_i: Vector3 = pi + ri * WALL_OFFSET * side - Vector3.UP * WALL_FOOT_DEPTH
			var wall_bot_j: Vector3 = pj + rj * WALL_OFFSET * side - Vector3.UP * WALL_FOOT_DEPTH
			var wall_top_i: Vector3 = pi + ri * WALL_OFFSET * side + Vector3.UP * WALL_HEIGHT
			var wall_top_j: Vector3 = pj + rj * WALL_OFFSET * side + Vector3.UP * WALL_HEIGHT
			_quad(faces, wall_bot_i, wall_top_i, wall_bot_j, wall_top_j)
	var body := StaticBody3D.new()
	body.name = "RioPackageDrivable"
	body.collision_layer = 1
	body.collision_mask = 1
	var shape := ConcavePolygonShape3D.new()
	shape.set_faces(faces)
	var node := CollisionShape3D.new()
	node.name = "DeckAndBarriers"
	node.shape = shape
	body.add_child(node)
	return body


## The package's own collision bodies are switched off (not deleted, not edited):
## the GLB keeps them for anyone using the asset standalone.
static func disable_package_collision(track: Node3D) -> Array[String]:
	var disabled: Array[String] = []
	for path in ["Rio_Track/Collision/COL_Terrain", "Rio_Track/Collision/COL_Wall_A", "Rio_Track/Collision/COL_Wall_B"]:
		var body := track.get_node_or_null(path) as StaticBody3D
		if body == null:
			continue
		body.collision_layer = 0
		body.collision_mask = 0
		disabled.append(path)
	return disabled
