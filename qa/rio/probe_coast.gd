extends SceneTree

## Diagnostic: prints the coastal strip profile (sand and sea footprint per
## 10 m z slice, world metres after MAP_Y_OFFSET) of Track_Main, classified by
## the colour of the atlas pixel each triangle samples.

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
	var bins := {}
	for t in range(0, idx.size(), 3):
		var a := idx[t]
		var c := idx[t + 1]
		var d := idx[t + 2]
		var pa := verts[a]
		var pc := verts[c]
		var pd := verts[d]
		var uv := (uvs[a] + uvs[c] + uvs[d]) / 3.0
		var px := img.get_pixel(clampi(int(uv.x * w), 0, w - 1), clampi(int(uv.y * h), 0, h - 1))
		var key := _classify(px)
		if key == "other":
			continue
		var y := (pa.y + pc.y + pd.y) / 3.0 + RioTrackData.MAP_Y_OFFSET
		var cz := (pa.z + pc.z + pd.z) / 3.0
		var kz := int(floor(cz / 10.0)) * 10
		var b: Dictionary = bins.get(kz, {})
		for q in [pa, pc, pd]:
			var k: String = key
			if not b.has(k):
				b[k] = {"x0": 1e9, "x1": -1e9, "y0": 1e9, "y1": -1e9}
			var e: Dictionary = b[k]
			e["x0"] = minf(e["x0"], q.x)
			e["x1"] = maxf(e["x1"], q.x)
			e["y0"] = minf(e["y0"], q.y + RioTrackData.MAP_Y_OFFSET)
			e["y1"] = maxf(e["y1"], q.y + RioTrackData.MAP_Y_OFFSET)
		if not b.has("_y"):
			b["_y"] = [y, y]
		b["_y"] = [minf(b["_y"][0], y), maxf(b["_y"][1], y)]
		b["_z"] = cz
		bins[kz] = b
	var keys := bins.keys()
	keys.sort()
	for kz in keys:
		var b: Dictionary = bins[kz]
		var line := "z=%5d " % kz
		for k in ["sand", "sea"]:
			if b.has(k):
				line += " | %s x=[%.1f..%.1f] y=[%.2f..%.2f]" % [k, b[k]["x0"], b[k]["x1"], b[k]["y0"], b[k]["y1"]]
		print(line)
	quit(0)


func _classify(c: Color) -> String:
	if c.b > c.r + 0.06 and c.g > c.r + 0.04:
		return "sea"
	if c.r > 0.55 and c.g > 0.47 and c.b < c.g - 0.05 and c.r - c.b > 0.10:
		return "sand"
	return "other"
