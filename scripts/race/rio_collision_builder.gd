class_name RioCollisionBuilder
extends RefCounted

## Builds the drivable ribbon + safety walls for the Rio track from the
## surveyed centreline (RioTrackData).
##
## The delivered Rio package road is a flat 8.25 m asphalt band with no camber
## profile (see RioTrackData.profile_y_at), so the generated ribbon uses the
## kerb line (WALL_OFFSET) and the real road height of every dense sample
## instead of the retired Gauntlet cross-section (PROFILE_OFFSETS/PROFILE_Y).

static func _ribbon_faces() -> PackedVector3Array:
	var faces := PackedVector3Array()
	var rights := RioTrackData.dense_rights()
	var points := RioTrackData.dense_points()
	var n := points.size()
	var half_width: float = RioTrackData.WALL_OFFSET
	for i in range(n):
		var j := (i + 1) % n
		var pi: Vector3 = points[i] as Vector3
		var pj: Vector3 = points[j] as Vector3
		var ri: Vector3 = rights[i] as Vector3
		var rj: Vector3 = rights[j] as Vector3
		var a: Vector3 = pi - ri * half_width
		var b: Vector3 = pi + ri * half_width
		var c: Vector3 = pj - rj * half_width
		var d: Vector3 = pj + rj * half_width
		faces.append_array(PackedVector3Array([a, c, b, b, c, d, a, b, c, b, d, c]))
	return faces

static func build_collision() -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = "RioCollision"
	body.collision_layer = 1  # L1: drivable ribbon (cars + camera)
	var shape := ConcavePolygonShape3D.new()
	shape.set_faces(_ribbon_faces())
	var node := CollisionShape3D.new()
	node.name = "BankedRibbon"
	node.shape = shape
	body.add_child(node)
	return body

## Visual road ribbon mesh (flat bottom) so cars have something to drive on
## and the diorama sits underneath.
static func build_visual_ribbon() -> MeshInstance3D:
	var points := RioTrackData.dense_points()
	var rights := RioTrackData.dense_rights()
	var flat_offset := 5.5
	var y_alt := -0.05
	var verts: Array[Vector3] = []
	var uv_data: Array[Vector2] = []
	var idx: Array[int] = []
	var n := points.size()
	for i in range(n):
		var j := (i + 1) % n
		var p: Vector3 = points[i]
		var r: Vector3 = rights[i] as Vector3
		var edge: Vector3 = p + r * flat_offset
		var le: Vector3 = p - r * flat_offset
		edge.y = RioTrackData.FLAT_Y + y_alt
		le.y = RioTrackData.FLAT_Y + y_alt
		verts.append(edge)
		verts.append(le)
		var u := fmod(float(i) / float(n) * 40.0, 1.0)
		uv_data.append(Vector2(u, 0.0))
		uv_data.append(Vector2(u, 1.0))
	for i in range(n):
		var j := (i + 1) % n
		var a := 2 * i
		var b := 2 * i + 1
		var c := 2 * j
		var d := 2 * j + 1
		# single consistent winding: two triangles per quad
		idx.append(a); idx.append(b); idx.append(c)
		idx.append(b); idx.append(d); idx.append(c)
	var mesh := ArrayMesh.new()
	var arr := PackedVector3Array(verts)
	var uvs := PackedVector2Array(uv_data)
	var mesh_data: Array = []
	mesh_data.resize(Mesh.ARRAY_MAX)
	mesh_data[Mesh.ARRAY_VERTEX] = arr
	mesh_data[Mesh.ARRAY_TEX_UV] = uvs
	mesh_data[Mesh.ARRAY_INDEX] = PackedInt32Array(idx)
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, mesh_data)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.18, 0.18, 0.20)
	mat.roughness = 0.92
	mat.metallic = 0.0
	var mi := MeshInstance3D.new()
	mi.name = "RioRoadRibbon"
	mi.mesh = mesh
	mi.material_override = mat
	return mi
