class_name ReplacementVehicleVisual
extends VehicleVisualModel

## Generic imported GLB rig for Dena Plus, Pars TU5, and Peugeot 206 SD.
## Models authored front=-Z are rotated by ModelPivot in the scene, matching K2's +Z physics.
var _paint_materials: Array[StandardMaterial3D] = []
var _glass_materials: Array[StandardMaterial3D] = []
var _glass_base_colors: Array[Color] = []
var _headlamp_materials: Array[StandardMaterial3D] = []
var _tail_materials: Array[StandardMaterial3D] = []
var _wheel_pivots: Array[Node3D] = []
var _headlight_spots: Array[SpotLight3D] = []
var _braking := false
var _body_lift: Node3D = null

## Lamp energies match the carpack rigs (saipa_visual_model.gd) exactly so all
## six cars read as one fleet: dim standby -> running tail -> full brake.
const _BRAKE_EMISSION := Color(0.90, 0.08, 0.05)
const _HEADLAMP_EMISSION := Color(0.92, 0.96, 1.0)
const _TAIL_OFF := 0.18
const _TAIL_RUNNING := 0.42
const _TAIL_BRAKE := 1.55
const _HEADLAMP_ON := 1.15

## A surface is a brake lens only when its MATERIAL is a red lens material AND
## its geometry sits in the rear zone. Mesh-name matching alone betrayed all
## three rigs: the Dena's merged "Headlights_And_Taillights" mesh matched the
## headlamp branch first (rear cluster glowed white), the 206's "breaklight_l/r"
## nodes carry no mesh at all, and the Pars strip's housing/lens share the
## "taillight" keyword. Cabin hints keep dashboard ruby-reds and gauge needles
## (which reuse lamp materials) dark.
const _BRAKE_LENS_INCLUDES := ["taillight", "tail_lamp", "breaklight", "brake_light", "ruby_red"]
const _BRAKE_LENS_EXCLUDES := ["housing", "amber", "turn", "reverse", "crystal", "reflector", "chrome", "nonred"]
const _HEADLAMP_INCLUDES := ["headlight", "headlamp", "drl", "lamp_glass", "lamp_lens"]
const _HEADLAMP_EXCLUDES := ["housing_dark", "reflector", "chrome", "nonred"]
const _CABIN_MESH_HINTS := ["needle", "gauge", "cluster", "dial", "steering", "seat", "tach", "speedo", "liner", "upholster"]

func _ready() -> void:
	_build_body_lift()
	_split_masked_tail_surfaces()
	_prepare_materials()
	_cache_wheels()
	_setup_headlight_rig()
	_apply_material_tuning()
	_update_headlights()


## Splits the imported model into a liftable "body" group and the wheel/hub subtree.
## The GLB authors body and wheels under one root; without this split a ride-height
## change moved the whole model and the wheels sank into the ground with the body.
## The lift node keeps an identity rest transform, so re-parenting is world-neutral.
func _build_body_lift() -> void:
	var flp := find_child("Wheel_FL_Pivot", true, false) as Node3D
	if flp == null:
		return
	# The split point is the node that holds BOTH the wheel subtree and the body
	# parts: the pivot's parent (206-style direct pivots) or, when the rig groups
	# wheels under a "Wheels" node (Dena/Pars), that node's parent.
	var host: Node3D = flp.get_parent() as Node3D
	var content: Node3D = host
	if host.name == "Wheels":
		content = host.get_parent() as Node3D
	if content == null:
		return
	var lift := Node3D.new()
	lift.name = "BodyLift"
	content.add_child(lift)
	_body_lift = lift
	for child in content.get_children():
		if child == lift or child == host:
			continue
		var nm := (child as Node3D).name
		# Wheel pivots, wheel dummies and hub-mounted brake calipers stay on the
		# ground with the wheels; everything else is body and may lift.
		if nm.begins_with("Wheel_") or nm.begins_with("wheel_") or nm == "Brake_Calipers_Static":
			continue
		content.remove_child(child)
		lift.add_child(child)

func _prepare_materials() -> void:
	_paint_materials.clear()
	_glass_materials.clear()
	_glass_base_colors.clear()
	_headlamp_materials.clear()
	_tail_materials.clear()
	var inv: Transform3D = global_transform.affine_inverse()
	var stack: Array[Node] = [self]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		for c in n.get_children():
			stack.append(c)
		if not (n is MeshInstance3D):
			continue
		var mi := n as MeshInstance3D
		if mi.mesh == null:
			continue
		for i in range(mi.mesh.get_surface_count()):
			var src := mi.get_active_material(i)
			if not (src is StandardMaterial3D):
				continue
			var original := src as StandardMaterial3D
			var key := (original.resource_name + " " + mi.name).to_lower()
			var role := ""
			if key.contains("body_paint") or key.contains("body paint") or key.contains("paint_primary") or key.contains("m_body_paint") or key.contains("primary"):
				role = "paint"
			elif key.contains("window_glass") or key.contains("window glass") or key.contains("glass_door") or key.contains("windshield") or key.contains("mat_window_glass"):
				role = "glass"
			elif _is_brake_lens_surface(key, mi, i, inv):
				role = "taillamp"
			elif _is_headlamp_surface(key, mi, i, inv):
				role = "headlamp"
			if role.is_empty():
				continue
			var mat := original.duplicate() as StandardMaterial3D
			if mat == null:
				continue
			mi.set_surface_override_material(i, mat)
			match role:
				"paint":
					_paint_materials.append(mat)
				"glass":
					_glass_materials.append(mat)
					_glass_base_colors.append(original.albedo_color)
				"headlamp":
					mat.emission_enabled = true
					mat.emission = _HEADLAMP_EMISSION
					mat.emission_energy_multiplier = 0.0
					_headlamp_materials.append(mat)
				"taillamp":
					# Flat lamp red for every brake lens (Dena Ruby_Red, the
					# 206 lens, the Pars CHMSL and the Pars strip's red segment
					# after _split_masked_tail_surfaces carved it into its own
					# surface). Only red-painted geometry ever glows. Every
					# lens also gets the reference cars' GLASS look: a deep
					# red tint, glossy and alpha-blended, so the lamp reads
					# as dark glass against any body colour (the 206's red
					# body swallowed the old bright-red plastic lens).
					mat.emission_enabled = true
					mat.emission = _BRAKE_EMISSION
					mat.albedo_texture = null
					mat.albedo_color = Color(0.42, 0.05, 0.04, 0.85)
					mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
					mat.roughness = 0.07
					mat.metallic = 0.0
					mat.emission_energy_multiplier = _TAIL_OFF
					_tail_materials.append(mat)

## Pre-pass for textured tail lenses (the Pars strip): the lens texture paints
## its segments — red brake, amber turn, white reverse — on one surface. Using
## the build-time red-segment mask we split that surface's faces into a red
## segment surface (which then takes the SAME flat lamp-red material as every
## other brake lens) and a NonRed remainder that never glows. Splitting beats
## emission textures: it is renderer-agnostic and matches the reference cars.
func _split_masked_tail_surfaces() -> void:
	var mask_path := _tail_mask_path()
	if mask_path == "":
		return
	var mask_img: Image = (load(mask_path) as Texture2D).get_image()
	var stack: Array[Node] = [self]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		for c in n.get_children():
			stack.append(c)
		if not (n is MeshInstance3D):
			continue
		var mi := n as MeshInstance3D
		if mi.mesh == null:
			continue
		for i in range(mi.mesh.get_surface_count()):
			var mat := mi.get_active_material(i)
			if not (mat is StandardMaterial3D):
				continue
			var m := mat as StandardMaterial3D
			if m.albedo_texture == null:
				continue
			var key := (m.resource_name + " " + mi.name).to_lower()
			if not _has_any(key, _BRAKE_LENS_INCLUDES):
				continue
			if _has_any(key, _BRAKE_LENS_EXCLUDES) or _has_any(key, _CABIN_MESH_HINTS) or key.contains("third_brake"):
				continue
			if not _is_rear_surface(mi, i):
				continue
			_split_surface_by_mask(mi, i, m, mask_img)

## Rear-zone test for the split pre-pass (front is +Z in the rig frame).
func _is_rear_surface(mi: MeshInstance3D, surf: int) -> bool:
	var arrays: Array = mi.mesh.surface_get_arrays(surf)
	if arrays.is_empty() or arrays[Mesh.ARRAY_VERTEX].is_empty():
		return false
	var lo := Vector3(1e9, 1e9, 1e9)
	var hi := Vector3(-1e9, -1e9, -1e9)
	var xf: Transform3D = global_transform.affine_inverse() * mi.global_transform
	for v in arrays[Mesh.ARRAY_VERTEX]:
		var w: Vector3 = xf * (v as Vector3)
		lo = Vector3(minf(lo.x, w.x), minf(lo.y, w.y), minf(lo.z, w.z))
		hi = Vector3(maxf(hi.x, w.x), maxf(hi.y, w.y), maxf(hi.z, w.z))
	return (lo.z + hi.z) * 0.5 < -0.35

## Rebuilds mi.mesh with surface `surf` replaced by two surfaces: faces whose
## UVs land on the mask's red segment, and the rest. Red faces get a flat
## dark-red lens material (classified as a normal flat brake lens later); the
## remainder keeps the original look under a renamed material so no state ever
## lights it. Returns true when the split happened.
func _split_surface_by_mask(mi: MeshInstance3D, surf: int, src_mat: StandardMaterial3D, mask: Image) -> bool:
	var mesh := mi.mesh
	var arrays: Array = mesh.surface_get_arrays(surf)
	if arrays.is_empty() or arrays[Mesh.ARRAY_TEX_UV] == null:
		return false
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
	var norms: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL] if arrays[Mesh.ARRAY_NORMAL] != null else PackedVector3Array()
	var has_norm: bool = norms.size() == verts.size()
	var tri_count: int = (idx.size() / 3) if not idx.is_empty() else (verts.size() / 3)
	if tri_count == 0:
		return false
	var mw: int = mask.get_width()
	var mh: int = mask.get_height()
	var red_v := PackedVector3Array()
	var red_uv := PackedVector2Array()
	var red_n := PackedVector3Array()
	var rest_v := PackedVector3Array()
	var rest_uv := PackedVector2Array()
	var rest_n := PackedVector3Array()
	for f in range(tri_count):
		var red_score := 0
		for k in range(3):
			var vi0 := idx[f * 3 + k] if not idx.is_empty() else f * 3 + k
			var uv := uvs[vi0]
			var px := int(fposmod(uv.x, 1.0) * mw) % mw
			var py := int(fposmod(uv.y, 1.0) * mh) % mh
			if mask.get_pixel(px, py).r > 0.25:
				red_score += 1
		var is_red := red_score >= 2
		for k in range(3):
			var vi1: int = idx[f * 3 + k] if not idx.is_empty() else f * 3 + k
			if is_red:
				red_v.append(verts[vi1])
				red_uv.append(uvs[vi1])
				if has_norm:
					red_n.append(norms[vi1])
			else:
				rest_v.append(verts[vi1])
				rest_uv.append(uvs[vi1])
				if has_norm:
					rest_n.append(norms[vi1])
	if red_v.is_empty() or rest_v.is_empty():
		return false
	# The red segment's material: the reference cars' lamp glass (deep red
	# tint, glossy, alpha-blended), no texture — it flows through the flat
	# brake-lamp path like every other lens.
	var red_mat := src_mat.duplicate() as StandardMaterial3D
	red_mat.resource_name = src_mat.resource_name
	red_mat.albedo_texture = null
	red_mat.albedo_color = Color(0.42, 0.05, 0.04, 0.85)
	red_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	red_mat.roughness = 0.07
	red_mat.metallic = 0.0
	# The remainder keeps the original textured look but is excluded from every
	# lamp classification so it never glows.
	var rest_mat := src_mat.duplicate() as StandardMaterial3D
	rest_mat.resource_name = src_mat.resource_name + "_NonRed"
	var new_mesh := ArrayMesh.new()
	for j in range(mesh.get_surface_count()):
		if j == surf:
			_append_surface(new_mesh, red_v, red_uv, red_n, red_mat)
			_append_surface(new_mesh, rest_v, rest_uv, rest_n, rest_mat)
		else:
			new_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, mesh.surface_get_arrays(j))
			new_mesh.surface_set_material(new_mesh.get_surface_count() - 1, mi.get_active_material(j))
	mi.mesh = new_mesh
	return true

func _append_surface(mesh: ArrayMesh, verts: PackedVector3Array, uvs: PackedVector2Array, norms: PackedVector3Array, mat: StandardMaterial3D) -> void:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	if norms.size() == verts.size():
		arrays[Mesh.ARRAY_NORMAL] = norms
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(mesh.get_surface_count() - 1, mat)

## Path of the build-time red-segment mask (tools/make_tail_lens_masks.gd) that
## sits next to the imported GLB, when this rig's lens is textured.
func _tail_mask_path() -> String:
	var model := find_child("Model", true, false) as Node
	if model == null or model.scene_file_path.is_empty():
		return ""
	var p := model.scene_file_path.get_base_dir() + "/tail_brake_mask.png"
	return p if ResourceLoader.exists(p) else ""

func _surface_center(mi: MeshInstance3D, surf: int, inv: Transform3D) -> Vector3:
	var arrays := mi.mesh.surface_get_arrays(surf)
	if arrays.is_empty() or arrays[Mesh.ARRAY_VERTEX].is_empty():
		return Vector3.INF
	var lo := Vector3(1e9, 1e9, 1e9)
	var hi := Vector3(-1e9, -1e9, -1e9)
	var xf := inv * mi.global_transform
	for v in arrays[Mesh.ARRAY_VERTEX]:
		var w := xf * (v as Vector3)
		lo = Vector3(minf(lo.x, w.x), minf(lo.y, w.y), minf(lo.z, w.z))
		hi = Vector3(maxf(hi.x, w.x), maxf(hi.y, w.y), maxf(hi.z, w.z))
	return (lo + hi) * 0.5

func _has_any(key: String, words: Array) -> bool:
	for w in words:
		if key.contains(w):
			return true
	return false

## Rear zone: z < -0.35 m in the visual rig's local frame (front is +Z here).
func _is_brake_lens_surface(key: String, mi: MeshInstance3D, surf: int, inv: Transform3D) -> bool:
	if not _has_any(key, _BRAKE_LENS_INCLUDES):
		return false
	if _has_any(key, _BRAKE_LENS_EXCLUDES) or _has_any(key, _CABIN_MESH_HINTS):
		return false
	return _surface_center(mi, surf, inv).z < -0.35

## Front zone, centred on the car: door-skin mirror indicators (|x| > 0.8) stay dark.
func _is_headlamp_surface(key: String, mi: MeshInstance3D, surf: int, inv: Transform3D) -> bool:
	if not _has_any(key, _HEADLAMP_INCLUDES):
		return false
	if _has_any(key, _HEADLAMP_EXCLUDES) or _has_any(key, _CABIN_MESH_HINTS):
		return false
	var c := _surface_center(mi, surf, inv)
	return c.z > 0.35 and absf(c.x) < 0.80

func _cache_wheels() -> void:
	_wheel_pivots.clear()
	for slot in ["FL", "FR", "RL", "RR"]:
		var pivot := find_child("Wheel_" + slot + "_Pivot", true, false) as Node3D
		if pivot == null:
			return
		_wheel_pivots.append(pivot)

func wheel_pivots() -> Array[Node3D]:
	return _wheel_pivots

func has_tunable_paint() -> bool:
	return not _paint_materials.is_empty()

func has_cabin_window_materials() -> bool:
	return not _glass_materials.is_empty()

func is_cabin_window_material(mat: StandardMaterial3D) -> bool:
	return _glass_materials.has(mat)

func apply_customization_appearance(paint_color: Color, roughness: float, metallic: float, glass_opacity: float) -> void:
	body_paint_color = paint_color
	paint_roughness = clampf(roughness, 0.0, 1.0)
	paint_metallic = clampf(metallic, 0.0, 1.0)
	window_glass_opacity = clampf(glass_opacity, 0.15, 0.96)
	_apply_material_tuning()

func _apply_material_tuning() -> void:
	for m in _paint_materials:
		m.albedo_color = body_paint_color
		m.roughness = paint_roughness
		m.metallic = paint_metallic
		m.clearcoat_enabled = paint_roughness < 0.45
		m.clearcoat = 0.55 if m.clearcoat_enabled else 0.0
	for i in range(_glass_materials.size()):
		var m := _glass_materials[i]
		var base := _glass_base_colors[i] if i < _glass_base_colors.size() else Color(0.3, 0.36, 0.4, 0.42)
		var shade := clampf(1.08 - window_glass_opacity, 0.12, 0.92)
		m.albedo_color = Color(base.r * shade, base.g * shade, base.b * shade, base.a)

func _setup_headlight_rig() -> void:
	for side in [-1.0, 1.0]:
		var spot := SpotLight3D.new()
		spot.name = "ReplacementHeadlight_%s" % ("L" if side > 0.0 else "R")
		spot.position = Vector3(0.58 * side, 0.68, 2.0)
		spot.rotation.y = PI
		spot.spot_range = 24.0
		spot.spot_angle = 32.0
		spot.light_energy = 2.4
		spot.shadow_enabled = false
		spot.visible = false
		add_child(spot)
		_headlight_spots.append(spot)

func _update_headlights() -> void:
	for spot in _headlight_spots:
		spot.visible = headlights_enabled
	for m in _headlamp_materials:
		m.emission_energy_multiplier = _HEADLAMP_ON if headlights_enabled else 0.0
	for m in _tail_materials:
		# Brake lens only: braking -> full red, headlights on -> running tail,
		# otherwise the same dim standby the carpack rigs keep.
		m.emission_energy_multiplier = _TAIL_BRAKE if _braking else (_TAIL_RUNNING if headlights_enabled else _TAIL_OFF)

func tail_lamp_materials() -> Array[StandardMaterial3D]:
	return _tail_materials

func headlamp_materials() -> Array[StandardMaterial3D]:
	return _headlamp_materials

func update_cockpit_telemetry(_steer_ratio: float, _speed_kmh: float, _rpm_norm: float, braking: bool) -> void:
	if _braking != braking:
		_braking = braking
		_update_headlights()

func handles_body_lift() -> bool:
	return _body_lift != null

func set_body_lift(lift_m: float) -> void:
	# Body-only stance: the wheels (outside BodyLift) stay on the ground while the
	# body lowers or rises over them, exactly like the separate-wheel carpack rigs.
	if _body_lift != null:
		_body_lift.position.y = clampf(lift_m, -0.09, 0.07)

## LOD exemption: wheel meshes (inside the pivots) and any large-volume mesh
## (shell, glasshouse, interior tub) must never distance-cull — at tier 0 they
## would vanish at 45 m while the car is still mid-room. Mirrors the carpack
## rigs' policy (only small detail meshes cull). See qa/vehicle_rig_audit.gd.
func _lod_exempt(mi: MeshInstance3D) -> bool:
	var p: Node = mi
	while p != null:
		for wp in _wheel_pivots:
			if wp == p:
				return true
		p = p.get_parent()
	var scaled: Vector3 = mi.global_transform.basis * mi.get_aabb().size
	return scaled.length() > 1.5


func set_vehicle_lod_tier(tier: int) -> void:
	var end_dist: float = [45.0, 90.0, 160.0][clampi(tier, 0, 2)]
	for n in find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		mi.visibility_range_end = 0.0 if _lod_exempt(mi) else end_dist
