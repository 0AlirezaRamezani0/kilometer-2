extends SceneTree

## Diagnostic: samples the package's flat sand/sea apron along z lines and prints
## two arrays for RioCoastExtension:
##   SHORE_X  - inner edge of the package sea band (min x of flat sea triangles)
##   OCEAN_X  - outer edge of the package sea band (max x of flat sea triangles)
## Buildings and other tall atlas faces are ignored by the y filter.

const GLB := "res://assets/race/rio_package/rio_track.glb"
const ATLAS := "res://assets/race/rio_package/rio_track_rioTex.jpg"


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var img := (load(ATLAS) as Texture2D).get_image()
	var w := img.get_width()
	var h := img.get_height()
	var track := (load(GLB) as PackedScene).instantiate() as Node3D
	root.add_child(track)
	await process_frame
	var mi := track.find_child("Track_Main", true, false) as MeshInstance3D
	var arr := mi.mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var uvs: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV]
	var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	var off := RioTrackData.MAP_Y_OFFSET
	var shore: Array[float] = []
	var ocean: Array[float] = []
	var zs: Array[float] = []
	var z := -250.0
	while z <= 260.0:
		var sea_x0 := 1e9
		var sea_x1 := -1e9
		var sand_x1 := -1e9
		for t in range(0, idx.size(), 3):
			var a := idx[t]
			var c := idx[t + 1]
			var d := idx[t + 2]
			var pa := verts[a]
			var pc := verts[c]
			var pd := verts[d]
			var ymin := minf(pa.y, minf(pc.y, pd.y)) + off
			var ymax := maxf(pa.y, maxf(pc.y, pd.y)) + off
			if ymin < 0.2 or ymax > 0.45:
				continue
			if not (_z_span(pa.z, pc.z, pd.z, z)):
				continue
			var xs := _cross_xs(pa, pc, pd, z)
			if xs.size() < 2:
				continue
			var xmin := minf(xs[0], xs[1])
			var xmax := maxf(xs[0], xs[1])
			var uv := (uvs[a] + uvs[c] + uvs[d]) / 3.0
			var px := img.get_pixel(clampi(int(uv.x * w), 0, w - 1), clampi(int(uv.y * h), 0, h - 1))
			if px.b > px.r + 0.06 and px.g > px.r + 0.04:
				sea_x0 = minf(sea_x0, xmin)
				sea_x1 = maxf(sea_x1, xmax)
			elif px.r > 0.55 and px.g > 0.47 and px.b < px.g - 0.05 and px.r - px.b > 0.10:
				if xmax < 175.0:
					sand_x1 = maxf(sand_x1, xmax)
		zs.append(z)
		shore.append(sea_x0)
		ocean.append(sea_x1)
		print("z=%6.1f sand_x1=%.2f sea_x0=%.2f sea_x1=%.2f" % [z, sand_x1, sea_x0, sea_x1])
		z += 10.0
	print("SHORE_X: ", shore)
	print("OCEAN_X: ", ocean)
	quit(0)


func _z_span(z0: float, z1: float, z2: float, z: float) -> bool:
	return minf(z0, minf(z1, z2)) <= z and z <= maxf(z0, maxf(z1, z2))


func _cross_xs(pa: Vector3, pc: Vector3, pd: Vector3, z: float) -> Array[float]:
	var out: Array[float] = []
	var poly := [Vector2(pa.x, pa.z), Vector2(pc.x, pc.z), Vector2(pd.x, pd.z)]
	for i in range(3):
		var p0: Vector2 = poly[i]
		var p1: Vector2 = poly[(i + 1) % 3]
		if (p0.y <= z) != (p1.y <= z):
			var f: float = (z - p0.y) / (p1.y - p0.y)
			out.append(p0.lerp(p1, f).x)
		elif absf(p0.y - z) < 0.001:
			out.append(p0.x)
	return out
