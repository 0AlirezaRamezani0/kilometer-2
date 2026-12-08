class_name VehicleCustomization
extends RefCounted

## Single source of truth for per-vehicle appearance & performance customization
## in Kilometer 2. Applied identically across the 3D showroom/garage, solo
## driving, and LAN multiplayer replicas (visuals only for remote peers).

## Curated body paint palette (index 0 = factory default from VehicleCatalog).
const PAINT_PRESETS: Array[Dictionary] = [
	{"id": "factory", "name_fa": "رنگ کارخانه", "color": Color(0.95, 0.95, 0.96, 1.0), "factory": true},
	{"id": "pearl_white", "name_fa": "سفید صدفی", "color": Color(0.96, 0.97, 0.98, 1.0)},
	{"id": "obsidian_black", "name_fa": "مشکی کربنی", "color": Color(0.08, 0.09, 0.11, 1.0)},
	{"id": "silver_metallic", "name_fa": "نقره‌ای تیتانیوم", "color": Color(0.74, 0.78, 0.84, 1.0)},
	{"id": "dolphin_gray", "name_fa": "خاکستری دلفینی", "color": Color(0.32, 0.36, 0.42, 1.0)},
	{"id": "sport_red", "name_fa": "قرمز اسپرت", "color": Color(0.84, 0.12, 0.14, 1.0)},
	{"id": "crimson", "name_fa": "زرشکی متالیک", "color": Color(0.46, 0.07, 0.12, 1.0)},
	{"id": "cobalt_blue", "name_fa": "آبی کاربنی", "color": Color(0.11, 0.34, 0.78, 1.0)},
	{"id": "midnight_navy", "name_fa": "سرمه‌ای شب", "color": Color(0.08, 0.14, 0.30, 1.0)},
	{"id": "emerald_green", "name_fa": "سبز زمردی", "color": Color(0.09, 0.44, 0.28, 1.0)},
	{"id": "racing_yellow", "name_fa": "زرد مسابقه‌ای", "color": Color(0.94, 0.74, 0.10, 1.0)},
	{"id": "desert_orange", "name_fa": "نارنجی پیست", "color": Color(0.92, 0.36, 0.10, 1.0)},
]

## Paint finishes (roughness & metallic). Index 0 matches SaipaVisualModel's
## factory defaults (0.20 / 0.25) so stock vehicles stay untouched.
const FINISH_PRESETS: Array[Dictionary] = [
	{"id": "gloss", "name_fa": "براق", "roughness": 0.20, "metallic": 0.25},
	{"id": "metallic", "name_fa": "متالیک", "roughness": 0.14, "metallic": 0.62},
	{"id": "matte", "name_fa": "مات", "roughness": 0.66, "metallic": 0.06},
	{"id": "chrome", "name_fa": "کروم", "roughness": 0.08, "metallic": 0.90},
]

## Window tint levels (opacity). Index 1 matches SaipaVisualModel's default 0.56.
const TINT_PRESETS: Array[Dictionary] = [
	{"id": "clear", "name_fa": "شفاف", "opacity": 0.24},
	{"id": "stock", "name_fa": "۵۵٪", "opacity": 0.56},
	{"id": "medium", "name_fa": "۷۰٪", "opacity": 0.74},
	{"id": "dark", "name_fa": "۸۵٪", "opacity": 0.87},
	{"id": "limo", "name_fa": "۹۵٪", "opacity": 0.95},
]

## Wheel rim color presets (index 0 = factory wheel materials untouched).
const RIM_PRESETS: Array[Dictionary] = [
	{"id": "factory", "name_fa": "استاندارد", "color": Color(0.86, 0.88, 0.90, 1.0), "factory": true, "metallic": 0.45, "roughness": 0.24},
	{"id": "silver", "name_fa": "نقره‌ای", "color": Color(0.88, 0.90, 0.94, 1.0), "metallic": 0.72, "roughness": 0.20},
	{"id": "gloss_black", "name_fa": "مشکی براق", "color": Color(0.09, 0.10, 0.12, 1.0), "metallic": 0.50, "roughness": 0.18},
	{"id": "gunmetal", "name_fa": "دودی", "color": Color(0.32, 0.35, 0.40, 1.0), "metallic": 0.68, "roughness": 0.24},
	{"id": "gold", "name_fa": "طلایی", "color": Color(0.82, 0.64, 0.22, 1.0), "metallic": 0.78, "roughness": 0.22},
	{"id": "bronze", "name_fa": "برنز", "color": Color(0.54, 0.36, 0.20, 1.0), "metallic": 0.72, "roughness": 0.28},
	{"id": "white", "name_fa": "سفید اسپرت", "color": Color(0.95, 0.95, 0.96, 1.0), "metallic": 0.18, "roughness": 0.22},
	{"id": "red", "name_fa": "قرمز", "color": Color(0.80, 0.14, 0.16, 1.0), "metallic": 0.55, "roughness": 0.22},
]

## Ride height / stance presets. Index 2 = standard (0 m offset).
const RIDE_HEIGHT_PRESETS: Array[Dictionary] = [
	{"id": "slammed", "name_fa": "کف‌خواب", "body_y_m": -0.045, "rest_delta_m": -0.025},
	{"id": "sport", "name_fa": "اسپرت", "body_y_m": -0.022, "rest_delta_m": -0.012},
	{"id": "stock", "name_fa": "استاندارد", "body_y_m": 0.0, "rest_delta_m": 0.0},
	{"id": "lifted", "name_fa": "آفرود", "body_y_m": 0.032, "rest_delta_m": 0.022},
]

## Performance tuning tiers (all multipliers stay within safe Jolt physics bounds).
const ENGINE_PRESETS: Array[Dictionary] = [
	{"id": "stock", "name_fa": "استاندارد", "force_mult": 1.00, "speed_mult": 1.00},
	{"id": "stage1", "name_fa": "استیج ۱", "force_mult": 1.10, "speed_mult": 1.06},
	{"id": "stage2", "name_fa": "استیج ۲", "force_mult": 1.20, "speed_mult": 1.12},
	{"id": "race", "name_fa": "مسابقه‌ای", "force_mult": 1.30, "speed_mult": 1.18},
]

const BRAKE_PRESETS: Array[Dictionary] = [
	{"id": "stock", "name_fa": "استاندارد", "brake_mult": 1.00},
	{"id": "sport", "name_fa": "اسپرت", "brake_mult": 1.18},
	{"id": "race", "name_fa": "مسابقه‌ای", "brake_mult": 1.35},
]

const SUSPENSION_PRESETS: Array[Dictionary] = [
	{"id": "comfort", "name_fa": "نرم", "stiff_mult": 0.85, "damp_mult": 0.90, "roll_mult": 0.85},
	{"id": "stock", "name_fa": "استاندارد", "stiff_mult": 1.00, "damp_mult": 1.00, "roll_mult": 1.00},
	{"id": "sport", "name_fa": "اسپرت", "stiff_mult": 1.20, "damp_mult": 1.15, "roll_mult": 1.25},
	{"id": "track", "name_fa": "پیست", "stiff_mult": 1.40, "damp_mult": 1.28, "roll_mult": 1.45},
]

const GRIP_PRESETS: Array[Dictionary] = [
	{"id": "stock", "name_fa": "استاندارد", "grip_mult": 1.00},
	{"id": "sport", "name_fa": "اسپرت", "grip_mult": 1.10},
	{"id": "slick", "name_fa": "اسلیک", "grip_mult": 1.22},
]

## Verified rim material names per vehicle id (keeps black rubber tires intact).
const RIM_MATERIAL_MAP: Dictionary = {
	"sport_pride": ["tex_gra_57o"],
	"veh_01_ikco_tara": ["wheel.0", "wheel.2"],
	"veh_02_megan": ["wheel_rf.2", "wheel_rf.1"],
	"veh_03_ikco_dena_plus": ["m_alloy_rim_silver"],
	"veh_04_ikco_peugeot_pars_tu5": ["mat_rim_metal"],
	"veh_05_peugeot_206_sd": ["mat_rim_metal"],
}

## True when the car has at least one verified rim material, or is a future car
## that falls back to the generic filter.
static func has_tunable_rims(vehicle_id: String) -> bool:
	if not RIM_MATERIAL_MAP.has(vehicle_id):
		return true
	var targets: Array = RIM_MATERIAL_MAP[vehicle_id]
	return not targets.is_empty()


static func default_config() -> Dictionary:
	return {
		"paint_index": 0,
		"finish_index": 0,
		"tint_index": 1,
		"rim_index": 0,
		"ride_height_index": 2,
		"engine_level": 0,
		"brake_level": 0,
		"suspension_level": 1,
		"grip_level": 0,
	}


static func sanitize(raw: Variant) -> Dictionary:
	var out := default_config()
	if not (raw is Dictionary):
		return out
	var d := raw as Dictionary
	var sizes := {
		"paint_index": PAINT_PRESETS.size(),
		"finish_index": FINISH_PRESETS.size(),
		"tint_index": TINT_PRESETS.size(),
		"rim_index": RIM_PRESETS.size(),
		"ride_height_index": RIDE_HEIGHT_PRESETS.size(),
		"engine_level": ENGINE_PRESETS.size(),
		"brake_level": BRAKE_PRESETS.size(),
		"suspension_level": SUSPENSION_PRESETS.size(),
		"grip_level": GRIP_PRESETS.size(),
	}
	for key in sizes:
		out[key] = ValueSanitizer.bounded_integer(d.get(key, out[key]), int(out[key]), 0, int(sizes[key]) - 1)
	return out


static func is_modified(raw: Variant) -> bool:
	var cfg := sanitize(raw)
	var def := default_config()
	for k in def.keys():
		if int(cfg[k]) != int(def[k]):
			return true
	return false


static func pack_for_lan(raw: Variant) -> Dictionary:
	return sanitize(raw)


static func resolve_paint_color(vehicle_index: int, cfg: Dictionary) -> Color:
	var s := sanitize(cfg)
	var p_idx: int = int(s["paint_index"])
	var preset: Dictionary = PAINT_PRESETS[p_idx]
	if bool(preset.get("factory", false)):
		var entry := VehicleCatalog.get_entry(vehicle_index)
		return entry.get("default_paint", Color(0.95, 0.95, 0.96, 1.0)) as Color
	return preset["color"] as Color


static func effective_specs(entry: Dictionary, raw_cfg: Variant) -> Dictionary:
	var cfg := sanitize(raw_cfg)
	var eng: Dictionary = ENGINE_PRESETS[int(cfg["engine_level"])]
	return {
		"top_speed_kmh": float(entry.get("top_speed_kmh", 165.0)) * float(eng["speed_mult"]),
		"engine_force_n": float(entry.get("engine_force_n", 2650.0)) * float(eng["force_mult"]),
		"mass_kg": float(entry.get("mass_kg", 950.0)),
	}


## Returns the car's visual rig through the shared `VehicleVisualModel` interface.
static func _find_visual_model(scope: Node) -> VehicleVisualModel:
	if scope == null:
		return null
	if scope is VehicleVisualModel:
		return scope as VehicleVisualModel
	var stack: Array[Node] = [scope]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is VehicleVisualModel:
			return n as VehicleVisualModel
		for ch in n.get_children():
			stack.append(ch)
	return null


static func _collect_wheel_roots(scope: Node) -> Array[Node3D]:
	var roots: Array[Node3D] = []
	if scope == null:
		return roots
	var stack: Array[Node] = [scope]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is Node3D and (n.name.begins_with("WheelMount") or n.name.begins_with("VisWheel") or (n.name.begins_with("Wheel_") and n.name.ends_with("_Pivot"))):
			roots.append(n as Node3D)
			continue
		for ch in n.get_children():
			stack.append(ch)
	return roots


static func _is_rim_material(vehicle_id: String, mat: BaseMaterial3D) -> bool:
	var mname := mat.resource_name.to_lower()
	if RIM_MATERIAL_MAP.has(vehicle_id):
		var targets: Array = RIM_MATERIAL_MAP[vehicle_id]
		return targets.has(mname)
	# Safe generic fallback for future vehicles: skip rubber tires and brake discs.
	if mname.contains("tread") or mname.contains("sidewall") or mname.contains("tire") or mname.contains("disc") or mname.contains("brake"):
		return false
	if mat.albedo_texture == null and mat.albedo_color.v < 0.18:
		return false
	return true


static func _apply_rim_preset(wheel_roots: Array[Node3D], vehicle_id: String, rim_idx: int) -> void:
	var preset: Dictionary = RIM_PRESETS[clampi(rim_idx, 0, RIM_PRESETS.size() - 1)]
	var is_factory: bool = bool(preset.get("factory", false))
	var rim_color: Color = preset["color"] as Color
	var rim_met: float = float(preset["metallic"])
	var rim_rough: float = float(preset["roughness"])

	var seen: Dictionary = {}
	for wr in wheel_roots:
		var stack: Array[Node] = [wr]
		while not stack.is_empty():
			var n: Node = stack.pop_back()
			if n is MeshInstance3D:
				var mi := n as MeshInstance3D
				if mi.mesh != null:
					for s_idx in range(mi.mesh.get_surface_count()):
						var mat := mi.get_active_material(s_idx)
						if not (mat is BaseMaterial3D):
							continue
						var bm := mat as BaseMaterial3D
						if not _is_rim_material(vehicle_id, bm):
							continue
						var work_mat: StandardMaterial3D
						var orig_key := "k2_rim_dup"
						if bm.has_meta(orig_key) and bm is StandardMaterial3D:
							work_mat = bm as StandardMaterial3D
						elif seen.has(bm):
							work_mat = seen[bm]
						else:
							work_mat = bm.duplicate() as StandardMaterial3D
							if work_mat == null:
								continue
							work_mat.resource_name = bm.resource_name
							work_mat.set_meta(orig_key, true)
							work_mat.set_meta("k2_orig_albedo", bm.albedo_color)
							work_mat.set_meta("k2_orig_metallic", bm.metallic)
							work_mat.set_meta("k2_orig_roughness", bm.roughness)
							seen[bm] = work_mat
						mi.set_surface_override_material(s_idx, work_mat)
						if is_factory:
							work_mat.albedo_color = work_mat.get_meta("k2_orig_albedo", Color.WHITE) as Color
							work_mat.metallic = float(work_mat.get_meta("k2_orig_metallic", 0.0))
							work_mat.roughness = float(work_mat.get_meta("k2_orig_roughness", 0.25))
						else:
							work_mat.albedo_color = rim_color
							work_mat.metallic = rim_met
							work_mat.roughness = rim_rough
			for ch in n.get_children():
				stack.append(ch)


static func _apply_visual_only(scope: Node, vehicle_index: int, raw_cfg: Variant, move_body_height: bool) -> void:
	if scope == null:
		return
	var cfg := sanitize(raw_cfg)
	var entry := VehicleCatalog.get_entry(vehicle_index)
	var vid := str(entry["id"])
	var paint_col := resolve_paint_color(vehicle_index, cfg)
	var fin: Dictionary = FINISH_PRESETS[int(cfg["finish_index"])]
	var tint: Dictionary = TINT_PRESETS[int(cfg["tint_index"])]
	var height: Dictionary = RIDE_HEIGHT_PRESETS[int(cfg["ride_height_index"])]

	var vm := _find_visual_model(scope)
	if vm != null:
		vm.apply_customization_appearance(
			paint_col,
			float(fin["roughness"]),
			float(fin["metallic"]),
			float(tint["opacity"])
		)
		if move_body_height:
			if vm.handles_body_lift():
				# Replacement GLB rigs author body and wheels in one model and own the
				# body-over-wheels split themselves; moving the whole rig node (the
				# legacy fallback) would drag the wheels into the ground with the body.
				vm.set_body_lift(float(height["body_y_m"]))
			else:
				if not vm.has_meta("k2_base_body_y"):
					vm.set_meta("k2_base_body_y", vm.position.y)
				var base_y := float(vm.get_meta("k2_base_body_y", 0.0))
				vm.position.y = base_y + float(height["body_y_m"])

	var wheel_roots := _collect_wheel_roots(scope)
	_apply_rim_preset(wheel_roots, vid, int(cfg["rim_index"]))


## Applies live customization to a showroom showcase instance (keeps wheels on
## the turntable while shifting the body height for stance preview).
static func apply_visual_to_showcase(showcase_root: Node3D, vehicle_index: int, raw_cfg: Variant) -> void:
	_apply_visual_only(showcase_root, vehicle_index, raw_cfg, true)


## Applies visual customization (and optionally Jolt physics tuning) to a live
## SaipaVehicleController in solo driving or LAN multiplayer.
static func apply_to_vehicle_controller(car: SaipaVehicleController, vehicle_index: int, raw_cfg: Variant, apply_physics: bool = true) -> void:
	if car == null:
		return
	var cfg := sanitize(raw_cfg)
	# Visual paint, finish, window tint, rim tint; move body height visually on
	# remote replicas (which have no physics suspension) and on local cars too
	# for an unmistakable stance feel.
	_apply_visual_only(car, vehicle_index, cfg, true)
	if not apply_physics:
		return

	# Snapshot stock physics values once so repeated calls never compound.
	if not car.has_meta("k2_stock_physics"):
		car.set_meta("k2_stock_physics", {
			"max_engine_force_n": car.max_engine_force_n,
			"max_reverse_force_n": car.max_reverse_force_n,
			"max_forward_speed_kmh": car.max_forward_speed_kmh,
			"service_brake_force": car.service_brake_force,
			"handbrake_rear_force": car.handbrake_rear_force,
			"suspension_rest_length_m": car.suspension_rest_length_m,
			"suspension_stiffness": car.suspension_stiffness,
			"damping_compression": car.damping_compression,
			"damping_relaxation": car.damping_relaxation,
			"anti_roll_stiffness_nm": car.anti_roll_stiffness_nm,
			"front_tire_friction_slip": car.front_tire_friction_slip,
			"rear_tire_friction_slip": car.rear_tire_friction_slip,
		})
	var stock: Dictionary = car.get_meta("k2_stock_physics") as Dictionary
	var eng: Dictionary = ENGINE_PRESETS[int(cfg["engine_level"])]
	var brk: Dictionary = BRAKE_PRESETS[int(cfg["brake_level"])]
	var sus: Dictionary = SUSPENSION_PRESETS[int(cfg["suspension_level"])]
	var grp: Dictionary = GRIP_PRESETS[int(cfg["grip_level"])]
	var hgt: Dictionary = RIDE_HEIGHT_PRESETS[int(cfg["ride_height_index"])]

	car.max_engine_force_n = float(stock["max_engine_force_n"]) * float(eng["force_mult"])
	car.max_reverse_force_n = float(stock["max_reverse_force_n"]) * (1.0 + (float(eng["force_mult"]) - 1.0) * 0.5)
	car.max_forward_speed_kmh = float(stock["max_forward_speed_kmh"]) * float(eng["speed_mult"])
	car.service_brake_force = float(stock["service_brake_force"]) * float(brk["brake_mult"])
	car.handbrake_rear_force = float(stock["handbrake_rear_force"]) * float(brk["brake_mult"])
	car.suspension_rest_length_m = clampf(float(stock["suspension_rest_length_m"]) + float(hgt["rest_delta_m"]), 0.06, 0.24)
	car.suspension_stiffness = float(stock["suspension_stiffness"]) * float(sus["stiff_mult"])
	car.damping_compression = float(stock["damping_compression"]) * float(sus["damp_mult"])
	car.damping_relaxation = float(stock["damping_relaxation"]) * float(sus["damp_mult"])
	car.anti_roll_stiffness_nm = float(stock["anti_roll_stiffness_nm"]) * float(sus["roll_mult"])
	car.front_tire_friction_slip = float(stock["front_tire_friction_slip"]) * float(grp["grip_mult"])
	car.rear_tire_friction_slip = float(stock["rear_tire_friction_slip"]) * float(grp["grip_mult"])
	car.apply_tuning_parameters()
