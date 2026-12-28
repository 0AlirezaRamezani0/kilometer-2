extends SceneTree

## Diagnostic: classifies Track_Main triangles by the colour of the atlas pixel
## they sample, so the sea / sand / road footprints can be measured in world
## coordinates (after the MAP_Y_OFFSET lift).

const GLB := "res://assets/race/rio_package/rio_track.glb"
const ATLAS := "res://assets/race/rio_package/rio_track_rioTex.jpg"


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var tex := load(ATLAS) as Texture2D
	var img := tex.get_image()
	var w := img.get_width()
	var h := img.get_height()
	var packed := load(GLB) as PackedScene
	var track := packed.instantiate() as Node3D
	root.add_child(track)
	await process_frame
	var mi := track.find_child("Track_Main", true, false) as MeshInstance3D
	var mesh := mi.mesh
	for s in range(mesh.get_surface_count()):
		var arr := mesh.surface_get_arrays(s)
		var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var uvs: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV]
		var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
		print("surface ", s, " verts ", verts.size(), " tris ", idx.size() / 3)
		var buckets := {}
		for t in range(0, idx.size(), 3):
			var a := idx[t]
			var c := idx[t + 1]
			var d := idx[t + 2]
			var uv := (uvs[a] + uvs[c] + uvs[d]) / 3.0
			var px := img.get_pixel(clampi(int(uv.x * w), 0, w - 1), clampi(int(uv.y * h), 0, h - 1))
			var key := _classify(px)
			var b: Dictionary = buckets.get(key, {"n": 0, "area": 0.0, "x0": 1e9, "x1": -1e9, "z0": 1e9, "z1": -1e9, "y0": 1e9, "y1": -1e9, "uv0": Vector2(9, 9), "uv1": Vector2(-9, -9)})
			b["n"] += 1
			var pa := verts[a]
			var pc := verts[c]
			var pd := verts[d]
			b["area"] += (pc - pa).cross(pd - pa).length() * 0.5
			for p in [pa, pc, pd]:
				b["x0"] = minf(b["x0"], p.x)
				b["x1"] = maxf(b["x1"], p.x)
				b["y0"] = minf(b["y0"], p.y + RioTrackData.MAP_Y_OFFSET)
				b["y1"] = maxf(b["y1"], p.y + RioTrackData.MAP_Y_OFFSET)
				b["z0"] = minf(b["z0"], p.z)
				b["z1"] = maxf(b["z1"], p.z)
			b["uv0"] = Vector2(minf(b["uv0"].x, uv.x), minf(b["uv0"].y, uv.y))
			b["uv1"] = Vector2(maxf(b["uv1"].x, uv.x), maxf(b["uv1"].y, uv.y))
			buckets[key] = b
		for k in buckets:
			var b: Dictionary = buckets[k]
			print("  ", k, " n=", b["n"], " area=%.0f" % b["area"], " x=[%.0f..%.0f]" % [b["x0"], b["x1"]], " y=[%.1f..%.1f]" % [b["y0"], b["y1"]], " z=[%.0f..%.0f]" % [b["z0"], b["z1"]], " uv=[%.3f..%.3f, %.3f..%.3f]" % [b["uv0"].x, b["uv1"].x, b["uv0"].y, b["uv1"].y])
	quit(0)


func _classify(c: Color) -> String:
	if c.b > c.r + 0.08 and c.g > c.r + 0.05:
		return "sea"
	if c.r > 0.55 and c.g > 0.47 and c.b < c.g - 0.06 and c.r - c.b > 0.12:
		return "sand"
	if c.v < 0.30:
		return "dark"
	return "other"
