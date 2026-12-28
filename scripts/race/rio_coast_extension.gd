class_name RioCoastExtension
extends RefCounted

## Runtime extension of the Rio package's coastal strip.
##
## The package's track/city mesh (`Track_Main`) paints a narrow beach (~20 m)
## and a narrow sea band (~30 m) on its outer apron, and both stop at the map
## border. The owner asked for a bigger beach and a bigger sea, so this builder
## adds two world-space meshes next to the package (the GLB itself is never
## edited):
##   * a wider sand beach that starts just inside the old sand/sea line and
##     reaches `EXTRA_BEACH_M` metres further into the water, and
##   * open sea from the new waterline out to `FAR_X` metres on every side.
## The new sea sits above the package's old sea band (y 0.40 vs 0.31) and
## starts inside the new beach, so the old teal band is fully hidden.
## The sea is unshaded: a tiled photo of real water (`rio_sea_water.jpg`) gives
## the ripples, and near the waterline it fades into a turquoise shallow colour
## (shader `assets/shaders/rio_sea.gdshader`). It blends into the sky's own sea
## half through the depth fog.
## The new beach tapers to zero width just past the map ends.
##
## All coordinates are Godot world metres after `RioTrackData.MAP_Y_OFFSET`.
## The measured profile comes from `qa/rio/probe_shore_gap.gd`: at every 10 m
## z line, the inner and outer edge of the old flat sea band (`SHORE_X`,
## `OCEAN_X`; its height is y 0.31).

const SAND_TEXTURE := "res://assets/race/rio_package/rio_beach_sand.jpg"
const SEA_TEXTURE := "res://assets/race/rio_package/rio_sea_water.jpg"
const SEA_SHADER := "res://assets/shaders/rio_sea.gdshader"

## Measured coastal profile at z = -250, -240, ... 200 (probe_shore_gap.gd):
## SHORE_X is the inner edge of the package sea band at that exact z line
## (min x of the flat sea triangles), OCEAN_X is its outer edge. The old sand
## apron visually ends about 3 m inland of SHORE_X (wet-sand strip).
const SHORE_Z0 := -250.0
const SHORE_Z_STEP := 10.0
const SHORE_X: PackedFloat32Array = [
	37.84, 39.54, 51.17, 60.99, 69.14, 75.50, 79.57, 81.61, 82.54, 83.05,
	83.41, 83.32, 82.77, 82.12, 81.72, 81.76, 82.01, 82.34, 82.78, 83.38,
	84.19, 85.25, 86.61, 88.22, 90.05, 92.11, 94.36, 96.76, 99.32, 102.14,
	105.27, 108.60, 112.06, 115.56, 119.00, 122.32, 125.75, 129.20, 132.29, 134.67,
	136.51, 137.82, 138.47, 138.72, 136.91, 134.41,
]
const OCEAN_X: PackedFloat32Array = [
	73.61, 82.32, 90.61, 97.87, 103.68, 108.96, 111.64, 114.32, 115.72, 116.63,
	116.52, 116.18, 115.53, 115.03, 114.65, 114.95, 115.30, 115.72, 116.12, 116.51,
	117.60, 118.86, 120.43, 122.26, 124.20, 126.19, 128.47, 131.01, 133.93, 136.99,
	140.33, 143.60, 146.82, 150.19, 153.56, 156.92, 159.47, 161.55, 163.44, 165.34,
	166.35, 167.01, 167.28, 166.02, 164.77, 163.52,
]
## Coastline slope outside the measured range (m of x per m of z).
const SHORE_SLOPE_BEFORE := 0.7
const SHORE_SLOPE_AFTER := -0.25

const SEA_LEVEL_Y := 0.40          ## new sea plane; 9 cm over the old sea band (0.31)
const SAND_TOP_Y := 0.43           ## new beach crest; 2 cm over the old sand (0.41)
const SAND_WATERLINE_Y := 0.26     ## beach slope down to the waterline
const SAND_INNER_OVERLAP_M := 4.5  ## sand reaches this far over the old beach / wet strip
const EXTRA_BEACH_M := 26.0        ## new sand beyond the old sea band (outer edge)
const TAPER_IN_M := [-258.0, -225.0]  ## z range where the new beach fades in
const TAPER_OUT_M := [232.0, 262.0]   ## z range where it fades out again
const SAND_TILE_M := 7.0
const FAR_X := 2400.0
const Z_EXTENT := 2600.0
const BEACH_Z0 := -265.0
const BEACH_Z1 := 265.0
## Sea colours (sRGB, unshaded): shallow water at the waterline and the deep
## tint of the photo texture `SHALLOW_WIDTH_M` metres out (see rio_sea.gdshader).
const SEA_SHALLOW_COLOR := Color(0.30, 0.66, 0.78, 1.0)
const SEA_DEEP_COLOR := Color(0.20, 0.48, 0.69, 1.0)
const SEA_DEEP_TINT := Color(0.88, 0.92, 0.96, 1.0)
const SHALLOW_WIDTH_M := 70.0
const SEA_TILE_M := 16.0


static func _table_at(table: PackedFloat32Array, z: float) -> float:
	var last := table.size() - 1
	var z_last := SHORE_Z0 + float(last) * SHORE_Z_STEP
	if z < SHORE_Z0:
		return table[0] - SHORE_SLOPE_BEFORE * (SHORE_Z0 - z)
	if z > z_last:
		return table[last] + SHORE_SLOPE_AFTER * (z - z_last)
	var f := (z - SHORE_Z0) / SHORE_Z_STEP
	var i := clampi(int(floor(f)), 0, last - 1)
	return lerpf(table[i], table[i + 1], f - float(i))


## Old sand/sea boundary at any z (linear continuation past the surveyed range).
static func shore_x(z: float) -> float:
	return _table_at(SHORE_X, z)


## Old outer sea edge at any z.
static func ocean_x(z: float) -> float:
	return _table_at(OCEAN_X, z)


## Width of one beach section at z: it covers the old sea band and adds
## EXTRA_BEACH_M of new sand, and tapers to nothing past the map ends.
static func beach_width(z: float) -> float:
	var t := smoothstep(TAPER_IN_M[0], TAPER_IN_M[1], z) * (1.0 - smoothstep(TAPER_OUT_M[0], TAPER_OUT_M[1], z))
	return (ocean_x(z) - shore_x(z) + EXTRA_BEACH_M) * t


## Shore-side inner edge of the sea at z: starts under the new beach so the
## old sea band is covered.
static func sea_inner_x(z: float) -> float:
	return shore_x(z) + beach_width(z) * 0.5 - 3.0


static func build() -> Node3D:
	var root := Node3D.new()
	root.name = "CoastExtension"
	root.add_child(_build_beach())
	root.add_child(_build_sea())
	return root


static func _build_beach() -> MeshInstance3D:
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	var step := 5.0
	var rows := int(round((BEACH_Z1 - BEACH_Z0) / step)) + 1
	for r in range(rows):
		var z := BEACH_Z0 + float(r) * step
		var shore := shore_x(z)
		var w := beach_width(z)
		var xs := [shore - minf(w, SAND_INNER_OVERLAP_M), shore + w * 0.55, shore + w]
		var ys := [SAND_TOP_Y, SAND_TOP_Y - 0.01, SAND_WATERLINE_Y]
		for k in range(3):
			verts.append(Vector3(xs[k], ys[k], z))
			normals.append(Vector3.UP)
			uvs.append(Vector2(xs[k] / SAND_TILE_M, z / SAND_TILE_M))
	for r in range(rows - 1):
		for k in range(2):
			var a := r * 3 + k
			var b := a + 3
			# Clockwise seen from above (Godot front face).
			indices.append_array(PackedInt32Array([a, a + 1, b, a + 1, b + 1, b]))
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, _sand_material())
	var mi := MeshInstance3D.new()
	mi.name = "BeachExtension"
	mi.mesh = mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


static func _build_sea() -> MeshInstance3D:
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	var step := 20.0
	var rows := int(round(2.0 * Z_EXTENT / step)) + 1
	var cols := 3
	for r in range(rows):
		var z := -Z_EXTENT + float(r) * step
		var x_in := sea_inner_x(z)
		var xs := [x_in, x_in + SHALLOW_WIDTH_M, FAR_X]
		# Vertex colour: rgb = deep tint, a = shallow weight (1 at the waterline, 0 out at sea).
		var cs := [
			Color(1.0, 1.0, 1.0, 1.0),
			Color(SEA_DEEP_TINT.r, SEA_DEEP_TINT.g, SEA_DEEP_TINT.b, 0.0),
			Color(SEA_DEEP_TINT.r, SEA_DEEP_TINT.g, SEA_DEEP_TINT.b, 0.0),
		]
		for c in range(cols):
			verts.append(Vector3(xs[c], SEA_LEVEL_Y, z))
			normals.append(Vector3.UP)
			colors.append(cs[c])
			uvs.append(Vector2(xs[c] / SEA_TILE_M, z / SEA_TILE_M))
	for r in range(rows - 1):
		for c in range(cols - 1):
			var a := r * cols + c
			var b := a + cols
			indices.append_array(PackedInt32Array([a, a + 1, b, a + 1, b + 1, b]))
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, _sea_material())
	var mi := MeshInstance3D.new()
	mi.name = "SeaExtension"
	mi.mesh = mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


static func _sand_material() -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = load(SAND_TEXTURE) as Texture2D
	mat.albedo_color = Color(0.62, 0.64, 0.68)
	mat.roughness = 0.95
	mat.metallic = 0.0
	mat.metallic_specular = 0.25
	mat.texture_repeat = true
	return mat


static func _sea_material() -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = load(SEA_SHADER) as Shader
	mat.set_shader_parameter("sea_texture", load(SEA_TEXTURE) as Texture2D)
	mat.set_shader_parameter("shallow_color", Vector3(SEA_SHALLOW_COLOR.r, SEA_SHALLOW_COLOR.g, SEA_SHALLOW_COLOR.b))
	return mat
