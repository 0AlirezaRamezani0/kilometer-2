class_name SaipaVisualModel
extends VehicleVisualModel

## Manages the visual 3D body hierarchy of the Sport Pride (Kilometer 2),
## including shadow-caster pruning on enclosed interior/engine meshes, distance HLOD culling,
## tunable PBR paint/trim colors, toggleable twin SpotLight3D headlights, and live cockpit needles.

const EXTERIOR_SHADOW_MESHES: Array[String] = [
	"chassis",
	"body",
	"bodyshell",
	"badane",
	"bonnet",
	"bonnet_ok",
	"boot",
	"boot_ok",
	"bump_front_ok",
	"bump_font_ok",
	"bump_rear_ok",
	"bump_rear",
	"bumper_f_ok",
	"bumper_r_ok",
	"front_bump_ok",
	"rear_bump_ok",
	"e",
	"door_lf_ok",
	"door_rf_ok",
	"door_lr_ok",
	"door_rr_ok",
	"door_lf",
	"door_rf",
	"door_lr",
	"door_rr",
]

const TINY_DETAIL_MESHES: Array[String] = [
	"speedook",
	"tahook",
	"temperature",
	"radio",
	"jp",
	"f_gas_ax=-7",
	"f_brake_ax=-15",
	"dvorleft",
	"dvorright",
	"engine1",
	"motor",
	"rngom",
	"f_fan",
	"f_fan_001",
	"f_shake",
	"jjjek",
	"jjkekeeekk",
	"zir",
	"kaf",
	"extra",
]

@export var headlight_pos_fl: Vector3 = Vector3(0.56, 0.62, 2.24)

## Appearance state (paint / finish / tint / headlights) is inherited from
## `VehicleVisualModel`; this class owns the per-mesh material classification.

var _steering_wheel_node: Node3D = null
var _steering_base_basis: Basis = Basis.IDENTITY
var _speedo_needle_node: Node3D = null
var _speedo_base_basis: Basis = Basis.IDENTITY
var _tacho_needle_node: Node3D = null
var _tacho_base_basis: Basis = Basis.IDENTITY

var _paint_primary_materials: Array[StandardMaterial3D] = []
var _paint_bumper_materials: Array[StandardMaterial3D] = []
var _trim_materials: Array[StandardMaterial3D] = []
var _window_glass_materials: Array[StandardMaterial3D] = []
var _taillight_materials: Array[StandardMaterial3D] = []
var _headlamp_materials: Array[StandardMaterial3D] = []

var _headlight_spot_l: SpotLight3D = null
var _headlight_spot_r: SpotLight3D = null
var _detail_meshes: Array[MeshInstance3D] = []
var _exterior_shadow_meshes: Array[MeshInstance3D] = []
var _batched_exterior_mi: MeshInstance3D = null
var _batched_interior_mi: MeshInstance3D = null
var _batched_tiny_mi: MeshInstance3D = null
var _is_batched: bool = false


func _ready() -> void:
	_cache_articulated_nodes()
	_prepare_unique_materials_and_lod()
	_setup_headlight_rig()
	_apply_material_tuning()
	_update_headlights()


func _cache_articulated_nodes() -> void:
	_steering_wheel_node = _find_node_contains("f_steer")
	if _steering_wheel_node == null:
		_steering_wheel_node = _find_node_contains("movsteer")
	if _steering_wheel_node != null:
		_steering_base_basis = _steering_wheel_node.transform.basis

	_speedo_needle_node = _find_node_exact("speedook")
	if _speedo_needle_node != null:
		_speedo_base_basis = _speedo_needle_node.transform.basis

	_tacho_needle_node = _find_node_exact("tahook")
	if _tacho_needle_node != null:
		_tacho_base_basis = _tacho_needle_node.transform.basis


func _find_node_exact(target_name: String) -> Node3D:
	var found := find_child(target_name, true, false)
	return found as Node3D


func _find_node_contains(substr: String) -> Node3D:
	var stack: Array[Node] = [self]
	while not stack.is_empty():
		var current: Node = stack.pop_back()
		if current is Node3D and current.name.to_lower().contains(substr.to_lower()):
			return current as Node3D
		for child in current.get_children():
			stack.append(child)
	return null


const LAMP_MESH_NAMES: Array[String] = [
	"lightlod",
	"lenz",
	"3d_l",
	"3d_r",
	"3d-lights",
	"bump_front_ok",
	"bump_rear_ok",
	"bumper_f_ok",
	"bumper_r_ok",
]

const CABIN_WINDOW_SPLIT_Y: float = 0.96


func _prepare_unique_materials_and_lod() -> void:
	_paint_primary_materials.clear()
	_paint_bumper_materials.clear()
	_trim_materials.clear()
	_window_glass_materials.clear()
	_taillight_materials.clear()
	_headlamp_materials.clear()
	_detail_meshes.clear()
	_exterior_shadow_meshes.clear()

	var meshes := _collect_meshes(self)
	var seen_map: Dictionary = {}

	for mi: MeshInstance3D in meshes:
		var lower_name := mi.name.to_lower()
		# 1. Shadow Caster Pruning: only outer opaque body panels cast directional shadows!
		if EXTERIOR_SHADOW_MESHES.has(lower_name):
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			_exterior_shadow_meshes.append(mi)
		else:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

		# 2. Distance HLOD Culling for tiny enclosed cockpit/engine sub-meshes
		if TINY_DETAIL_MESHES.has(lower_name):
			mi.visibility_range_end = 22.0
			mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
			_detail_meshes.append(mi)

		if mi.mesh == null:
			continue

		var rel_tf := _get_transform_relative_to_self(mi)
		# Split mixed cabin-window + headlight-lens surfaces (Tara & Quick Body mesh)
		# so window tinting ONLY tints cabin windows and NEVER darkens headlight covers.
		_split_mixed_glass_surfaces(mi, rel_tf)

		var surf_count := mi.mesh.get_surface_count()
		for s_idx in range(surf_count):
			var mat: Material = mi.get_active_material(s_idx)
			if not (mat is BaseMaterial3D):
				continue
			var orig_name := mat.resource_name
			var stats := _measure_surface_bounds(mi.mesh, s_idx, rel_tf)
			var is_cabin_glass := _is_cabin_window_surface(orig_name, lower_name, mat as BaseMaterial3D, stats)
			var is_rear_zone: bool = float(stats["avg_z"]) < -1.0
			var cache_key := "%d|%d|%d" % [mat.get_instance_id(), 1 if is_cabin_glass else 0, 1 if is_rear_zone else 0]
			var dup_mat: StandardMaterial3D
			if seen_map.has(cache_key):
				dup_mat = seen_map[cache_key]
			else:
				dup_mat = (mat.duplicate() as StandardMaterial3D)
				if dup_mat == null:
					continue
				dup_mat.resource_name = orig_name
				seen_map[cache_key] = dup_mat
				_classify_and_polish_material(dup_mat, is_cabin_glass, is_rear_zone)
			mi.set_surface_override_material(s_idx, dup_mat)


func _measure_surface_bounds(mesh: Mesh, surf_idx: int, rel_tf: Transform3D) -> Dictionary:
	var arr := mesh.surface_get_arrays(surf_idx)
	var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	if verts.is_empty():
		return {"min_y": 0.0, "max_y": 0.0, "avg_y": 0.0, "avg_z": 0.0}
	var min_y := 1e9
	var max_y := -1e9
	var sum_y := 0.0
	var sum_z := 0.0
	for v in verts:
		var wv := rel_tf * v
		if wv.y < min_y:
			min_y = wv.y
		if wv.y > max_y:
			max_y = wv.y
		sum_y += wv.y
		sum_z += wv.z
	var inv_n := 1.0 / float(verts.size())
	return {"min_y": min_y, "max_y": max_y, "avg_y": sum_y * inv_n, "avg_z": sum_z * inv_n}


func _is_cabin_window_surface(orig_name: String, mesh_lower: String, bm: BaseMaterial3D, stats: Dictionary) -> bool:
	var mname := orig_name.to_lower()
	if mname == "glass_000000_a181":
		return true
	if not (mname == "glass" or mname.begins_with("glass.")):
		return false
	if LAMP_MESH_NAMES.has(mesh_lower):
		return false
	if bm.albedo_texture != null:
		var tex_name := bm.albedo_texture.resource_path.get_file().to_lower()
		if tex_name.contains("rear_light") or tex_name.contains("glassr") or tex_name.contains("glassw"):
			return false
	var is_red_lamp := bm.albedo_texture == null and bm.albedo_color.r > 0.70 and bm.albedo_color.g < 0.25
	if is_red_lamp:
		return false
	return float(stats["avg_y"]) >= CABIN_WINDOW_SPLIT_Y


func _split_mixed_glass_surfaces(mi: MeshInstance3D, rel_tf: Transform3D) -> void:
	if mi.mesh == null:
		return
	var surf_count := mi.mesh.get_surface_count()
	var needs_split: Array[int] = []
	for s_idx in range(surf_count):
		var mat := mi.get_active_material(s_idx)
		if not (mat is BaseMaterial3D):
			continue
		var mname := mat.resource_name.to_lower()
		if not (mname == "glass" or mname.begins_with("glass.")):
			continue
		var stats := _measure_surface_bounds(mi.mesh, s_idx, rel_tf)
		if float(stats["max_y"]) >= 1.05 and float(stats["min_y"]) <= 0.88:
			needs_split.append(s_idx)
	if needs_split.is_empty():
		return

	var new_mesh := ArrayMesh.new()
	var new_mats: Array[Material] = []
	for s_idx in range(surf_count):
		var orig_mat := mi.get_active_material(s_idx)
		if not needs_split.has(s_idx):
			var st_copy := SurfaceTool.new()
			st_copy.begin(Mesh.PRIMITIVE_TRIANGLES)
			st_copy.append_from(mi.mesh, s_idx, Transform3D.IDENTITY)
			st_copy.commit(new_mesh)
			new_mats.append(orig_mat)
			continue

		var arr := mi.mesh.surface_get_arrays(s_idx)
		var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var norms: PackedVector3Array = arr[Mesh.ARRAY_NORMAL] if arr[Mesh.ARRAY_NORMAL] != null else PackedVector3Array()
		var uvs: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV] if arr[Mesh.ARRAY_TEX_UV] != null else PackedVector2Array()
		var indices: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
		var tri_count := indices.size() / 3 if not indices.is_empty() else verts.size() / 3

		var st_cabin := SurfaceTool.new()
		st_cabin.begin(Mesh.PRIMITIVE_TRIANGLES)
		var st_lamp := SurfaceTool.new()
		st_lamp.begin(Mesh.PRIMITIVE_TRIANGLES)
		var cabin_tris := 0
		var lamp_tris := 0

		for t in range(tri_count):
			var i0 := indices[t * 3] if not indices.is_empty() else t * 3
			var i1 := indices[t * 3 + 1] if not indices.is_empty() else t * 3 + 1
			var i2 := indices[t * 3 + 2] if not indices.is_empty() else t * 3 + 2
			var cy := ((rel_tf * verts[i0]).y + (rel_tf * verts[i1]).y + (rel_tf * verts[i2]).y) / 3.0
			var target_st := st_cabin if cy >= CABIN_WINDOW_SPLIT_Y else st_lamp
			if cy >= CABIN_WINDOW_SPLIT_Y:
				cabin_tris += 1
			else:
				lamp_tris += 1
			for idx in [i0, i1, i2]:
				if idx < norms.size():
					target_st.set_normal(norms[idx])
				if idx < uvs.size():
					target_st.set_uv(uvs[idx])
				target_st.add_vertex(verts[idx])

		if cabin_tris > 0:
			st_cabin.commit(new_mesh)
			new_mats.append(orig_mat)
		if lamp_tris > 0:
			st_lamp.commit(new_mesh)
			var lamp_mat := StandardMaterial3D.new()
			lamp_mat.resource_name = "clear_light_glass"
			lamp_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			lamp_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
			lamp_mat.albedo_color = Color(0.96, 0.98, 1.0, 0.15)
			lamp_mat.roughness = 0.02
			lamp_mat.metallic = 0.06
			lamp_mat.metallic_specular = 0.96
			new_mats.append(lamp_mat)

	mi.mesh = new_mesh
	for i in range(new_mats.size()):
		mi.set_surface_override_material(i, new_mats[i])


## The carpack wheel GLB is authored facing one side; the controller flips the left slots.
func wheel_mirror_left() -> bool:
	return true


func set_vehicle_lod_tier(tier: int) -> void:
	var lod_dist := 12.0 if tier == 0 else (22.0 if tier == 1 else 45.0)
	var cast_mode := GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if tier == 0 else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	if _is_batched:
		if _batched_tiny_mi != null:
			_batched_tiny_mi.visibility_range_end = lod_dist
		if _batched_exterior_mi != null:
			_batched_exterior_mi.cast_shadow = cast_mode
	else:
		for dm in _detail_meshes:
			if dm != null:
				dm.visibility_range_end = lod_dist
		for em in _exterior_shadow_meshes:
			if em != null:
				em.cast_shadow = cast_mode


func _is_articulated_mesh(mi: MeshInstance3D) -> bool:
	var cur: Node = mi
	while cur != null and cur != self:
		if cur == _steering_wheel_node or cur == _speedo_needle_node or cur == _tacho_needle_node:
			return true
		cur = cur.get_parent()
	return false


func _get_transform_relative_to_self(node: Node3D) -> Transform3D:
	var tf := Transform3D.IDENTITY
	var cur: Node = node
	while cur != null and cur != self:
		if cur is Node3D:
			tf = (cur as Node3D).transform * tf
		cur = cur.get_parent()
	return tf


## Merges non-articulated static sub-meshes by shared StandardMaterial3D into 3 batched ArrayMeshes
## (Exterior Shadow Shell, Main Interior/Glass, Tiny HLOD Details), slashing per-frame draw calls
## while preserving articulated cockpit needles/steering wheel and all live material overrides.
func enable_runtime_static_batching() -> void:
	if _is_batched:
		return
	var ext_buckets: Dictionary = {}
	var int_buckets: Dictionary = {}
	var tiny_buckets: Dictionary = {}

	var meshes := _collect_meshes(self)
	for mi: MeshInstance3D in meshes:
		if mi.mesh == null or _is_articulated_mesh(mi):
			continue
		var lower_name := mi.name.to_lower()
		var rel_tf := _get_transform_relative_to_self(mi)
		var is_tiny := TINY_DETAIL_MESHES.has(lower_name)
		var is_ext := EXTERIOR_SHADOW_MESHES.has(lower_name)

		for s_idx in range(mi.mesh.get_surface_count()):
			var mat := mi.get_active_material(s_idx)
			var is_transparent := (mat is BaseMaterial3D) and ((mat as BaseMaterial3D).transparency == BaseMaterial3D.TRANSPARENCY_ALPHA)
			var target_dict: Dictionary = tiny_buckets if is_tiny else (ext_buckets if (is_ext and not is_transparent) else int_buckets)
			if not target_dict.has(mat):
				var st := SurfaceTool.new()
				st.begin(Mesh.PRIMITIVE_TRIANGLES)
				target_dict[mat] = st
			var st_ref: SurfaceTool = target_dict[mat]
			st_ref.append_from(mi.mesh, s_idx, rel_tf)

		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visible = false

	_batched_exterior_mi = _commit_bucket_mesh("BatchedExteriorShell", ext_buckets, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, 0.0)
	_batched_interior_mi = _commit_bucket_mesh("BatchedInteriorAndGlass", int_buckets, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, 0.0)
	_batched_tiny_mi = _commit_bucket_mesh("BatchedTinyDetails", tiny_buckets, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, 22.0)
	_is_batched = true


func _commit_bucket_mesh(node_name: String, buckets: Dictionary, shadow_mode: GeometryInstance3D.ShadowCastingSetting, vis_end: float) -> MeshInstance3D:
	if buckets.is_empty():
		return null
	var arr_mesh := ArrayMesh.new()
	var mats_ordered: Array[Material] = []
	# Append opaque surfaces first, alpha-blended glass surfaces last for clean sorting
	for pass_alpha in [false, true]:
		for mat_key in buckets.keys():
			var is_alpha := (mat_key is BaseMaterial3D) and ((mat_key as BaseMaterial3D).transparency == BaseMaterial3D.TRANSPARENCY_ALPHA)
			if is_alpha != pass_alpha:
				continue
			var st: SurfaceTool = buckets[mat_key]
			st.commit(arr_mesh)
			mats_ordered.append(mat_key as Material)

	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = arr_mesh
	mi.cast_shadow = shadow_mode
	if vis_end > 0.0:
		mi.visibility_range_end = vis_end
	for i in range(mats_ordered.size()):
		mi.set_surface_override_material(i, mats_ordered[i])
	add_child(mi)
	return mi


func _setup_headlight_rig() -> void:
	# Lightweight mobile SpotLight3D beams (shadow_enabled = false -> zero shadow-map cost)
	# SpotLight3D shines along local -Z, so Y=180 deg points forward along +Z (MODEL_FRONT) with 7 deg downward dip.
	_headlight_spot_l = SpotLight3D.new()
	_headlight_spot_l.name = "HeadlightSpotFL"
	_headlight_spot_l.position = Vector3(absf(headlight_pos_fl.x), headlight_pos_fl.y, headlight_pos_fl.z)
	_headlight_spot_l.rotation_degrees = Vector3(-7.0, 180.0, 0.0)
	_headlight_spot_l.light_color = Color(0.94, 0.97, 1.0)
	_headlight_spot_l.light_energy = 3.4
	_headlight_spot_l.spot_range = 44.0
	_headlight_spot_l.spot_angle = 30.0
	_headlight_spot_l.shadow_enabled = false
	add_child(_headlight_spot_l)

	_headlight_spot_r = SpotLight3D.new()
	_headlight_spot_r.name = "HeadlightSpotFR"
	_headlight_spot_r.position = Vector3(-absf(headlight_pos_fl.x), headlight_pos_fl.y, headlight_pos_fl.z)
	_headlight_spot_r.rotation_degrees = Vector3(-7.0, 180.0, 0.0)
	_headlight_spot_r.light_color = Color(0.94, 0.97, 1.0)
	_headlight_spot_r.light_energy = 3.4
	_headlight_spot_r.spot_range = 44.0
	_headlight_spot_r.spot_angle = 30.0
	_headlight_spot_r.shadow_enabled = false
	add_child(_headlight_spot_r)


func _update_headlights() -> void:
	if _headlight_spot_l != null:
		_headlight_spot_l.visible = headlights_enabled
	if _headlight_spot_r != null:
		_headlight_spot_r.visible = headlights_enabled
	for hm in _headlamp_materials:
		hm.emission_enabled = headlights_enabled
		hm.emission = Color(0.92, 0.96, 1.0)
		hm.emission_energy_multiplier = 1.15 if headlights_enabled else 0.0


func _classify_and_polish_material(mat: StandardMaterial3D, is_cabin_glass: bool = false, is_rear_zone: bool = false) -> void:
	var mname := mat.resource_name.to_lower()

	if mname == "paint_primary" or mname == "primary" or mname.begins_with("primary."):
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		_paint_primary_materials.append(mat)
	elif mname == "paint_primary_bumper":
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		_paint_bumper_materials.append(mat)
	elif mname == "paint_secondary":
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		_trim_materials.append(mat)
	elif is_cabin_glass:
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		mat.roughness = 0.03
		mat.metallic = 0.08
		mat.metallic_specular = 0.90
		_window_glass_materials.append(mat)
	elif mname == "glass" or mname.begins_with("glass.") or mname == "clear_light_glass":
		# Automotive headlight / foglight / taillight polycarbonate lens — NEVER tinted by cabin window tint!
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		mat.roughness = 0.04
		mat.metallic = 0.06
		mat.metallic_specular = 0.94
		var tex_name := mat.albedo_texture.resource_path.get_file().to_lower() if mat.albedo_texture != null else ""
		var is_red_lens := (mat.albedo_texture == null and mat.albedo_color.r > 0.70 and mat.albedo_color.g < 0.25) \
			or tex_name.contains("rear_light") or tex_name.contains("glassr")
		if is_red_lens:
			if mat.albedo_texture != null:
				mat.albedo_color = Color(1.0, 0.95, 0.95, 0.78)
		elif tex_name.contains("glassw"):
			mat.albedo_color = Color(0.96, 0.98, 1.0, 0.28)
		else:
			# Clear polycarbonate cover (fixes dark/smoked untextured lamp covers on Pride 132, Megan, Quick, Tara)
			mat.albedo_texture = null
			mat.albedo_color = Color(0.96, 0.98, 1.0, 0.15)
			mat.roughness = 0.02
	elif mname.begins_with("glass_") or mname.begins_with("lamp_"):
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		mat.metallic_specular = 0.88
		if mname.contains("taillamp"):
			mat.emission_enabled = true
			mat.emission = Color(0.85, 0.05, 0.04)
			mat.emission_energy_multiplier = 0.18
			_taillight_materials.append(mat)
		elif mname.contains("headlamp"):
			_headlamp_materials.append(mat)
	elif mname == "tex_vehiclelights" or mname.contains("rear light") or mname.contains("breaklight") or mname == "3d-lights.5" or mname == "boot.2" or (mname.contains("front light") and is_rear_zone):
		mat.emission_enabled = true
		mat.emission = Color(0.90, 0.08, 0.05)
		mat.emission_energy_multiplier = 0.20
		_taillight_materials.append(mat)
	elif mname == "tex_lights" or mname.contains("front light") or mname.contains("foglight"):
		_headlamp_materials.append(mat)
	elif mname == "tex_imperza_sticker":
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		mat.alpha_scissor_threshold = 0.20
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED


func apply_customization_appearance(paint_color: Color, roughness: float, metallic: float, glass_opacity: float) -> void:
	body_paint_color = paint_color
	secondary_trim_color = paint_color
	paint_roughness = clampf(roughness, 0.0, 1.0)
	paint_metallic = clampf(metallic, 0.0, 1.0)
	window_glass_opacity = clampf(glass_opacity, 0.15, 0.96)
	if is_inside_tree():
		_apply_material_tuning()


## The Saipa rig keeps its paintable body materials in `_paint_primary_materials`.
func has_tunable_paint() -> bool:
	return not _paint_primary_materials.is_empty()


func has_cabin_window_materials() -> bool:
	return not _window_glass_materials.is_empty()


func is_cabin_window_material(mat: StandardMaterial3D) -> bool:
	return _window_glass_materials.has(mat)


func measure_surface_bounds(mesh: Mesh, surf_idx: int, rel_tf: Transform3D) -> Dictionary:
	return _measure_surface_bounds(mesh, surf_idx, rel_tf)


func _apply_material_tuning() -> void:
	var use_clearcoat := paint_roughness < 0.45
	var cc_strength := 0.38 if paint_metallic >= 0.85 else 0.72
	for pmat in _paint_primary_materials:
		pmat.albedo_color = body_paint_color
		pmat.metallic = paint_metallic
		pmat.roughness = paint_roughness
		pmat.metallic_specular = 0.88 if use_clearcoat else 0.55
		pmat.clearcoat_enabled = use_clearcoat
		if use_clearcoat:
			pmat.clearcoat = cc_strength
			pmat.clearcoat_roughness = 0.12
	for bmat in _paint_bumper_materials:
		bmat.albedo_color = body_paint_color
		bmat.metallic = maxf(0.10, paint_metallic - 0.10)
		bmat.roughness = minf(1.0, paint_roughness + 0.08)
		bmat.metallic_specular = 0.80 if use_clearcoat else 0.50
		bmat.clearcoat_enabled = use_clearcoat
		if use_clearcoat:
			bmat.clearcoat = cc_strength * 0.85
			bmat.clearcoat_roughness = 0.16
	for tmat in _trim_materials:
		tmat.albedo_color = secondary_trim_color
		tmat.metallic = paint_metallic
		tmat.roughness = paint_roughness
		tmat.metallic_specular = 0.82 if use_clearcoat else 0.52
		tmat.clearcoat_enabled = use_clearcoat
		if use_clearcoat:
			tmat.clearcoat = cc_strength * 0.90
			tmat.clearcoat_roughness = 0.14
	for gmat in _window_glass_materials:
		# For textured window materials (Tara/Megan), darken RGB as tint increases
		# so the glass visibly tints without erasing its baked border texture.
		if gmat.albedo_texture != null:
			var shade := clampf(1.18 - window_glass_opacity * 1.10, 0.06, 0.92)
			gmat.albedo_color = Color(shade, shade * 1.02, shade * 1.06, window_glass_opacity)
		else:
			gmat.albedo_color = Color(0.04, 0.045, 0.055, window_glass_opacity)


var _last_brake_energy: float = -1.0


func update_cockpit_telemetry(steer_ratio: float, speed_kmh: float, rpm_norm: float, braking: bool) -> void:
	if _steering_wheel_node != null:
		var steer_visual_rad := clampf(steer_ratio, -1.0, 1.0) * deg_to_rad(320.0)
		_steering_wheel_node.transform.basis = _steering_base_basis * Basis(Vector3(0, 0, 1), -steer_visual_rad)

	if _speedo_needle_node != null:
		var spd_ratio := clampf(absf(speed_kmh) / 180.0, 0.0, 1.0)
		var spd_angle := deg_to_rad(spd_ratio * 220.0)
		_speedo_needle_node.transform.basis = _speedo_base_basis * Basis(Vector3(0, 0, 1), -spd_angle)

	if _tacho_needle_node != null:
		var rpm_clamped := clampf(rpm_norm, 0.0, 1.0)
		var rpm_angle := deg_to_rad(rpm_clamped * 210.0)
		_tacho_needle_node.transform.basis = _tacho_base_basis * Basis(Vector3(0, 0, 1), -rpm_angle)

	var rest_glow := 0.42 if headlights_enabled else 0.18
	var brake_energy := 1.55 if braking else rest_glow
	if not is_equal_approx(brake_energy, _last_brake_energy):
		_last_brake_energy = brake_energy
		for tl in _taillight_materials:
			tl.emission_energy_multiplier = brake_energy


func _collect_meshes(root: Node) -> Array[MeshInstance3D]:
	var result: Array[MeshInstance3D] = []
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is MeshInstance3D:
			result.append(n as MeshInstance3D)
		for ch in n.get_children():
			stack.append(ch)
	return result
