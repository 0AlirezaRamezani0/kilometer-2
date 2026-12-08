extends SceneTree

## Build-time asset generator (run headless, NOT shipped in exports).
## Derives the brake-segment emission mask for the textured taillight lenses
## from the IMPORTED materials' own albedo textures, so the mask always matches
## the engine's UV orientation exactly. Red-dominant texels are kept (boosted);
## everything else goes black — so only the lens's red segments ever glow.
##    godot --headless --path . --script res://tools/make_tail_lens_masks.gd
## Output: assets/vehicle/replacements/<slug>/tail_brake_mask.png (Pars only
## in practice: Dena/206 lenses are flat-colour materials, no texture to mask).

const CARS := [
	["veh_03_ikco_dena_plus", "dena_plus"],
	["veh_04_ikco_peugeot_pars_tu5", "pars_tu5"],
	["veh_05_peugeot_206_sd", "206_sd"],
]
const LENS_INCLUDES := ["taillight", "tail_lamp", "breaklight", "brake_light", "ruby_red"]
const LENS_EXCLUDES := ["housing", "amber", "turn", "reverse", "crystal", "reflector", "chrome"]


func _initialize() -> void:
	SettingsManager.load_settings()
	for car in CARS:
		await _process_car(car[0])
	quit(0)


func _process_car(vid: String) -> void:
	var idx := VehicleCatalog.find_index_by_id(vid)
	var showcase := (load(VehicleCatalog.get_entry(idx)["showcase_scene"]) as PackedScene).instantiate()
	root.add_child(showcase)
	for _f in range(3):
		await process_frame
	var model := showcase.find_child("Model", true, false) as Node
	if model == null or model.scene_file_path.is_empty():
		print("%s: no model node, skipped" % vid)
		showcase.queue_free()
		return
	var out_path := model.scene_file_path.get_base_dir() + "/tail_brake_mask.png"
	var inv: Transform3D = (showcase.find_child("*Visual*", true, false) as Node3D).global_transform.affine_inverse()
	var found := false
	var stack: Array[Node] = [showcase]
	while not stack.is_empty() and not found:
		var n: Node = stack.pop_back()
		for ch in n.get_children():
			stack.append(ch)
		if not (n is MeshInstance3D):
			continue
		var mi := n as MeshInstance3D
		if mi.mesh == null:
			continue
		for i in range(mi.mesh.get_surface_count()):
			var mat := mi.get_active_material(i) as StandardMaterial3D
			if mat == null or mat.albedo_texture == null:
				continue
			var key := (mat.resource_name + " " + mi.name).to_lower()
			if not _is_brake_lens(key):
				continue
			var cz := _surface_center_z(mi, i, inv)
			if cz > -0.35:  # rear zone only
				continue
			_derive_mask(mat.albedo_texture.get_image(), out_path)
			print("%s: mask -> %s" % [vid, out_path])
			found = true
			break
	if not found:
		print("%s: no textured rear lens (flat emission path)" % vid)
	showcase.queue_free()
	await process_frame


func _is_brake_lens(key: String) -> bool:
	for inc in LENS_INCLUDES:
		if key.contains(inc):
			for exc in LENS_EXCLUDES:
				if key.contains(exc):
					return false
			return true
	return false


func _surface_center_z(mi: MeshInstance3D, surf: int, inv: Transform3D) -> float:
	var arrays := mi.mesh.surface_get_arrays(surf)
	if arrays.is_empty() or arrays[Mesh.ARRAY_VERTEX].is_empty():
		return 0.0
	var xf := inv * mi.global_transform
	var lo := 1e9
	var hi := -1e9
	for v in arrays[Mesh.ARRAY_VERTEX]:
		var z := (xf * (v as Vector3)).z
		lo = minf(lo, z)
		hi = maxf(hi, z)
	return (lo + hi) * 0.5


func _derive_mask(src: Image, out_path: String) -> void:
	var img: Image = src.duplicate()
	img.convert(Image.FORMAT_RGB8)
	var w := img.get_width()
	var h := img.get_height()
	var red := Image.create(w, h, false, Image.FORMAT_RGB8)
	for y in range(h):
		for x in range(w):
			var c: Color = img.get_pixel(x, y)
			if c.r > 0.43 and c.r - c.g > 0.18 and c.r - c.b > 0.18:
				red.set_pixel(x, y, Color(1, 1, 1))
			else:
				red.set_pixel(x, y, Color(0, 0, 0))
	# 3x3 majority pass: drop isolated specks, fill pinholes inside segments.
	var cleaned := Image.create(w, h, false, Image.FORMAT_RGB8)
	for y in range(h):
		for x in range(w):
			var votes := 0
			for dy in range(-1, 2):
				for dx in range(-1, 2):
					var yy := clampi(y + dy, 0, h - 1)
					var xx := clampi(x + dx, 0, w - 1)
					if red.get_pixel(xx, yy).r > 0.5:
						votes += 1
			cleaned.set_pixel(x, y, Color(1, 1, 1) if votes >= 4 else Color(0, 0, 0))
	# Final mask: original lens colour, boosted, only where red; soft 1px blur edge.
	var mask := Image.create(w, h, false, Image.FORMAT_RGB8)
	for y in range(h):
		for x in range(w):
			var keep: bool = cleaned.get_pixel(x, y).r > 0.5
			var c: Color = img.get_pixel(x, y)
			if keep:
				mask.set_pixel(x, y, Color(minf(1.0, c.r * 1.7), minf(1.0, c.g * 1.7), minf(1.0, c.b * 1.7)))
			else:
				mask.set_pixel(x, y, Color(0, 0, 0))
	mask.save_png(ProjectSettings.globalize_path(out_path))
