class_name MainMenu
extends Node3D

## Kilometer 2 — main menu / 3D showroom & Garage submenu ("Proving Ground" UI).
## The main menu stays clean (CTA, two separate entries, active car card):
## «انتخاب خودرو» opens vehicle selection only, and «شخصی‌سازی» opens the
## customization studio for the currently selected car. There is no coupled
## tab strip and no customization shortcut inside vehicle selection.
## RTL layout (reading starts at the right):
##   - app bar: brand (start) · version · settings · help · quit (end)
##   - hero card (start side): counter, name, model, honest spec bars
##   - bottom dock: «شروع رانندگی» CTA, vehicle-selection and customization entries, device hints
## Settings, help and the quit confirmation run on a UiModalStack: focus is
## trapped in the top overlay and returns to where it was when it closes
## (audit A-01). Anchored containers stay LTR so their anchors are literal;
## only text containers are RTL (audit A-10).
## The 3D stage builder (_build_showroom_stage) is unchanged from v0.1-b1.

const DRIVING_SCENE_PATH := "res://scenes/main/main_driving_template.tscn"
const LAN_LOBBY_SCENE_PATH := "res://scenes/multiplayer/lan_lobby.tscn"
const RACE_SCENE_PATH := "res://scenes/race/rio_race.tscn"
## v0.1-b4: desert garage diorama used as the showroom stage. The glTF is
## authored 16 x 16 m (interior) with the turntable circle centred at the
## origin and the entrance canopy toward +Z, so it needs no rescaling.
## v0.1-b5: the diorama ships optimised (one merged mesh, 4 892 tris, textures
## capped at 384 px, roof/canopy culled offline): 744 KB instead of 6.0 MB.
## The full-resolution conversion stays next to it as a fallback for captures.
const GARAGE_SCENE_PATH := "res://assets/environment/garage/garage_desert_lite.glb"
const GARAGE_SCENE_FALLBACK := "res://assets/environment/garage/garage_desert.glb"
const GARAGE_ROOT_NAME := "ShowroomGarage"
## Vertical offset of the car above the diorama floor: the model's turntable
## is a raised wooden platform whose top face sits at ~0.16 m.
## Wheels rest on the turntable disc surface; this is only the anti-z-fighting
## epsilon (a few millimetres), never a "hover" gap.
const GARAGE_COMFORT_M := 0.004
## Tuning for the diorama stage. The camera stays exactly like v0.1-b3
## (orbit around the origin at car height) so the layout/framing math and
## every existing UI check keep their meaning.
const GARAGE_CAM_INTERIOR_HALF_EXTENT_M := 8.0
const GARAGE_CAM_MARGIN_M := 1.55
const GARAGE_CAM_MAX_ORBIT_M := GARAGE_CAM_INTERIOR_HALF_EXTENT_M - GARAGE_CAM_MARGIN_M
const GARAGE_LOOK_Y := 0.95
## A circumscribed regular polygon contains the complete 360-degree sweep of
## the car. Fit once to that envelope instead of chasing the rotating meshes.
const STUDIO_ENVELOPE_SIDES := 32
## Largest difference between any two ride-height presets is 0.077 m. Pad both
## ends so changing stance cannot make the stable framing clip the body.
const STUDIO_STANCE_MARGIN_M := 0.08

## Showroom specs: honest fractions of the fleet maximum (B8 rule), using the
## physics values the cars actually drive with.
const SPEC_DEFS := [
	["top_speed_kmh", "حداکثر سرعت", "speed"],
	["engine_force_n", "نیروی موتور", "engine"],
	["mass_kg", "وزن", "weight"],
]

var _car_holder: Node3D = null
var _car_instance: Node3D = null
var _camera: Camera3D = null
var _sweep_light: SpotLight3D = null
## v0.1-b4 garage stage
var _garage_root: Node3D = null
var _garage_loaded: bool = false
## Height of the diorama's turntable top face (measured at stage build).
var _turntable_offset: float = 0.035
var _hangar_nodes: Array[Node] = []
var _selected_index: int = 0
var _idle_time: float = 0.0
var _orbit_phase: float = 0.0
var _dragging_car: bool = false
var _leaving: bool = false
var _garage_open: bool = false
var _garage_tab: int = 0
## Origin of the customization studio ("menu" or "select"); studio back
## returns there instead of always going to vehicle selection.
var _customization_origin: String = "menu"

# UI nodes
var _ui_root: Control = null
var _chrome: Control = null
var _vignette: Control = null
var _top_bar: MarginContainer = null
var _garage_top_bar: MarginContainer = null
var _garage_back_btn: Button = null
var _garage_title_lbl: Label = null
var _brand_sub: Label = null
var _ver_pill: PanelContainer = null
var _nav_buttons: Array[Button] = []
var _panel: Control = null            # hero block (name kept for layout tests)
var _spec_card: PanelContainer = null
var _custom_badge: PanelContainer = null
var _custom_panel: VehicleCustomizationPanel = null
var _studio_header: MarginContainer = null
var _studio_back_btn: Button = null
var _studio_index: Control = null
var _studio_index_value: Label = null
var _studio_brand: Label = null
var _studio_title: Label = null
var _studio_subtitle: Label = null
var _studio_preview_overline: Label = null
var _studio_preview_detail: Label = null
var _custom_preview_badge: PanelContainer = null
var _custom_preview_vehicle: Label = null
var _vehicle_counter_label: Label = null
var _vehicle_name_label: Label = null
var _vehicle_model_label: Label = null
var _spec_bars: Dictionary = {}
var _spec_values: Dictionary = {}
var _spec_tweens: Dictionary = {}
var _dock: MarginContainer = null
var _dock_row: BoxContainer = null
var _cta_box: BoxContainer = null
var _start_btn: Button = null
var _garage_btn: Button = null
var _garage_actions_box: HBoxContainer = null
var _main_custom_btn: Button = null
var _garage_confirm_btn: Button = null
var _pager: Control = null
## The car selector is a `VehicleCarousel`: it owns the pointer itself, so a finger drag scrolls
## the strip instead of clicking the card under the finger, and it needs no corner arrows.
## `_rail_panel` is the opaque slab the strip is drawn on — its colour is also what the strip
## dissolves into at the two ends, which is why cards can no longer pop out at the edges.
var _carousel: VehicleCarousel = null
var _rail_panel: Panel = null
var _rail_progress: VehicleRailProgress = null
## Width the dock hands the slab; card geometry is derived from it in `_resize_rail_cards`.
var _rail_avail_w: float = 900.0
var _rail_card_w: float = 240.0
var _thumb_buttons: Array[Button] = []
var _thumb_labels: Array[Label] = []
## Card type sizes, scaled with the card height so a short landscape phone gets a smaller
## caption instead of text spilling out of the card.
var _rail_cap_font_on: int = 19
var _rail_cap_font_off: int = 17
var _rail_spec_font: int = 12
var _thumb_group := ButtonGroup.new()

## Car-selector rail cards: catalog id → card slug. The card background is a render of that
## car inside this very showroom, at assets/ui/vehicle_cards/card_<slug>.webp (800x500), baked
## by tools/capture_vehicle_cards.gd — no sourced imagery, so the card always matches the car
## the player is about to drive. The baked loading-plate crops stay as a fallback for ids
## added without a card render.
const VEHICLE_CARD_SLUG: Dictionary = {
	"sport_pride": "pride",
	"veh_01_ikco_tara": "tara",
	"veh_02_megan": "megan",
	"veh_04_ikco_peugeot_pars_tu5": "pars_tu5",
	"veh_05_peugeot_206_sd": "206_sd",
	"veh_03_ikco_dena_plus": "dena_plus",
}

## Fallback plate crops, used only when a photo is missing.
const THUMB_PLATE_SLUG: Dictionary = {
	"sport_pride": "pride",
	"veh_01_ikco_tara": "tara",
	"veh_02_megan": "megan",
	"veh_04_ikco_peugeot_pars_tu5": "pars_tu5",
	"veh_05_peugeot_206_sd": "206_sd",
	"veh_03_ikco_dena_plus": "dena_plus",
}
var _hint_row: HBoxContainer = null
var _mode_dialog_style: StyleBoxFlat = null
var _hint_start_chip: Control = null
var _hint_back_chip: Control = null
var _settings_box: Control = null
var _settings_margin: MarginContainer = null
var _settings_panel: SettingsPanel = null
var _settings_back_btn: Button = null
var _info_panel: Control = null
var _info_card: PanelContainer = null
var _help_device: SettingsPanel.Segmented = null
var _help_list: GridContainer = null
var _quit_box: Control = null
var _quit_card: PanelContainer = null
var _mode_box: Control = null
var _mode_card: PanelContainer = null
var _mode_cards_row: BoxContainer = null
var _mode_car_label: Label = null
var _mode_solo_card: PanelContainer = null
var _mode_race_card: PanelContainer = null
var _mode_feature_boxes: Array[Control] = []
var _mode_title_labels: Array[Label] = []
var _mode_description_labels: Array[Label] = []
var _mode_tag_labels: Array[Label] = []
var _mode_columns: Array[BoxContainer] = []
var _mode_top_rows: Array[Control] = []
var _mode_dialog_column: BoxContainer = null
var _mode_heading_label: Label = null
var _mode_header_caption: Label = null
var _mode_hint_label: Label = null
var _mode_cancel_btn: Button = null
var _solo_mode_btn: Button = null
var _race_mode_btn: Button = null
var _modals: UiModalStack = null

# Responsive layout state
var layout_mode: String = "LANDSCAPE"
var _vp_size := Vector2.ZERO
var _last_real_vp_size := Vector2.ZERO
var _last_physical_vp_size := Vector2i.ZERO
var _orbit_radius: float = 7.2
var _current_orbit_radius: float = 7.2
var _look_y: float = 0.72
var _tour_blend: float = 0.0
var _hero_rect := Rect2()


## Atmospheric framing: soft gradients behind the app bar, the dock and the
## hero card so text keeps its contrast over the bright car (XAG 102).
class StudioVignette extends Control:
	var hero_from_x: float = -1.0
	var portrait_band := Vector2(-1.0, -1.0)

	func _draw() -> void:
		var s := size
		var steps := 14
		var ink := Color(0.027, 0.035, 0.050)
		var top_h := minf(150.0, s.y * 0.24)
		for i in range(steps):
			var t0 := float(i) / float(steps)
			var t1 := float(i + 1) / float(steps)
			draw_rect(Rect2(0.0, t0 * top_h, s.x, (t1 - t0) * top_h + 1.0), Color(ink, pow(1.0 - t0, 1.6) * 0.82))
		var bot_h := minf(260.0, s.y * 0.40)
		var bot_y := s.y - bot_h
		for i in range(steps):
			var t0 := float(i) / float(steps)
			var t1 := float(i + 1) / float(steps)
			draw_rect(Rect2(0.0, bot_y + t0 * bot_h, s.x, (t1 - t0) * bot_h + 1.0), Color(ink, pow(t1, 1.5) * 0.9))
		if hero_from_x >= 0.0:
			var w := s.x - hero_from_x
			for i in range(steps):
				var t0 := float(i) / float(steps)
				var t1 := float(i + 1) / float(steps)
				draw_rect(Rect2(hero_from_x + t0 * w, 0.0, (t1 - t0) * w + 1.0, s.y), Color(ink, pow(t1, 1.4) * 0.66))
		if portrait_band.x >= 0.0:
			for i in range(steps):
				var t0 := float(i) / float(steps)
				var t1 := float(i + 1) / float(steps)
				draw_rect(Rect2(0.0, portrait_band.x + t0 * portrait_band.y, s.x, (t1 - t0) * portrait_band.y + 1.0), Color(ink, sin(t0 * PI) * 0.55))


func _ready() -> void:
	SettingsManager.load_settings()
	SettingsManager.apply_display_and_audio()
	SettingsManager.apply_viewport_graphics(get_viewport())
	_selected_index = SettingsManager.selected_vehicle_index
	_build_showroom_stage()
	_build_ui()
	_show_vehicle(_selected_index, false)
	_apply_layout_if_needed(true)
	_play_menu_intro()
	var am := get_node_or_null("/root/AudioManager")
	if am != null:
		if am.has_method("attach_ui_sounds"):
			am.call("attach_ui_sounds", self)
		if am.has_method("play_menu_music"):
			am.call("play_menu_music")
	if _start_btn != null:
		_start_btn.grab_focus()


# =========================================================================
# 3D ARCHITECTURAL HANGAR SHOWROOM (Assetto Corsa Evo × Porsche Studio)
# =========================================================================
func _build_showroom_stage() -> void:
	# v0.1-b4: the procedural graphite hangar of v0.1-b3 is replaced by the
	# "Car Garage | Desert Garage Environment" diorama (see
	# assets/environment/garage/). The previous hangar is kept behind
	# `--hangar-stage` for comparison captures and as a graceful fallback
	# if the model cannot be loaded.
	if _garage_stage_requested() and (ResourceLoader.exists(GARAGE_SCENE_PATH) or ResourceLoader.exists(GARAGE_SCENE_FALLBACK)):
		_build_garage_stage()
	else:
		_build_procedural_hangar()

	_car_holder = Node3D.new()
	_car_holder.name = "ShowroomCar"
	# The diorama's turntable is a raised platform (its top face sits at
	# ~0.16 m); the car is parked on it, not sunk into it.
	_car_holder.position = Vector3(0.0, _turntable_offset if _garage_loaded else 0.03, 0.0)
	add_child(_car_holder)

	_camera = Camera3D.new()
	_camera.name = "ShowroomCamera"
	_camera.fov = 50.0 if _garage_loaded else 34.0
	_camera.near = 0.1
	_camera.far = 160.0
	add_child(_camera)
	_camera.make_current()


## The garage stage is the default; `--hangar-stage` (or a missing model)
## falls back to the v0.1-b3 procedural hangar.
func _garage_stage_requested() -> bool:
	return not _has_cli_flag("--hangar-stage")


## Shared, moody environment for both stages (graphite UI family, filmic).
func _make_stage_environment() -> Environment:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.040, 0.048, 0.066)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.52, 0.60, 0.74)
	env.ambient_light_energy = 0.30
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 0.94
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	env.fog_light_color = Color(0.035, 0.043, 0.060)
	env.fog_density = 0.010
	return env


# =========================================================================
# v0.1-b4 GARAGE STAGE (desert garage diorama replaces the hangar)
# =========================================================================
## Instantiates the garage diorama, drops the model's own ceiling/roof slabs
## so the orbit camera stays inside the workshop, re-seats the whole stage
## on y = 0 and centres the turntable circle on the car.
func _build_garage_stage() -> void:
	var we := WorldEnvironment.new()
	we.name = "ShowroomEnvironment"
	we.environment = _make_stage_environment()
	add_child(we)

	var src := GARAGE_SCENE_PATH if ResourceLoader.exists(GARAGE_SCENE_PATH) else GARAGE_SCENE_FALLBACK
	var packed := load(src) as PackedScene
	_garage_root = Node3D.new() if packed == null else packed.instantiate() as Node3D
	if _garage_root == null:
		_garage_root = Node3D.new()
	_garage_root.name = GARAGE_ROOT_NAME
	add_child(_garage_root)
	_garage_loaded = packed != null

	# The diorama is authored bottom at y ~ 0 and ~12 m tall; the ceiling and
	# roof slabs would sit right on top of the camera (which orbits at
	# 1-3 m), so they are removed. The interior stays: floor, brick walls,
	# pillars, workbench, door, lockers, sign.
	# Only the horizontal slabs that sit above 6 m and span the whole
	# footprint are removed (roof deck, parapet and its wire trim). Every
	# interior element — brick walls, pillars, bench, door, lockers, sign —
	# stays.
	for mi in _garage_meshes(_garage_root):
		var ab: AABB = mi.global_transform * mi.get_aabb()
		var high := ab.position.y > 6.3
		var slab := high and ab.size.y <= 2.2 and ab.size.x > 12.0 and ab.size.z > 12.0
		var deck := high and ab.size.x >= 14.0 and ab.size.z >= 14.0
		if slab or deck:
			mi.get_parent().remove_child(mi)
			mi.queue_free()

	# Collapse the whole diorama into few draw calls: one mesh per material
	# (49 authored meshes / 16 materials). Keeps the menu cheap on Android.
	_garage_merge_by_material(_garage_root)
	# Grade it into the graphite "Proving Ground" family: the source is a
	# bright daylight diorama, the menu wants a dark studio where the car is
	# the only bright object.
	_grade_garage_materials()

	# Re-seat the stage on y = 0 (the model's floor sits at y ~ -0.03).
	var floor_y := _garage_floor_y()
	if absf(floor_y) > 0.001:
		_garage_root.position.y -= floor_y

	# Key/fill/rim lighting tuned for the diorama's brick + steel palette.
	var key := DirectionalLight3D.new()
	key.name = "ShowroomKeyLight"
	key.rotation_degrees = Vector3(-76.0, -28.0, 0.0)
	key.light_color = Color(1.0, 0.94, 0.86)
	key.light_energy = 0.80
	key.shadow_enabled = true
	key.shadow_bias = 0.04
	key.shadow_enabled = _garage_shadows_requested()
	add_child(key)

	var fill := DirectionalLight3D.new()
	fill.name = "ShowroomCoolFill"
	fill.rotation_degrees = Vector3(-22.0, 148.0, 0.0)
	fill.light_color = Color(0.74, 0.86, 1.0)
	fill.light_energy = 0.22
	fill.shadow_enabled = false
	add_child(fill)

	# Soft luminous pool over the turntable — the car stays the hero.
	_sweep_light = SpotLight3D.new()
	_sweep_light.name = "ShowroomSweep"
	_sweep_light.position = Vector3(0.0, 5.9, 0.0)
	_sweep_light.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	_sweep_light.light_color = Color(1.0, 0.95, 0.86)
	_sweep_light.light_energy = 1.35
	_sweep_light.spot_range = 11.0
	_sweep_light.spot_angle = 38.0
	_sweep_light.spot_attenuation = 1.4
	add_child(_sweep_light)

	# Seat the wheels on the diorama's turntable disc: the surface height is
	# measured from the mesh (0.144 m in the delivered model) instead of a
	# magic constant, so a re-export of the model cannot reintroduce a gap.
	var disc_top := _garage_turntable_surface_y()
	if disc_top >= 0.0:
		_turntable_offset = disc_top + GARAGE_COMFORT_M

	# The diorama has no ceiling of its own; a wide dark ceiling plane keeps
	# the daylit sky out of the orbit camera's view from below.
	var lid := MeshInstance3D.new()
	lid.name = "GarageCeiling"
	var lid_mesh := BoxMesh.new()
	lid_mesh.size = Vector3(17.0, 0.3, 17.0)
	lid.mesh = lid_mesh
	lid.position = Vector3(0.0, 6.55, 0.0)
	var lid_mat := StandardMaterial3D.new()
	lid_mat.albedo_color = Color(0.055, 0.062, 0.080)
	lid_mat.roughness = 0.9
	lid.material_override = lid_mat
	lid.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(lid)

	# Emissive workshop light bars under the ceiling (matches the UI family).
	var bar_tool := SurfaceTool.new()
	bar_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var bar_mesh := BoxMesh.new()
	bar_mesh.size = Vector3(7.4, 0.06, 0.20)
	for idx in range(3):
		var z_off := -4.2 + float(idx) * 4.2
		bar_tool.append_from(bar_mesh, 0, Transform3D(Basis.IDENTITY, Vector3(0.0, 6.34, z_off)))
	var bars := MeshInstance3D.new()
	bars.name = "GarageLightBars"
	bars.mesh = bar_tool.commit()
	var bar_mat := StandardMaterial3D.new()
	bar_mat.albedo_color = Color(0.78, 0.84, 0.94)
	bar_mat.emission_enabled = true
	bar_mat.emission = Color(0.66, 0.74, 0.90)
	bar_mat.emission_energy_multiplier = 1.15
	bars.material_override = bar_mat
	bars.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(bars)


## Dims and warms the diorama's PBR materials so the desert garage reads as a
## dark studio at night, matching UiTheme's graphite family, and turns its
## fluorescent tubes into real emissive strips.
func _grade_garage_materials() -> void:
	var merged := _garage_root.find_child("GarageMerged", true, false) as MeshInstance3D
	var meshes: Array[MeshInstance3D] = []
	if merged != null:
		meshes.append(merged)
	else:
		meshes = _garage_meshes(_garage_root)
	for mi in meshes:
		var mesh := mi.mesh
		if mesh == null:
			continue
		for sidx in range(mesh.get_surface_count()):
			var mat := mesh.surface_get_material(sidx)
			if mat is BaseMaterial3D:
				_grade_one_material(mat as BaseMaterial3D, mesh.surface_get_name(sidx))


func _grade_one_material(mat: BaseMaterial3D, surface_name: String) -> void:
	var lit := surface_name.to_lower().contains("light")
	if lit:
		mat.emission_enabled = true
		mat.emission = Color(1.0, 0.96, 0.86)
		mat.emission_energy_multiplier = 2.4
		mat.albedo_color = Color(1.0, 0.98, 0.92)
		return
	# ~0.42 keeps the texture detail while dropping the daylight exposure to a
	# night-workshop level: surfaces stay readable, the car stays brightest.
	mat.albedo_color = Color(
		mat.albedo_color.r * 0.42,
		mat.albedo_color.g * 0.41,
		mat.albedo_color.b * 0.45,
		1.0)
	# Night-workshop surfaces are matte: the source floor is glossy enough to
	# blow out under the overhead pool light.
	mat.metallic = 0.0
	mat.roughness = maxf(mat.roughness, 0.82)


func _garage_shadows_requested() -> bool:
	return not _has_cli_flag("--no-shadows")


## True when the flag is on the command line, either as a normal argument or
## after the `--` user-argument separator (`godot --path . -- --hangar-stage`).
func _has_cli_flag(flag: String) -> bool:
	for a in OS.get_cmdline_args():
		if a == flag:
			return true
	for a in OS.get_cmdline_user_args():
		if a == flag:
			return true
	return false


func _garage_meshes(n: Node) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	if n is MeshInstance3D:
		out.append(n as MeshInstance3D)
	for c in n.get_children():
		out.append_array(_garage_meshes(c))
	return out


## Height of the turntable surface the car is displayed on.
## The diorama is merged into one mesh, so per-surface AABBs span the whole
## room; the disc is found from raw vertices instead: the highest surface
## below knee height inside the central 2 m radius (0.144 m in the delivered
## model — the raised wooden rim sits further out at ~0.18 m and is skipped on
## purpose, because parking the wheels on the rim is what made them look sunk
## into the turntable).
## Height of the surface the showroom car is seated on (public for tests).
func get_turntable_height() -> float:
	return _turntable_offset


func _garage_turntable_surface_y() -> float:
	var best := -1.0
	# 2.8 m: the car's own footprint. The optimised (decimated) model keeps the
	# disc's surface triangles but drops the dense inner vertices, so a tighter
	# radius would miss the surface and seat the car on the floor. Any surface
	# that passes through the footprint and sits below knee height is a valid
	# display surface (floor plane = 0, disc = ~0.15).
	var radius := 2.8
	for mi in _garage_meshes(_garage_root):
		var mesh := mi.mesh
		if mesh == null:
			continue
		var xf := mi.global_transform
		for si in range(mesh.get_surface_count()):
			var arr := mesh.surface_get_arrays(si)
			if arr.is_empty() or arr[Mesh.ARRAY_VERTEX] == null:
				continue
			for v in (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array):
				var w := xf * v
				if w.y > 0.5 or w.y < 0.02:
					continue
				if Vector2(w.x, w.z).length() > radius:
					continue
				best = maxf(best, w.y)
	return best


## Bottom of the diorama's own floor surface (used to seat the stage on y = 0).
func _garage_floor_y() -> float:
	var best := 0.0
	var found := false
	for mi in _garage_meshes(_garage_root):
		var ab: AABB = mi.global_transform * mi.get_aabb()
		if ab.size.x >= 12.0 and ab.size.z >= 12.0 and (not found or ab.position.y < best):
			best = ab.position.y
			found = true
	return best


## Merges every MeshInstance3D of the diorama into one mesh per material
## (49 authored meshes / 16 materials -> <=16 surfaces), which keeps the menu
## stage cheap on Android. GDScript packed arrays are copy-on-write values, so
## the accumulation happens in plain Arrays and is packed once at the end.
## If anything goes wrong the original nodes are kept untouched.
func _garage_merge_by_material(root: Node3D) -> void:
	var groups: Dictionary = {}
	var sources := _garage_meshes(root)
	for mi in sources:
		var mesh := mi.mesh
		if mesh == null:
			continue
		var xf := mi.global_transform
		var normal_basis := xf.basis.inverse().transposed()
		for sidx in range(mesh.get_surface_count()):
			var mat: Material = mesh.surface_get_material(sidx)
			if mat == null:
				mat = mi.material_override
			var arrays := mesh.surface_get_arrays(sidx)
			if arrays.is_empty() or arrays[Mesh.ARRAY_VERTEX] == null:
				continue
			var key := str(mat.get_instance_id()) if mat != null else "__none"
			if not groups.has(key):
				groups[key] = {"mat": mat, "verts": [], "normals": [], "uvs": [], "uv2s": [], "indices": []}
			var g: Dictionary = groups[key]
			var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL] if arrays[Mesh.ARRAY_NORMAL] != null else PackedVector3Array()
			var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV] if arrays[Mesh.ARRAY_TEX_UV] != null else PackedVector2Array()
			var uv2s: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV2] if arrays[Mesh.ARRAY_TEX_UV2] != null else PackedVector2Array()
			var idxs: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
			var base: int = (g["verts"] as Array).size()
			var gv: Array = g["verts"]
			var gn: Array = g["normals"]
			var gu: Array = g["uvs"]
			var gu2: Array = g["uv2s"]
			var gi: Array = g["indices"]
			for i in range(verts.size()):
				gv.append(xf * verts[i])
				var nrm := Vector3.UP
				if normals.size() > i:
					nrm = (normal_basis * normals[i]).normalized()
				gn.append(nrm)
				var uv := Vector2.ZERO
				if uvs.size() > i:
					uv = uvs[i]
				gu.append(uv)
				gu2.append(uv2s[i] if uv2s.size() > i else uv)
			if idxs.size() > 0:
				for i in range(idxs.size()):
					gi.append(base + idxs[i])
			else:
				for i in range(verts.size()):
					gi.append(base + i)
			g["verts"] = gv
			g["normals"] = gn
			g["uvs"] = gu
			g["uv2s"] = gu2
			g["indices"] = gi

	var merged := ArrayMesh.new()
	merged.resource_name = "GarageDioramaMerged"
	for key in groups:
		var g: Dictionary = groups[key]
		var gv: Array = g["verts"]
		if gv.is_empty():
			continue
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = PackedVector3Array(gv)
		arr[Mesh.ARRAY_NORMAL] = PackedVector3Array(g["normals"])
		arr[Mesh.ARRAY_TEX_UV] = PackedVector2Array(g["uvs"])
		arr[Mesh.ARRAY_TEX_UV2] = PackedVector2Array(g["uv2s"])
		arr[Mesh.ARRAY_INDEX] = PackedInt32Array(g["indices"])
		var before := merged.get_surface_count()
		merged.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		if g["mat"] != null and merged.get_surface_count() > before:
			merged.surface_set_material(before, g["mat"])
	if merged.get_surface_count() == 0:
		return # keep the authored nodes; never leave the stage empty

	for mi in sources:
		mi.get_parent().remove_child(mi)
		mi.queue_free()
	var holder := MeshInstance3D.new()
	holder.name = "GarageMerged"
	holder.mesh = merged
	holder.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	root.add_child(holder)


# =========================================================================
# v0.1-b3 PROCEDURAL HANGAR (fallback / comparison stage)
# =========================================================================
func _build_procedural_hangar() -> void:
	var env := _make_stage_environment()
	env.fog_density = 0.017
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	# 1. Warm overhead studio key light (sculpts bodywork curves)
	var key := DirectionalLight3D.new()
	key.name = "ShowroomKeyLight"
	key.rotation_degrees = Vector3(-42.0, -32.0, 0.0)
	key.light_color = Color(1.0, 0.97, 0.93)
	key.light_energy = 1.50 # B8 DARK: kept strong — the car stays lit and readable against the dark hangar
	key.shadow_enabled = true
	key.shadow_bias = 0.03
	add_child(key)

	# 2. Cool titanium fill from the opposite flank
	var fill := DirectionalLight3D.new()
	fill.name = "ShowroomCoolFill"
	fill.rotation_degrees = Vector3(-26.0, 145.0, 0.0)
	fill.light_color = Color(0.72, 0.86, 1.0)
	fill.light_energy = 0.42 # B8 DARK: dimmed so the hangar falls off into graphite
	fill.shadow_enabled = false
	add_child(fill)

	# 3. Clean rear silhouette rim light (separates dark/white cars cleanly from hangar wall)
	var rim_l := SpotLight3D.new()
	rim_l.name = "ShowroomRimLeft"
	rim_l.position = Vector3(-5.8, 3.6, -5.6)
	rim_l.look_at_from_position(Vector3(-5.8, 3.6, -5.6), Vector3(0.0, 1.1, 0.0), Vector3.UP)
	rim_l.light_color = Color(0.86, 0.93, 1.0)
	rim_l.light_energy = 0.66
	rim_l.spot_range = 18.0
	rim_l.spot_angle = 32.0
	add_child(rim_l)
	_hangar_nodes.append(rim_l)

	var rim_r := SpotLight3D.new()
	rim_r.name = "ShowroomRimRight"
	rim_r.position = Vector3(5.8, 3.4, -5.4)
	rim_r.light_color = Color(0.82, 0.94, 1.0)
	rim_r.light_energy = 0.60
	rim_r.spot_range = 18.0
	rim_r.spot_angle = 32.0
	add_child(rim_r)
	_hangar_nodes.append(rim_r)

	_sweep_light = SpotLight3D.new()
	_sweep_light.name = "ShowroomSweep"
	_sweep_light.position = Vector3(0.0, 6.2, -3.2)
	_sweep_light.rotation_degrees = Vector3(-58.0, 180.0, 0.0)
	_sweep_light.light_color = Color(0.96, 0.98, 1.0)
	_sweep_light.light_energy = 0.55 # B8 DARK: gentler moving highlight pool on the darker floor
	_sweep_light.spot_range = 22.0
	_sweep_light.spot_angle = 36.0
	add_child(_sweep_light)

	# Architectural hangar ceiling light trusses (5 crisp luminous ribs)
	var light_bar_mat := StandardMaterial3D.new()
	light_bar_mat.albedo_color = Color(0.72, 0.78, 0.88) # B8 DARK: ribs stay, but softer — no stark white bands
	light_bar_mat.emission_enabled = true
	light_bar_mat.emission = Color(0.62, 0.70, 0.85)
	light_bar_mat.emission_energy_multiplier = 0.85
	# B8 UI-SOFTLINE (mobile lightening): the five ceiling ribs share one
	# material, so they are merged into a single MeshInstance3D — one
	# draw call instead of five, same pixels on screen.
	var bar_tool := SurfaceTool.new()
	bar_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var bar_mesh := BoxMesh.new()
	bar_mesh.size = Vector3(11.5, 0.07, 0.24)
	for idx in range(5):
		var z_off := -7.5 + float(idx) * 3.6
		bar_tool.append_from(bar_mesh, 0, Transform3D(Basis.IDENTITY, Vector3(0.0, 5.4, z_off)))
	var light_bars := MeshInstance3D.new()
	light_bars.name = "CeilingLightBars"
	light_bars.mesh = bar_tool.commit()
	light_bars.material_override = light_bar_mat
	light_bars.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(light_bars)
	_hangar_nodes.append(light_bars)

	# Rear architectural horizon backdrop wall + sleek horizontal racing light stripe
	var wall_mat := StandardMaterial3D.new()
	wall_mat.albedo_color = Color(0.040, 0.048, 0.066) # B8 DARK: graphite ~#0A0C11
	wall_mat.roughness = 0.68
	wall_mat.metallic = 0.15
	var back_wall := MeshInstance3D.new()
	var bwm := BoxMesh.new()
	bwm.size = Vector3(44.0, 12.0, 0.4)
	back_wall.mesh = bwm
	back_wall.position = Vector3(0.0, 5.5, -13.5)
	back_wall.material_override = wall_mat
	# B8 UI-SOFTLINE: the rear wall is the backmost surface — its shadow
	# can never land on anything visible. Receive-only from here on.
	back_wall.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(back_wall)
	_hangar_nodes.append(back_wall)

	# Subtle architectural vertical steel pilasters along the rear hangar wall
	var pillar_mat := StandardMaterial3D.new()
	pillar_mat.albedo_color = Color(0.058, 0.070, 0.094) # B8 DARK: graphite ~#0F1218
	pillar_mat.metallic = 0.45
	pillar_mat.roughness = 0.38
	# B8 UI-SOFTLINE: the five pilasters share one material — merged
	# into a single mesh (1 draw + 1 shadow draw instead of 5 + 5).
	# They still cast: their soft shadows on the rear wall stay.
	var pillar_tool := SurfaceTool.new()
	pillar_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pillar_mesh := BoxMesh.new()
	pillar_mesh.size = Vector3(0.32, 11.5, 0.55)
	for px in [-12.0, -6.0, 0.0, 6.0, 12.0]:
		pillar_tool.append_from(pillar_mesh, 0, Transform3D(Basis.IDENTITY, Vector3(px, 5.4, -13.1)))
	var pilasters := MeshInstance3D.new()
	pilasters.name = "HangarPilasters"
	pilasters.mesh = pillar_tool.commit()
	pilasters.material_override = pillar_mat
	add_child(pilasters)
	_hangar_nodes.append(pilasters)

	# Sleek architectural horizontal LED accent bar high on the rear hangar wall (above car & typography!)
	var horizon_stripe := MeshInstance3D.new()
	var hsm := BoxMesh.new()
	hsm.size = Vector3(26.0, 0.07, 0.08)
	horizon_stripe.mesh = hsm
	horizon_stripe.position = Vector3(0.0, 3.65, -12.9)
	var hsm_mat := StandardMaterial3D.new()
	hsm_mat.albedo_color = Color(0.75, 0.82, 0.92)
	hsm_mat.emission_enabled = true
	hsm_mat.emission = Color(0.55, 0.68, 0.85)
	hsm_mat.emission_energy_multiplier = 0.7 # B8 DARK: dimmer horizon line
	horizon_stripe.material_override = hsm_mat
	# B8 UI-SOFTLINE: thin emissive decals flush with the wall — their
	# cast shadow can never be seen. Receive only.
	horizon_stripe.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(horizon_stripe)
	_hangar_nodes.append(horizon_stripe)

	var red_accent_bar := MeshInstance3D.new()
	var ram := BoxMesh.new()
	ram.size = Vector3(5.6, 0.09, 0.10)
	red_accent_bar.mesh = ram
	red_accent_bar.position = Vector3(-4.2, 3.65, -12.82)
	var ram_mat := StandardMaterial3D.new()
	ram_mat.albedo_color = UiTheme.COLOR_ACCENT_PRIMARY
	ram_mat.emission_enabled = true
	ram_mat.emission = UiTheme.COLOR_ACCENT_PRIMARY
	ram_mat.emission_energy_multiplier = 1.45
	red_accent_bar.material_override = ram_mat
	red_accent_bar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF # B8 UI-SOFTLINE: wall decal, see stripe above
	add_child(red_accent_bar)
	_hangar_nodes.append(red_accent_bar)

	# Satin architectural concrete studio floor (smooth matte sheen — zero harsh specular hotspots!)
	var floor_mesh := MeshInstance3D.new()
	floor_mesh.name = "ShowroomFloor"
	var plane := PlaneMesh.new()
	plane.size = Vector2(120.0, 120.0)
	floor_mesh.mesh = plane
	var floor_mat := StandardMaterial3D.new()
	floor_mat.albedo_color = Color(0.046, 0.055, 0.074) # B8 DARK: graphite ~#0C0E13
	floor_mat.metallic = 0.08
	floor_mat.roughness = 0.58
	floor_mesh.material_override = floor_mat
	# B8 UI-SOFTLINE: the ground plane receives every shadow in the room;
	# casting from it is meaningless (nothing sits below it).
	floor_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(floor_mesh)
	_hangar_nodes.append(floor_mesh)

	# Low-profile brushed-titanium motorsport turntable
	var disc := MeshInstance3D.new()
	disc.name = "HighlightDisc"
	var cyl := CylinderMesh.new()
	cyl.top_radius = 3.55
	cyl.bottom_radius = 3.72
	cyl.height = 0.04
	cyl.radial_segments = 64
	disc.mesh = cyl
	disc.position = Vector3(0.0, 0.01, 0.0)
	var disc_mat := StandardMaterial3D.new()
	disc_mat.albedo_color = Color(0.086, 0.102, 0.133) # B8 DARK: ~#161A22 — still reads as the lit stage under the car
	disc_mat.metallic = 0.42
	disc_mat.roughness = 0.26
	disc.material_override = disc_mat
	# B8 UI-SOFTLINE: the turntable disc lies flat on the floor; only the
	# car casts a visible shadow onto it. Receive only.
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(disc)
	_hangar_nodes.append(disc)

	# Subtle telemetry floor rings (white primary + faint cyan outer dial)
	for i in range(2):
		var ring := MeshInstance3D.new()
		ring.name = "GridRing%d" % i
		var torus := TorusMesh.new()
		var r := 3.74 if i == 0 else 5.25
		torus.inner_radius = r
		torus.outer_radius = r + (0.040 if i == 0 else 0.022)
		torus.rings = 64
		ring.mesh = torus
		ring.position = Vector3(0.0, 0.02, 0.0)
		var rm := StandardMaterial3D.new()
		var col := Color(0.90, 0.95, 1.0) if i == 0 else UiTheme.COLOR_ACCENT_SECONDARY
		var e := 0.60 if i == 0 else 0.30 # B8 DARK: white dial ring softened (cyan accent ring unchanged)
		rm.albedo_color = Color(col, e * 0.65)
		rm.emission_enabled = true
		rm.emission = col
		rm.emission_energy_multiplier = e
		rm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		ring.material_override = rm
		# B8 UI-SOFTLINE: flat emissive rings flush with the floor —
		# receive only, like the disc under them.
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(ring)
		_hangar_nodes.append(ring)


## Fraction of the fleet maximum for one spec key.
func _spec_pct(key: String, val: float) -> float:
	var fleet_max := 0.0
	for i in range(VehicleCatalog.get_count()):
		fleet_max = maxf(fleet_max, float(VehicleCatalog.get_entry(i).get(key, 0.0)))
	return clampf(val / maxf(fleet_max, 0.001), 0.0, 1.0)


func _spec_text(key: String, val: float) -> String:
	match key:
		"top_speed_kmh":
			return UiTheme.fa_int(int(round(val))) + " کیلومتر بر ساعت"
		"engine_force_n":
			return UiTheme.fa_int_grouped(int(round(val))) + " نیوتن"
		"mass_kg":
			return UiTheme.fa_int_grouped(int(round(val))) + " کیلوگرم"
	return UiTheme.fa_float(val, 2)


func _show_vehicle(index: int, animate: bool = true) -> void:
	var count := VehicleCatalog.get_count()
	if count <= 0:
		return
	_selected_index = ((index % count) + count) % count
	SettingsManager.set_selected_vehicle(_selected_index)

	if _car_instance != null and is_instance_valid(_car_instance):
		_car_instance.queue_free()
		_car_instance = null

	var entry := VehicleCatalog.get_entry(_selected_index)
	var scene_path := str(entry.get("showcase_scene", entry.get("visual_scene", "")))
	if not scene_path.is_empty() and ResourceLoader.exists(scene_path):
		var packed := load(scene_path) as PackedScene
		if packed != null:
			_car_instance = packed.instantiate() as Node3D
			_car_instance.name = "ShowroomVehicle"
			_car_holder.add_child(_car_instance)
			_car_holder.rotation.y = deg_to_rad(32.0)
			var pop_d := UiTheme.motion_sec(300.0) if animate else 0.0
			if pop_d > 0.0:
				_car_holder.scale = Vector3.ONE * 0.94
				create_tween().tween_property(_car_holder, "scale", Vector3.ONE, pop_d).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
			else:
				_car_holder.scale = Vector3.ONE

	var custom_cfg := SettingsManager.get_vehicle_customization(_selected_index)
	if _car_instance != null:
		VehicleCustomization.apply_visual_to_showcase(_car_instance, _selected_index, custom_cfg)

	if _vehicle_name_label != null:
		_vehicle_name_label.text = str(entry["name_fa"])
		var fd := UiTheme.fade_sec(220.0) if animate else 0.0
		if fd > 0.0:
			_vehicle_name_label.modulate.a = 0.0
			create_tween().tween_property(_vehicle_name_label, "modulate:a", 1.0, fd)
		else:
			_vehicle_name_label.modulate.a = 1.0
	if _vehicle_model_label != null:
		_vehicle_model_label.text = str(entry["name_en"]).to_upper()
	if _vehicle_counter_label != null:
		_vehicle_counter_label.text = "خودرو %s از %s" % [UiTheme.fa_int(_selected_index + 1), UiTheme.fa_int(count)]

	_refresh_spec_bars(animate)
	if _custom_panel != null:
		_custom_panel.bind_vehicle(_selected_index, custom_cfg)

	_sync_rail_badges()
	if _carousel != null and _pager != null and _pager.visible:
		_carousel.scroll_to_index(_selected_index, true)
	_fit_camera_to_car()


func _refresh_spec_bars(animate: bool = true) -> void:
	var entry := VehicleCatalog.get_entry(_selected_index)
	var custom_cfg := SettingsManager.get_vehicle_customization(_selected_index)
	var eff := VehicleCustomization.effective_specs(entry, custom_cfg)
	if _custom_badge != null:
		_custom_badge.visible = VehicleCustomization.is_modified(custom_cfg)
	for sd in SPEC_DEFS:
		var key: String = sd[0]
		var val := float(eff.get(key, entry.get(key, 0.0)))
		var bar: ProgressBar = _spec_bars.get(key, null)
		if bar != null:
			var old_tw: Variant = _spec_tweens.get(key, null)
			if old_tw is Tween and (old_tw as Tween).is_valid():
				(old_tw as Tween).kill()
			var target := _spec_pct(key, val) * 100.0
			var bd := UiTheme.motion_sec(350.0) if animate else 0.0
			if bd > 0.0:
				var bar_tw := create_tween()
				_spec_tweens[key] = bar_tw
				bar_tw.tween_property(bar, "value", target, bd).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
			else:
				bar.value = target
		var lbl: Label = _spec_values.get(key, null)
		if lbl != null:
			lbl.text = _spec_text(key, val)


## dir = +1 → next car (to the LEFT in the RTL row), -1 → previous.
func _step_car(dir: int) -> void:
	var am := get_node_or_null("/root/AudioManager")
	if am != null and am.has_method("play_ui_car_switch"):
		am.call("play_ui_car_switch")
	_show_vehicle(_selected_index + dir)
	_idle_time = 0.0


func compute_layout_mode(_aspect: float) -> String:
	# Kilometer 2 is a landscape-only game (project setting + Android manifest). Keep all
	# viewport geometry on the landscape layout rather than creating a portrait menu variant.
	return "LANDSCAPE"


func get_layout_mode() -> String:
	return layout_mode


func _apply_layout_if_needed(force: bool = false) -> void:
	var vp := get_viewport()
	if vp == null:
		return
	var s := vp.get_visible_rect().size
	if s.x <= 0.0 or s.y <= 0.0:
		return
	if not force and s.is_equal_approx(_last_real_vp_size) and vp.size == _last_physical_vp_size:
		return
	_last_real_vp_size = s
	_last_physical_vp_size = vp.size
	apply_layout(s)


## Lays the chrome out for a logical canvas size (already divided by the
## UI scale). Every value is derived from the canvas, nothing is fixed to
## the 1280x720 design size.
func apply_layout(vp_size: Vector2) -> void:
	_vp_size = vp_size
	if vp_size.x <= 0.0 or vp_size.y <= 0.0:
		return
	layout_mode = compute_layout_mode(vp_size.x / vp_size.y)
	if _panel == null or _dock == null or _carousel == null:
		return
	var portrait := layout_mode == "PORTRAIT"
	var narrow := vp_size.x < 980.0
	var short := vp_size.y < 600.0
	var inset := 20.0 if vp_size.x >= 900.0 else 14.0
	# Handheld safe area (cutouts / system bars): the chrome is inset, the
	# vignette and the overlay scrims stay full-bleed. Zero on desktop.
	var ins := UiTheme.safe_insets(get_viewport())
	if _chrome != null:
		_chrome.offset_left = ins.x
		_chrome.offset_top = ins.y
		_chrome.offset_right = -ins.z
		_chrome.offset_bottom = -ins.w
	vp_size = Vector2(vp_size.x - ins.x - ins.z, vp_size.y - ins.y - ins.w)

	# App bar: icon-only buttons when narrow; subtitle hides when narrow.
	_top_bar.offset_left = inset
	_top_bar.offset_right = -inset
	_top_bar.offset_top = 12.0
	_top_bar.offset_bottom = 12.0 + UiTheme.TOUCH_MIN
	if _garage_top_bar != null:
		_garage_top_bar.offset_left = inset
		_garage_top_bar.offset_right = -inset
		_garage_top_bar.offset_top = 12.0
		_garage_top_bar.offset_bottom = 12.0 + UiTheme.TOUCH_MIN
	if _garage_title_lbl != null:
		_garage_title_lbl.visible = not narrow and not portrait
	for b in _nav_buttons:
		var full: String = str(b.get_meta("full_text", ""))
		b.text = "" if narrow else full
		b.tooltip_text = full
		b.custom_minimum_size = Vector2(UiTheme.TOUCH_MIN, UiTheme.TOUCH_MIN)
	if _brand_sub != null:
		_brand_sub.visible = not narrow
	if _ver_pill != null:
		_ver_pill.visible = not portrait and vp_size.x >= 760.0

	# Dock:
	# - Main Menu: clean 2-button action bar (Start Drive -> Mode Select + Garage).
	# - Garage Tab 0 (Vehicle Selection): one horizontal rail of photo cards + quick actions.
	# - Garage Tab 1 (Customization): dock hidden so the car & customizer have full height.
	_dock.offset_left = inset
	_dock.offset_right = -inset
	_dock.offset_bottom = -14.0
	_dock_row.vertical = portrait
	var cta_w := clampf(vp_size.x * 0.22, 220.0, 290.0)
	_cta_box.vertical = portrait
	_start_btn.custom_minimum_size = Vector2(cta_w if not portrait else 0.0, UiTheme.CONTROL_HEIGHT_LG)
	_start_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL if portrait else Control.SIZE_FILL
	if _garage_btn != null:
		_garage_btn.custom_minimum_size = Vector2(200.0 if not portrait else 0.0, UiTheme.CONTROL_HEIGHT_LG)
		_garage_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL if portrait else Control.SIZE_FILL
	_cta_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL if portrait else Control.SIZE_SHRINK_BEGIN
	_layout_mode_select(vp_size)

	var actions_w := 0.0
	if _garage_actions_box != null:
		_garage_actions_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL if portrait else Control.SIZE_SHRINK_BEGIN
		if _main_custom_btn != null:
			_main_custom_btn.text = "" if (narrow and not portrait) else str(_main_custom_btn.get_meta("full_text", ""))
			_main_custom_btn.custom_minimum_size = Vector2(UiTheme.CONTROL_HEIGHT_LG if (narrow and not portrait) else 160.0, UiTheme.CONTROL_HEIGHT_LG)
			_main_custom_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL if portrait else Control.SIZE_FILL
		if _garage_confirm_btn != null:
			_garage_confirm_btn.custom_minimum_size = Vector2(130.0 if not portrait else 0.0, UiTheme.CONTROL_HEIGHT_LG)
			_garage_confirm_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL if portrait else Control.SIZE_FILL
		actions_w = 0.0 if portrait else (_garage_actions_box.get_combined_minimum_size().x + 20.0)

	var pager_w := vp_size.x - inset * 2.0 if portrait else maxf(240.0, vp_size.x - inset * 2.0 - actions_w)
	# One strip, one row. Width comes from the dock, height from what the screen can
	# spare; `_layout_vehicle_rail` also re-centres the selected card afterwards.
	_layout_vehicle_rail(pager_w, vp_size.y * (0.30 if short else 0.36), portrait)
	if _dock.visible:
		_dock.update_minimum_size()
	var dock_h := _dock.get_combined_minimum_size().y if _dock.visible else 0.0
	_dock.offset_top = -14.0 - dock_h

	# Hero card on the start (right) side; full-width band in portrait.
	var top_y := 12.0 + UiTheme.TOUCH_MIN + (16.0 if short else 28.0)
	var bottom_gap := (dock_h + 14.0 if _dock.visible else 16.0) + (12.0 if short else 24.0)
	_panel.anchor_top = 0.0
	_panel.anchor_bottom = 1.0
	(_panel as VBoxContainer).alignment = BoxContainer.ALIGNMENT_END if portrait else BoxContainer.ALIGNMENT_BEGIN
	if portrait:
		# Full-width card sitting right above the dock; the car gets the
		# space above it (no empty band between card and dock).
		_panel.anchor_left = 0.0
		_panel.anchor_right = 1.0
		_panel.offset_left = inset
		_panel.offset_right = -inset
		var hero_h := _panel.get_combined_minimum_size().y
		_panel.offset_top = maxf(top_y, vp_size.y - bottom_gap - hero_h)
		_panel.offset_bottom = -bottom_gap
	else:
		var hero_w := clampf(vp_size.x * (0.34 if layout_mode == "LANDSCAPE" else 0.44), 320.0, 470.0)
		_panel.anchor_left = 1.0
		_panel.anchor_right = 1.0
		_panel.offset_left = -inset - hero_w
		_panel.offset_right = -inset
		_panel.offset_top = top_y
		_panel.offset_bottom = -bottom_gap
	_vehicle_name_label.add_theme_font_size_override("font_size", 34 if (short or portrait) else UiTheme.TYPE_DISPLAY)
	# Short canvases (high UI scale): shed secondary hero content in order —
	# the bar note, then the model line, then the counter — until it fits.
	var shed := [_spec_card.find_child("SpecNote", true, false), _vehicle_model_label.get_parent(), _vehicle_counter_label]
	for n in shed:
		(n as Control).visible = true
	if not portrait:
		var avail := (vp_size.y - bottom_gap) - top_y
		for n in shed:
			if _panel.get_combined_minimum_size().y <= avail:
				break
			(n as Control).visible = false
	_hero_rect = Rect2(Vector2(_panel.offset_left + (0.0 if portrait else vp_size.x), _panel.offset_top), Vector2.ZERO)

	# Card gallery and focused editor share a stable stage reservation. Their
	# individual surfaces float over the garage, rather than one opaque dock.
	var studio_h := clampf(vp_size.y * 0.30, 190.0, 250.0)
	if _custom_panel != null:
		if _garage_open and _garage_tab == 1:
			studio_h = _custom_panel.configure_for_available_space(vp_size.x - inset * 2.0, vp_size.y)
		_custom_panel.anchor_left = 0.0
		_custom_panel.anchor_right = 1.0
		_custom_panel.anchor_top = 1.0
		_custom_panel.anchor_bottom = 1.0
		_custom_panel.offset_left = inset
		_custom_panel.offset_right = -inset
		_custom_panel.offset_top = -inset - studio_h
		_custom_panel.offset_bottom = -inset
	var logical_h := get_viewport().get_visible_rect().size.y
	var px_scale := maxf(float(get_viewport().size.y) / logical_h, 0.1) if logical_h > 0.0 else 1.0
	var physical_width := vp_size.x * px_scale
	var button_h := maxf(50.0, ceilf(VehicleCustomizationPanel.MIN_RENDERED_TARGET / px_scale) + 1.0)
	var caption_size := maxi(UiTheme.TYPE_CAPTION, ceili(12.0 / px_scale))
	var choice_size := maxi(UiTheme.TYPE_CAPTION, ceili(VehicleCustomizationPanel.MIN_RENDERED_CHOICE_TEXT / px_scale))
	var stage_bottom := vp_size.y - inset - studio_h
	if _studio_header != null:
		_studio_header.offset_left = inset
		_studio_header.offset_right = -inset
		_studio_header.offset_top = 10.0
		_studio_header.offset_bottom = 10.0 + button_h
		if _studio_back_btn != null:
			_studio_back_btn.add_theme_font_size_override("font_size", choice_size)
			_studio_back_btn.icon = UiIcon.texture("back", maxi(18, ceili(16.0 / px_scale)))
			# Include icon/text separation and every interactive state's padding;
			# hover/pressed styles are wider than the normal Studio style.
			_studio_back_btn.custom_minimum_size = VehicleCustomizationPanel.button_minimum_for_content(_studio_back_btn, button_h, choice_size)
		if _studio_brand != null:
			# Preserve the full version label; on very narrow windows omit only
			# the redundant brand prefix so the header cannot overflow the screen.
			var brand_prefix := "K2  /  CUSTOM STUDIO  ·  "
			if physical_width < 700.0:
				brand_prefix = "K2  ·  "
			if physical_width < 400.0:
				brand_prefix = ""
			_studio_brand.text = brand_prefix + VersionInfo.BUILD
			_studio_brand.add_theme_font_size_override("font_size", caption_size)
		if _studio_title != null:
			_studio_title.add_theme_font_size_override("font_size", maxi(19, ceili(15.0 / px_scale)))
		if _studio_subtitle != null:
			var selected_name := str(VehicleCatalog.get_entry(_selected_index)["name_fa"])
			_studio_subtitle.text = "ذخیره خودکار" if physical_width < 700.0 else selected_name + "  ·  ذخیره خودکار"
			_studio_subtitle.add_theme_font_size_override("font_size", caption_size)
		if _studio_preview_overline != null:
			_studio_preview_overline.add_theme_font_size_override("font_size", caption_size)
		if _studio_preview_detail != null:
			_studio_preview_detail.add_theme_font_size_override("font_size", caption_size)
			_studio_preview_detail.visible = (stage_bottom - _studio_header.offset_bottom) * px_scale >= 155.0
		if _custom_preview_vehicle != null:
			_custom_preview_vehicle.add_theme_font_size_override("font_size", maxi(19, ceili(16.0 / px_scale)))

	# On very short landscape windows the requested dock height can rise into
	# the header. Clamp it below the measured header instead: the existing
	# editor ScrollContainers retain access to every full-size choice.
	if _garage_open and _garage_tab == 1 and _custom_panel != null and _studio_header != null:
		var header_h := maxf(button_h, _studio_header.get_combined_minimum_size().y)
		_studio_header.offset_bottom = _studio_header.offset_top + header_h
		var header_gap := maxf(8.0, ceilf(6.0 / px_scale))
		var max_studio_h := maxf(0.0, vp_size.y - inset - _studio_header.offset_bottom - header_gap)
		studio_h = minf(studio_h, max_studio_h)
		_custom_panel.offset_top = -inset - studio_h
		stage_bottom = vp_size.y - inset - studio_h
		if _studio_preview_detail != null:
			_studio_preview_detail.visible = (stage_bottom - _studio_header.offset_bottom) * px_scale >= 155.0

	# The identity plaque stays beside (not on top of) the editing dock. Size it
	# from localized content and shorten the secondary line when the stage is low.
	if _custom_preview_badge != null:
		_custom_preview_badge.anchor_left = 0.0
		_custom_preview_badge.anchor_right = 0.0
		_custom_preview_badge.anchor_top = 0.0
		_custom_preview_badge.anchor_bottom = 0.0
		var badge_width := maxf(155.0, _custom_preview_badge.get_combined_minimum_size().x)
		if _custom_preview_vehicle != null:
			var font_size := _custom_preview_vehicle.get_theme_font_size("font_size")
			var car_name_width := _custom_preview_vehicle.get_theme_font("font").get_string_size(_custom_preview_vehicle.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
			badge_width = maxf(badge_width, car_name_width + 26.0)
		badge_width = minf(badge_width, vp_size.x * 0.36)
		var badge_height := maxf(_custom_preview_badge.get_combined_minimum_size().y, 70.0)
		var min_y := _studio_header.offset_bottom + 8.0 if _studio_header != null else 70.0
		var max_y := stage_bottom - badge_height - 8.0
		# Do not draw the name plaque over navigation when no complete space is
		# left between header and dock; the name is still on the vehicle selector.
		# Vehicle identity is in the top header; freeing both sides makes the
		# 3D preview the hero instead of duplicating the previous plaque/index.
		_custom_preview_badge.visible = false
		var badge_y := maxf(min_y, minf(stage_bottom * 0.40, max_y))
		_custom_preview_badge.offset_left = inset
		_custom_preview_badge.offset_right = inset + badge_width
		_custom_preview_badge.offset_top = badge_y
		_custom_preview_badge.offset_bottom = badge_y + badge_height
	if _studio_index != null:
		_studio_index.anchor_left = 1.0
		_studio_index.anchor_right = 1.0
		_studio_index.anchor_top = 0.0
		_studio_index.anchor_bottom = 0.0
		_studio_index.offset_left = -inset - 130.0
		_studio_index.offset_right = -inset
		_studio_index.offset_top = maxf(_studio_header.offset_bottom + 8.0, stage_bottom * 0.34)
		_studio_index.offset_bottom = _studio_index.offset_top + 110.0
		_studio_index.visible = false

	if _vignette != null:
		var vg := _vignette as StudioVignette
		if _garage_open and _garage_tab == 1:
			vg.hero_from_x = -1.0
			vg.portrait_band = Vector2(-1.0, -1.0)
		else:
			vg.hero_from_x = -1.0 if portrait else maxf(0.0, vp_size.x + _panel.offset_left - 120.0)
			vg.portrait_band = Vector2(_panel.offset_top - 60.0, vp_size.y - _panel.offset_top) if portrait else Vector2(-1.0, -1.0)
		vg.queue_redraw()

	_update_settings_overlay_layout()
	_fit_camera_to_car()


## Settings card: desktop stays at 720x660. Short rendered windows use more
## horizontal space and the same component's scroll/focus at larger type.
func _update_settings_overlay_layout() -> void:
	if _settings_margin == null:
		return
	var vp := _vp_size
	if vp.x <= 0.0 or vp.y <= 0.0:
		vp = get_viewport().get_visible_rect().size
	var factor := maxf(0.05, absf(get_viewport().get_final_transform().get_scale().y))
	# Headless startup can transiently report a dummy 64x64 window. It is not
	# a supported display; wait for a meaningful rendered height instead.
	var rendered_height := vp.y * factor
	var short_window: bool = factor >= 0.25 and rendered_height >= 160.0 and rendered_height < 540.0
	var target_width := 720.0
	if short_window:
		# Reserve roughly 12 rendered pixels on each side, bounded to a
		# 624-pixel reading surface rather than a fixed logical width.
		target_width = minf(624.0, maxf(0.0, vp.x * factor - 24.0)) / factor
	var mx := maxf(12.0, (vp.x - target_width) * 0.5)
	var my := maxf(24.0, (vp.y - 660.0) * 0.5)
	_settings_margin.add_theme_constant_override("margin_left", int(mx))
	_settings_margin.add_theme_constant_override("margin_right", int(mx))
	_settings_margin.add_theme_constant_override("margin_top", int(my))
	_settings_margin.add_theme_constant_override("margin_bottom", int(my))
	if _settings_panel != null and (short_window or _settings_panel._menu_readability_short):
		_settings_panel.configure_menu_readability(factor, short_window, maxf(0.0, vp.x - 2.0 * mx))


## Fits the car into the free part of the screen (between app bar, dock and
## hero card). The Studio uses an off-axis perspective frustum, so the optical
## shift does not physically move the camera below the garage floor.
func _fit_camera_to_car() -> void:
	if _camera == null:
		return
	var vp_size := _vp_size
	if vp_size.x <= 0.0 or vp_size.y <= 0.0:
		vp_size = get_viewport().get_visible_rect().size if get_viewport() != null else Vector2(1280, 720)
	var portrait := layout_mode == "PORTRAIT"
	var safe := UiTheme.safe_insets(get_viewport())
	var top := safe.y + 12.0 + UiTheme.TOUCH_MIN + 8.0
	var dock_space := (_dock.get_combined_minimum_size().y + 28.0) if (_dock != null and _dock.visible) else 24.0
	var bottom := vp_size.y - safe.w - dock_space
	var left := safe.x
	var right := vp_size.x - safe.z
	var in_studio := _garage_open and _garage_tab == 1 and _custom_panel != null
	if in_studio:
		# The dock is bottom-anchored; reserve the space ABOVE it for the car.
		bottom = minf(bottom, vp_size.y - safe.w + _custom_panel.offset_top - 10.0)
		if _studio_header != null:
			top = safe.y + _studio_header.offset_bottom + 8.0
		# Reserve the two sides symmetrically so the plaque and index never
		# obscure a wide car on a 4:3 / compact landscape window.
		if _custom_preview_badge != null and _custom_preview_badge.visible:
			var side := minf(_custom_preview_badge.offset_right + 10.0, (right - left) * 0.32)
			left += side
			right -= side
	elif _panel != null:
		if portrait:
			bottom = minf(bottom, _panel.offset_top - 8.0)
		else:
			right = vp_size.x - safe.z + _panel.offset_left - 16.0
	var free := Rect2(left, top, maxf(right - left, 1.0 if in_studio else 120.0), maxf(bottom - top, 1.0 if in_studio else 120.0))
	var aspect := vp_size.x / maxf(1.0, vp_size.y)
	var car_w := 4.9
	var car_h := 2.4
	# The garage is a closed 16 m diorama. Preserve the safe orbit radius;
	# only in a cramped Studio, widen the lens rather than backing through walls.
	var fit_factor := 0.88 if _garage_loaded else 0.70
	var camera_limit := GARAGE_CAM_MAX_ORBIT_M if _garage_loaded else 24.0
	var base_fov := 50.0 if _garage_loaded else 34.0
	var fitted_fov := base_fov
	if in_studio:
		var needed_tan_h := car_h / maxf(0.05, 2.0 * camera_limit * (free.size.y / vp_size.y) * fit_factor)
		var needed_tan_w := car_w / maxf(0.05, 2.0 * camera_limit * aspect * (free.size.x / vp_size.x) * fit_factor)
		fitted_fov = clampf(rad_to_deg(2.0 * atan(maxf(needed_tan_h, needed_tan_w))), base_fov, 78.0)
	var v_fov := deg_to_rad(fitted_fov)
	var tan_v := tan(v_fov * 0.5)
	var r_w := car_w / maxf(0.05, 2.0 * tan_v * aspect * (free.size.x / vp_size.x) * fit_factor)
	var r_h := car_h / maxf(0.05, 2.0 * tan_v * (free.size.y / vp_size.y) * fit_factor)
	_orbit_radius = clampf(maxf(r_w, r_h), 4.8, camera_limit)
	_look_y = GARAGE_LOOK_Y if _garage_loaded else 0.72
	var vis_h := 2.0 * _orbit_radius * tan_v
	var vis_w := vis_h * aspect
	var cx := free.get_center().x / vp_size.x - 0.5
	var cy := free.get_center().y / vp_size.y - 0.5
	_current_orbit_radius = _orbit_radius
	if in_studio:
		# h/v_offset physically translate Godot's camera and can put its eye
		# below the floor on a short screen. A shifted perspective frustum instead
		# moves the projection without moving the eye through the garage shell.
		_camera.h_offset = 0.0
		_camera.v_offset = 0.0
		_camera.set_frustum(2.0 * _camera.near * tan_v, Vector2.ZERO, _camera.near, _camera.far)
	else:
		_camera.set_perspective(base_fov, _camera.near, _camera.far)
		_camera.h_offset = -cx * vis_w
		_camera.v_offset = cy * vis_h
		_camera.frustum_offset = Vector2.ZERO
	_update_camera_transform()
	if in_studio:
		_fit_studio_meshes(free)


## Fit the actual car's conservative projected mesh bounds rather than just a
## generic car centre. This also corrects the apparent vertical centre at 4:3
## and widens the lens on a very short stage while staying inside the garage.
func _studio_vehicle_bounds() -> Rect2:
	if _car_instance == null or not is_instance_valid(_car_instance) or _camera == null:
		return Rect2()
	var nodes: Array[Node] = [_car_instance]
	var result := Rect2()
	var first := true
	while not nodes.is_empty():
		var node: Node = nodes.pop_back()
		if node is MeshInstance3D:
			var mesh := node as MeshInstance3D
			if mesh.mesh != null and mesh.is_visible_in_tree():
				var aabb := mesh.get_aabb()
				for i in range(8):
					var corner := aabb.position + Vector3(aabb.size.x if i & 1 else 0.0, aabb.size.y if i & 2 else 0.0, aabb.size.z if i & 4 else 0.0)
					var projected := _camera.unproject_position(mesh.global_transform * corner)
					if first:
						result = Rect2(projected, Vector2.ZERO)
						first = false
					else:
						result = result.expand(projected)
		for child in node.get_children():
			nodes.append(child)
	return result


## World-space vertices of a conservative, rotation-invariant envelope around
## every visible mesh AABB. Projecting the vertices of this circumscribed prism
## contains every point in the rotating car, not only a few sampled angles.
## Ride-height padding also covers all customization presets without refitting.
func _studio_rotation_envelope() -> PackedVector3Array:
	var points := PackedVector3Array()
	if _car_holder == null or _car_instance == null or not is_instance_valid(_car_instance):
		return points
	var holder_inverse := _car_holder.global_transform.affine_inverse()
	var nodes: Array[Node] = [_car_instance]
	var max_radius := 0.0
	var min_y := INF
	var max_y := -INF
	while not nodes.is_empty():
		var node: Node = nodes.pop_back()
		if node is MeshInstance3D:
			var mesh := node as MeshInstance3D
			if mesh.mesh != null and mesh.is_visible_in_tree():
				var box := mesh.get_aabb()
				var to_holder := holder_inverse * mesh.global_transform
				for i in range(8):
					var corner := box.position + Vector3(box.size.x if i & 1 else 0.0, box.size.y if i & 2 else 0.0, box.size.z if i & 4 else 0.0)
					var p: Vector3 = to_holder * corner
					max_radius = maxf(max_radius, Vector2(p.x, p.z).length())
					min_y = minf(min_y, p.y)
					max_y = maxf(max_y, p.y)
		for child in node.get_children():
			nodes.append(child)
	if max_radius <= 0.0 or min_y == INF or max_y == -INF:
		return points
	# The vehicle can still be in its 0.94 -> 1.0 entrance animation when a
	# Studio fit happens. Reserve the final scale as well as the current one.
	var scale := _car_holder.global_transform.basis.get_scale().abs()
	var horizontal_scale := maxf(1.0, maxf(scale.x, scale.z))
	var radius := max_radius * horizontal_scale / cos(PI / float(STUDIO_ENVELOPE_SIDES))
	var low := minf(min_y, min_y * scale.y) - STUDIO_STANCE_MARGIN_M
	var high := maxf(max_y, max_y * scale.y) + STUDIO_STANCE_MARGIN_M
	var origin := _car_holder.global_position
	for y in [low, high]:
		for i in range(STUDIO_ENVELOPE_SIDES):
			var a := TAU * float(i) / float(STUDIO_ENVELOPE_SIDES)
			points.append(origin + Vector3(cos(a) * radius, y, sin(a) * radius))
	return points


func _project_studio_envelope(points: PackedVector3Array) -> Rect2:
	var result := Rect2()
	var first := true
	for point in points:
		var screen := _camera.unproject_position(point)
		if first:
			result = Rect2(screen, Vector2.ZERO)
			first = false
		else:
			result = result.expand(screen)
	return result


func _fit_studio_meshes(free: Rect2) -> void:
	if free.size.x <= 0.0 or free.size.y <= 0.0:
		return
	var envelope := _studio_rotation_envelope()
	if envelope.is_empty():
		return
	# Alternate fitting and centring the *complete* envelope. Once fitted,
	# automatic or dragged vehicle rotation must not change lens or projection.
	# The numerical probe changes projection only, keeping the eye in the room.
	for _step in range(6):
		var bounds := _project_studio_envelope(envelope)
		if bounds.size.x <= 0.0 or bounds.size.y <= 0.0:
			return
		var ratio := maxf(bounds.size.x / (free.size.x * 0.90), bounds.size.y / (free.size.y * 0.90))
		if ratio > 1.0:
			var max_size := 2.0 * _camera.near * tan(deg_to_rad(115.0) * 0.5)
			_camera.size = minf(max_size, _camera.size * ratio * 1.03)
			bounds = _project_studio_envelope(envelope)
		var center := bounds.get_center()
		var delta := free.get_center() - center
		var original := _camera.frustum_offset
		var probe := maxf(0.0001, _camera.size * 0.01)
		_camera.frustum_offset = original + Vector2(probe, 0.0)
		var dx := (_project_studio_envelope(envelope).get_center().x - center.x) / probe
		_camera.frustum_offset = original + Vector2(0.0, probe)
		var dy := (_project_studio_envelope(envelope).get_center().y - center.y) / probe
		var correction := Vector2.ZERO
		if absf(dx) > 0.001:
			correction.x = delta.x / dx
		if absf(dy) > 0.001:
			correction.y = delta.y / dy
		_camera.frustum_offset = original + correction
		if ratio <= 1.0 and delta.length() < 0.25:
			break



func _update_camera_transform() -> void:
	if _camera == null:
		return
	var elev := deg_to_rad(13.5 + 2.5 * sin(_orbit_phase * 0.65) * _tour_blend)
	var az := deg_to_rad(-18.0 + 10.0 * sin(_orbit_phase) * _tour_blend)
	var r := _current_orbit_radius
	var cam_pos := Vector3(sin(az) * cos(elev) * r, 0.85 + sin(elev) * r, cos(az) * cos(elev) * r)
	if _garage_loaded:
		# Keep the camera centre inside the garage's clear interior volume. The source diorama
		# has no collision shell after mesh merging, so a conservative analytic boundary is used
		# instead of relying on missing imported colliders. The orbit is also kept well below the
		# ceiling slab and above the floor while it tours during vehicle selection.
		var flat := Vector2(cam_pos.x, cam_pos.z)
		if flat.length() > GARAGE_CAM_MAX_ORBIT_M:
			flat = flat.normalized() * GARAGE_CAM_MAX_ORBIT_M
		cam_pos.x = clampf(flat.x, -GARAGE_CAM_MAX_ORBIT_M, GARAGE_CAM_MAX_ORBIT_M)
		cam_pos.z = clampf(flat.y, -GARAGE_CAM_MAX_ORBIT_M, GARAGE_CAM_MAX_ORBIT_M)
		cam_pos.y = clampf(cam_pos.y, 0.65, 5.85)
	_camera.look_at_from_position(cam_pos, Vector3(0.0, _look_y, 0.0), Vector3.UP)


# =========================================================================
# UI
# =========================================================================
func _build_ui() -> void:
	var layer := CanvasLayer.new()
	layer.name = "MenuLayer"
	add_child(layer)
	_ui_root = Control.new()
	_ui_root.name = "MenuRoot"
	_ui_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ui_root.theme = UiTheme.get_theme()
	_ui_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_ui_root)

	_vignette = StudioVignette.new()
	_vignette.name = "StudioVignette"
	_vignette.set_anchors_preset(Control.PRESET_FULL_RECT)
	_vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui_root.add_child(_vignette)

	_chrome = Control.new()
	_chrome.name = "MenuChrome"
	_chrome.set_anchors_preset(Control.PRESET_FULL_RECT)
	_chrome.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui_root.add_child(_chrome)
	_modals = UiModalStack.new(_chrome)

	_build_app_bar()
	_build_garage_top_bar()
	_build_hero()
	_build_customization_panel()
	_build_dock()
	_build_mode_select_overlay()
	_build_settings_overlay()
	_build_help_overlay()
	_build_quit_overlay()
	_sync_garage_mode(false)


func _build_app_bar() -> void:
	_top_bar = MarginContainer.new()
	_top_bar.name = "ShowroomTopNav"
	_top_bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_top_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_chrome.add_child(_top_bar)
	var row := HBoxContainer.new()
	row.name = "TopRow"
	row.layout_direction = Control.LAYOUT_DIRECTION_RTL
	row.add_theme_constant_override("separation", UiTheme.SPACE_3)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_top_bar.add_child(row)

	# Brand lockup (start side): K2 badge + game title + subtitle.
	var brand := HBoxContainer.new()
	brand.name = "Brand"
	brand.layout_direction = Control.LAYOUT_DIRECTION_RTL
	brand.add_theme_constant_override("separation", UiTheme.SPACE_3)
	brand.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(brand)
	# Brand mark: the K2 monogram from the brand kit (v0.3). It replaces the lettered
	# "K2 //" chip so the app bar, the boot splash and the loading screen all show one
	# piece of artwork. The mark is decorative, so it stays out of the focus order.
	var mark := TextureRect.new()
	mark.name = "BrandMark"
	mark.texture = load("res://assets/ui/brand/k2_mark.png")
	mark.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	mark.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	mark.custom_minimum_size = Vector2(56, 32)
	mark.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mark.accessibility_name = "K2"
	brand.add_child(mark)
	var titles := VBoxContainer.new()
	titles.add_theme_constant_override("separation", 2)
	titles.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	brand.add_child(titles)
	var game_title := UiTheme.label("کیلومتر ۲", "TitleLabel")
	game_title.add_theme_font_override("font", UiTheme.font_black())
	titles.add_child(game_title)
	_brand_sub = UiTheme.label("نمایشگاه و محوطهٔ رانندگی خودروهای ایرانی", "MetaLabel")
	titles.add_child(_brand_sub)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(spacer)

	_ver_pill = PanelContainer.new()
	_ver_pill.name = "VersionPill"
	_ver_pill.theme_type_variation = "ChipPanel"
	_ver_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_ver_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ver_pill.add_child(UiTheme.ltr_label(VersionInfo.DISPLAY, "MetaLabel"))
	row.add_child(_ver_pill)

	var settings_btn := _make_nav_button("تنظیمات", "settings", "MenuSettingsButton")
	settings_btn.pressed.connect(_on_settings_pressed)
	row.add_child(settings_btn)
	var help_btn := _make_nav_button("راهنما", "help", "HelpButton")
	help_btn.pressed.connect(_open_help)
	row.add_child(help_btn)
	var quit_btn := _make_nav_button("خروج", "power", "QuitButton")
	quit_btn.pressed.connect(request_quit)
	row.add_child(quit_btn)


func _make_nav_button(text: String, icon: String, btn_name: String) -> Button:
	var b := UiTheme.make_button(text, btn_name, false, Vector2(UiTheme.TOUCH_MIN, UiTheme.TOUCH_MIN), "icon", icon)
	b.set_meta("full_text", text)
	b.tooltip_text = text
	b.accessibility_name = text
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_nav_buttons.append(b)
	return b


func _build_garage_top_bar() -> void:
	_garage_top_bar = MarginContainer.new()
	_garage_top_bar.name = "GarageTopNav"
	_garage_top_bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_garage_top_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_garage_top_bar.visible = false
	_chrome.add_child(_garage_top_bar)

	var row := HBoxContainer.new()
	row.name = "GarageTopRow"
	row.layout_direction = Control.LAYOUT_DIRECTION_RTL
	row.add_theme_constant_override("separation", UiTheme.SPACE_3)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_garage_top_bar.add_child(row)

	_garage_back_btn = UiTheme.make_button("بازگشت به منو", "GarageBackButton", false, Vector2(0, UiTheme.TOUCH_MIN), "secondary", "back")
	_garage_back_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_garage_back_btn.pressed.connect(close_garage)
	row.add_child(_garage_back_btn)

	_garage_title_lbl = UiTheme.label("انتخاب خودرو", "TitleLabel")
	_garage_title_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(_garage_title_lbl)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(spacer)

	# No coupled tab strip: vehicle selection and customization are separate
	# main-menu entries, and selection contains no customization shortcut.


func _build_customization_panel() -> void:
	# The studio has its own clear screen-level navigation. The ordinary Garage
	# top tabs are hidden here; this button returns to vehicle selection.
	_studio_header = MarginContainer.new()
	_studio_header.name = "StudioTopNav"
	_studio_header.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_studio_header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_studio_header.visible = false
	_chrome.add_child(_studio_header)
	var nav := HBoxContainer.new()
	nav.layout_direction = Control.LAYOUT_DIRECTION_RTL
	nav.add_theme_constant_override("separation", 12)
	nav.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_studio_header.add_child(nav)
	_studio_back_btn = UiTheme.make_button("بازگشت به منو", "StudioBackButton", false, Vector2(150, 50), "secondary", "back")
	_studio_back_btn.add_theme_stylebox_override("normal", UiTheme.box(UiTheme.COLOR_SURFACE_CONTAINER, UiTheme.RADIUS_SM, UiTheme.COLOR_OUTLINE, 1, Vector4(12, 7, 12, 7)))
	_studio_back_btn.accessibility_name = "بازگشت به منوی اصلی"
	_studio_back_btn.pressed.connect(_on_studio_back_pressed)
	nav.add_child(_studio_back_btn)
	var title_col := VBoxContainer.new()
	# Estedad's tall ascender/descender box needs real air above the subtitle's dots.
	title_col.add_theme_constant_override("separation", 2)
	title_col.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	title_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	nav.add_child(title_col)
	var title := UiTheme.label("استودیو شخصی‌سازی", "TitleLabel")
	_studio_title = title
	title.add_theme_font_size_override("font_size", 21)
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_col.add_child(title)
	var sub := UiTheme.label("تغییرات به‌صورت خودکار ذخیره می‌شوند", "CaptionLabel")
	_studio_subtitle = sub
	sub.add_theme_font_size_override("font_size", UiTheme.TYPE_CAPTION)
	sub.add_theme_color_override("font_color", UiTheme.COLOR_ON_SURFACE_VARIANT)
	sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_col.add_child(sub)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	nav.add_child(spacer)
	var brand_row := HBoxContainer.new()
	brand_row.layout_direction = Control.LAYOUT_DIRECTION_LTR
	brand_row.add_theme_constant_override("separation", UiTheme.SPACE_2)
	brand_row.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	brand_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	nav.add_child(brand_row)
	var slash := UiTheme.SpeedSlash.new()
	slash.custom_minimum_size = Vector2(16, 16)
	slash.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	brand_row.add_child(slash)
	var brand := UiTheme.label("K2  /  CUSTOM STUDIO  ·  " + VersionInfo.BUILD, "MetaStrongLabel")
	_studio_brand = brand
	brand.name = "StudioBrand"
	brand.layout_direction = Control.LAYOUT_DIRECTION_LTR
	brand.text_direction = Control.TEXT_DIRECTION_LTR
	brand.add_theme_font_size_override("font_size", UiTheme.TYPE_CAPTION)
	brand.add_theme_color_override("font_color", UiTheme.COLOR_ON_SURFACE_VARIANT)
	brand.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	brand.mouse_filter = Control.MOUSE_FILTER_IGNORE
	brand_row.add_child(brand)

	_custom_panel = VehicleCustomizationPanel.new()
	_custom_panel.name = "VehicleCustomizationPanel"
	_custom_panel.visible = false
	_custom_panel.customization_changed.connect(_on_customization_changed)
	_custom_panel.reset_requested.connect(_on_customization_reset)
	_chrome.add_child(_custom_panel)

	# Editorial identity plaque: text and frame are input-transparent so users
	# can still rotate the 3D car by dragging anywhere on the free stage.
	_custom_preview_badge = PanelContainer.new()
	_custom_preview_badge.name = "CustomPreviewBadge"
	_custom_preview_badge.layout_direction = Control.LAYOUT_DIRECTION_LTR
	_custom_preview_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_custom_preview_badge.visible = false
	_custom_preview_badge.add_theme_stylebox_override("panel", UiTheme.box(Color(UiTheme.COLOR_SURFACE, 0.92), UiTheme.RADIUS_SM, UiTheme.COLOR_OUTLINE, 1, Vector4(12, 8, 12, 8)))
	_chrome.add_child(_custom_preview_badge)
	var col := VBoxContainer.new()
	col.layout_direction = Control.LAYOUT_DIRECTION_RTL
	col.add_theme_constant_override("separation", 3)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_custom_preview_badge.add_child(col)
	var overline := UiTheme.label("پیش‌نمایش زنده", "CaptionLabel")
	_studio_preview_overline = overline
	overline.add_theme_color_override("font_color", VehicleCustomizationPanel.STUDIO_ACCENT)
	overline.add_theme_font_size_override("font_size", 12)
	overline.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(overline)
	_custom_preview_vehicle = UiTheme.label("", "TitleLabel")
	_custom_preview_vehicle.add_theme_font_size_override("font_size", 23)
	_custom_preview_vehicle.clip_text = true
	_custom_preview_vehicle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(_custom_preview_vehicle)
	var detail := UiTheme.label("برای چرخش بکشید", "CaptionLabel")
	_studio_preview_detail = detail
	detail.add_theme_font_size_override("font_size", 12)
	detail.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(detail)

	_studio_index = VBoxContainer.new()
	_studio_index.name = "StudioVehicleIndex"
	_studio_index.layout_direction = Control.LAYOUT_DIRECTION_LTR
	_studio_index.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_studio_index.visible = false
	_chrome.add_child(_studio_index)
	_studio_index_value = UiTheme.label("01", "DisplayLabel")
	_studio_index_value.layout_direction = Control.LAYOUT_DIRECTION_LTR
	_studio_index_value.text_direction = Control.TEXT_DIRECTION_LTR
	_studio_index_value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_studio_index_value.add_theme_font_size_override("font_size", 54)
	_studio_index_value.add_theme_color_override("font_color", UiTheme.COLOR_PRIMARY)
	_studio_index_value.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_studio_index.add_child(_studio_index_value)
	var idx_caption := UiTheme.label("K2  /  06", "CaptionLabel")
	idx_caption.layout_direction = Control.LAYOUT_DIRECTION_LTR
	idx_caption.text_direction = Control.TEXT_DIRECTION_LTR
	idx_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	idx_caption.add_theme_font_size_override("font_size", 14)
	idx_caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_studio_index.add_child(idx_caption)


func _build_hero() -> void:
	_panel = VBoxContainer.new()
	_panel.name = "HeroTelemetryBlock"
	_panel.add_theme_constant_override("separation", UiTheme.SPACE_2)
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_chrome.add_child(_panel)

	var text_box := VBoxContainer.new()
	text_box.name = "HeroText"
	text_box.layout_direction = Control.LAYOUT_DIRECTION_RTL
	text_box.add_theme_constant_override("separation", 0)
	text_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(text_box)
	_vehicle_counter_label = UiTheme.label("", "OverlineLabel")
	_vehicle_counter_label.name = "VehicleCounter"
	text_box.add_child(_vehicle_counter_label)
	_vehicle_name_label = UiTheme.label("", "DisplayLabel")
	_vehicle_name_label.name = "VehicleName"
	_vehicle_name_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.6))
	_vehicle_name_label.add_theme_constant_override("shadow_offset_y", 2)
	_vehicle_name_label.clip_text = true
	_vehicle_name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	text_box.add_child(_vehicle_name_label)
	var model_row := HBoxContainer.new()
	model_row.layout_direction = Control.LAYOUT_DIRECTION_RTL
	model_row.add_theme_constant_override("separation", UiTheme.SPACE_2)
	model_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text_box.add_child(model_row)
	model_row.add_child(UiTheme.label("دیفرانسیل جلو", "CaptionLabel"))
	model_row.add_child(UiTheme.label("·", "CaptionLabel"))
	_vehicle_model_label = UiTheme.ltr_label("", "CaptionLabel")
	_vehicle_model_label.name = "VehicleModel"
	model_row.add_child(_vehicle_model_label)
	_custom_badge = PanelContainer.new()
	_custom_badge.name = "CustomStatusChip"
	_custom_badge.theme_type_variation = "ChipPanel"
	_custom_badge.visible = false
	var cb_row := HBoxContainer.new()
	cb_row.layout_direction = Control.LAYOUT_DIRECTION_RTL
	cb_row.add_theme_constant_override("separation", 4)
	cb_row.add_child(UiIcon.make("tune", 14, UiTheme.COLOR_PRIMARY))
	cb_row.add_child(UiTheme.label("شخصی‌سازی‌شده", "CaptionLabel"))
	_custom_badge.add_child(cb_row)
	model_row.add_child(_custom_badge)

	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, UiTheme.SPACE_2)
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(gap)

	_spec_card = PanelContainer.new()
	_spec_card.name = "SpecCard"
	_spec_card.theme_type_variation = "GlassPanel"
	_spec_card.add_theme_stylebox_override("panel", UiTheme.glass_style(UiTheme.RADIUS_LG, Vector4(20, 16, 20, 16)))
	_spec_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(_spec_card)
	var specs := VBoxContainer.new()
	specs.layout_direction = Control.LAYOUT_DIRECTION_RTL
	specs.add_theme_constant_override("separation", UiTheme.SPACE_3)
	specs.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_spec_card.add_child(specs)
	for sd in SPEC_DEFS:
		var item := VBoxContainer.new()
		item.add_theme_constant_override("separation", 6)
		item.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var row := HBoxContainer.new()
		row.layout_direction = Control.LAYOUT_DIRECTION_RTL
		row.add_theme_constant_override("separation", UiTheme.SPACE_2)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(UiIcon.make(sd[2], 20, UiTheme.COLOR_ON_SURFACE_VARIANT))
		var k_lbl := UiTheme.label(sd[1], "BodyMutedLabel")
		k_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(k_lbl)
		var v_lbl := UiTheme.label("", "ValueLabel")
		v_lbl.name = "SpecValue_" + str(sd[0])
		row.add_child(v_lbl)
		item.add_child(row)
		var pb := ProgressBar.new()
		pb.name = "SpecBar_" + str(sd[0])
		pb.theme_type_variation = "StatBar"
		pb.show_percentage = false
		pb.custom_minimum_size = Vector2(0, 6)
		pb.max_value = 100.0
		pb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		item.add_child(pb)
		specs.add_child(item)
		_spec_bars[sd[0]] = pb
		_spec_values[sd[0]] = v_lbl
	var note := UiTheme.label("طول هر نوار نسبت به بیشترین مقدار در نمایشگاه است.", "CaptionLabel", true)
	note.name = "SpecNote"
	specs.add_child(note)


func _build_dock() -> void:
	_dock = MarginContainer.new()
	_dock.name = "BottomCinemaDock"
	_dock.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_dock.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_chrome.add_child(_dock)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", UiTheme.SPACE_3)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dock.add_child(col)

	# Prompt chips sit over the 3D showroom floor, which can be bright concrete;
	# a dark island guarantees >= 4.5:1 caption contrast in every camera state.
	var hint_slot := HBoxContainer.new()
	hint_slot.alignment = BoxContainer.ALIGNMENT_END
	hint_slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(hint_slot)
	var hint_plate := PanelContainer.new()
	hint_plate.name = "GamepadHintPlate"
	hint_plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hint_plate.add_theme_stylebox_override("panel", UiTheme.pill_style(Color(UiTheme.COLOR_SURFACE, 0.92)))
	hint_slot.add_child(hint_plate)
	_hint_row = HBoxContainer.new()
	_hint_row.name = "GamepadHint"
	_hint_row.layout_direction = Control.LAYOUT_DIRECTION_RTL
	_hint_row.add_theme_constant_override("separation", UiTheme.SPACE_5)
	_hint_row.alignment = BoxContainer.ALIGNMENT_END
	_hint_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hint_plate.add_child(_hint_row)
	_hint_row.add_child(InputPrompts.PromptChip.new("switch_car", "تغییر خودرو", "برای چرخاندن خودرو روی صحنه بکشید"))
	_hint_start_chip = InputPrompts.PromptChip.new("accept", "شروع رانندگی")
	_hint_row.add_child(_hint_start_chip)
	_hint_back_chip = InputPrompts.PromptChip.new("back", "بازگشت به منو")
	_hint_back_chip.visible = false
	_hint_row.add_child(_hint_back_chip)

	_dock_row = BoxContainer.new()
	_dock_row.name = "DockRow"
	_dock_row.layout_direction = Control.LAYOUT_DIRECTION_RTL
	_dock_row.add_theme_constant_override("separation", UiTheme.SPACE_4)
	_dock_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(_dock_row)

	_cta_box = BoxContainer.new()
	_cta_box.name = "CtaBox"
	_cta_box.layout_direction = Control.LAYOUT_DIRECTION_RTL
	_cta_box.add_theme_constant_override("separation", UiTheme.SPACE_3)
	_cta_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dock_row.add_child(_cta_box)
	_start_btn = UiTheme.make_button("شروع رانندگی", "StartDriveButton", true, Vector2(260, UiTheme.CONTROL_HEIGHT_LG), "primary", "play")
	_start_btn.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_start_btn.pressed.connect(_on_start_drive)
	_cta_box.add_child(_start_btn)
	_garage_btn = UiTheme.make_button("انتخاب خودرو", "GarageButton", false, Vector2(200, UiTheme.CONTROL_HEIGHT_LG), "secondary", "car")
	_garage_btn.set_meta("full_text", "انتخاب خودرو")
	_garage_btn.tooltip_text = "انتخاب خودرو از میان ۶ خودروی کاتالوگ"
	_garage_btn.accessibility_name = "انتخاب خودرو"
	_garage_btn.pressed.connect(func() -> void: open_garage(0))
	_cta_box.add_child(_garage_btn)
	_main_custom_btn = UiTheme.make_button("شخصی‌سازی", "MainCustomButton", false, Vector2(160, UiTheme.CONTROL_HEIGHT_LG), "secondary", "tune")
	_main_custom_btn.set_meta("full_text", "شخصی‌سازی")
	_main_custom_btn.tooltip_text = "شخصی‌سازی رنگ، رینگ، ارتفاع و تیونینگ فنی خودروی انتخاب‌شده"
	_main_custom_btn.accessibility_name = "شخصی‌سازی خودروی انتخاب‌شده"
	_main_custom_btn.pressed.connect(func() -> void: open_customization("menu"))
	_cta_box.add_child(_main_custom_btn)

	_garage_actions_box = HBoxContainer.new()
	_garage_actions_box.name = "GarageActionsBox"
	_garage_actions_box.layout_direction = Control.LAYOUT_DIRECTION_RTL
	_garage_actions_box.add_theme_constant_override("separation", UiTheme.SPACE_2)
	_garage_actions_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# The rail is much taller than a button; keep the actions at button height and
	# aligned with the bottom of the cards instead of stretching into tall bars.
	_garage_actions_box.size_flags_vertical = Control.SIZE_SHRINK_END
	_garage_actions_box.visible = false
	_dock_row.add_child(_garage_actions_box)
	# Deliberately no customization button/shortcut here: this screen only
	# picks a car. Customization is reached from the main menu only.
	_garage_confirm_btn = UiTheme.make_button("انتخاب و بازگشت", "GarageConfirmButton", false, Vector2(150, UiTheme.CONTROL_HEIGHT_LG), "secondary", "check")
	_garage_confirm_btn.pressed.connect(close_garage)
	_garage_actions_box.add_child(_garage_confirm_btn)

	_build_vehicle_rail()


# ============================================================ vehicle carousel (garage)
## The car selector: one horizontal strip of full-bleed cards, right-to-left, standing on a
## rounded slab.
##
## The scrolling lives in `VehicleCarousel`, which owns the pointer instead of relying on a
## `ScrollContainer` behind `Button` children. That one decision is what fixes the phone
## behaviour: a `Button` swallows pointer events, so the old rail read every swipe as a click on
## the card under the finger and never scrolled; the cards here are pure pictures and the
## carousel itself takes the drag.
##
## Geometry: `RAIL_VISIBLE_CARDS` = 3.4, so a third of the fourth card peeks in — that is the
## affordance that says "there is more to the left". Nothing fades per card: the strip slides
## under two overlays painted in the slab colour (`ui_edge_fade.gdshader`), so a card dissolves
## into the slab at exactly the rate the slab is drawn, at any scroll speed.

const RAIL_VISIBLE_CARDS := 3.4
const CARD_RADIUS := UiTheme.RADIUS_MD
const CARD_ART_SHADER := preload("res://assets/shaders/ui_card_art.gdshader")
## Width of the dissolve at each end of the strip.
const RAIL_EDGE_FADE := 26.0
## Inner padding of the slab, around the strip and above the progress segments.
const RAIL_SLAB_PAD := 12.0
const RAIL_PROGRESS_H := 3.0
const RAIL_PROGRESS_GAP := 7.0
## The slab is a touch lighter than the dock behind it, so the strip reads as a surface.
const RAIL_SLAB_COLOR := UiTheme.COLOR_SURFACE_LOW


func _build_vehicle_rail() -> void:
	_pager = Control.new()
	_pager.name = "VehiclePager"
	_pager.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_pager.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pager.visible = false
	_dock_row.add_child(_pager)

	_rail_panel = Panel.new()
	_rail_panel.name = "VehicleRailPanel"
	_rail_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_rail_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rail_panel.add_theme_stylebox_override("panel", UiTheme.box(RAIL_SLAB_COLOR, UiTheme.RADIUS_LG, UiTheme.COLOR_OUTLINE_VARIANT, 1, Vector4(0, 0, 0, 0)))
	_pager.add_child(_rail_panel)

	_carousel = VehicleCarousel.new()
	_carousel.name = "VehicleCarousel"
	_carousel.edge_fade = RAIL_EDGE_FADE
	_carousel.separation = UiTheme.SPACE_2
	_carousel.set_edge_color(RAIL_SLAB_COLOR)
	_carousel.card_tapped.connect(_on_carousel_tapped)
	# A drag/wheel/arrow only moves the strip. It never chooses a car by proximity.
	_carousel.card_hovered.connect(_on_carousel_hovered)
	_carousel.step_requested.connect(_scroll_carousel_step)
	_rail_panel.add_child(_carousel)

	_rail_progress = VehicleRailProgress.new()
	_rail_progress.name = "VehicleRailProgress"
	_rail_panel.add_child(_rail_progress)
	_carousel.set_progress_bar(_rail_progress)

	_thumb_labels.clear()
	_thumb_buttons.clear()
	for i in range(VehicleCatalog.get_count()):
		var tb := _make_vehicle_card(i)
		_carousel.add_card(tb)
		_thumb_buttons.append(tb)
	_rail_progress.show_index(_selected_index, _thumb_buttons.size())
	_resize_rail_cards(_rail_card_w, roundf(_rail_card_w * 0.72))


## A tap/activation picks the car. A drag that passes over a card is never treated as a tap.
func _on_carousel_tapped(index: int) -> void:
	if index != _selected_index:
		_step_car(index - _selected_index)


## Scrolls the visual rail by one card. Selection remains pinned until explicit card activation.
func _scroll_carousel_step(dir: int) -> void:
	if _carousel != null:
		_carousel.scroll_by_step(dir, true)
	_idle_time = 0.0


func _on_carousel_hovered(index: int) -> void:
	for i in range(_thumb_buttons.size()):
		var tb := _thumb_buttons[i]
		var want := i == index
		if bool(tb.get_meta("hover", false)) != want:
			tb.set_meta("hover", want)
			_update_card_frame(tb)


## Builds one rail card. The card is one rounded piece of full-bleed art with the name and
## the spec line printed on a darkened lower third; a `CardFrame` overlay draws the rounded
## outline (idle / hover / focus / selected) because a Button's own styleboxes are hidden
## behind the art. It stays a toggle Button so selection, focus and keyboard browsing work
## exactly as before.
func _make_vehicle_card(index: int) -> Button:
	var e := VehicleCatalog.get_entry(index)
	var tb := UiTheme.make_button("", "VehicleThumb%d" % index, false, Vector2(_rail_card_w, 170.0), "chip")
	tb.clip_contents = true
	# The carousel owns every pointer event; the card is a picture. Without this the Button
	# would swallow the drag and the strip would never scroll on a phone.
	tb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Keyboard / gamepad focus still lives on the card, so Tab browsing is unchanged.
	tb.focus_mode = Control.FOCUS_ALL
	tb.toggle_mode = true
	tb.button_group = _thumb_group
	tb.text = ""
	tb.set_meta("full_text", "%s  %s" % [UiTheme.fa_digits("%02d" % (index + 1)), str(e["short_fa"])])
	tb.set_meta("short_text", UiTheme.fa_digits("%02d" % (index + 1)))
	tb.set_meta("name_text", str(e["short_fa"]))
	tb.set_meta("hover", false)
	tb.tooltip_text = str(e["name_fa"])
	tb.accessibility_name = "خودرو %s: %s" % [UiTheme.fa_int(index + 1), str(e["name_fa"])]
	_style_rail_card(tb)

	# Art: the studio render covers the whole card. The shader rounds the corners and darkens
	# the lower third for the caption; it never touches alpha, so the card cannot vanish.
	# A ColorRect, not a TextureRect: its UV is 0..1 over the whole rect, so the shader can own
	# the crop and the corner shape with coordinates it can actually trust.
	var art := ColorRect.new()
	art.name = "CardArt"
	art.color = Color(1, 1, 1, 1)
	art.set_anchors_preset(Control.PRESET_FULL_RECT)
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = CARD_ART_SHADER
	mat.set_shader_parameter("radius", float(CARD_RADIUS))
	mat.set_shader_parameter("art_zoom", 1.08)
	mat.set_shader_parameter("art_offset", Vector2(0.0, 0.08))
	var card_tex := _vehicle_card(str(e["id"]))
	if card_tex != null:
		mat.set_shader_parameter("art", card_tex)
	art.material = mat
	tb.add_child(art)

	# Rounded outline. Drawn over the art, so it is the only thing that gives the card an edge.
	var frame := Panel.new()
	frame.name = "CardFrame"
	frame.set_anchors_preset(Control.PRESET_FULL_RECT)
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tb.add_child(frame)

	# Order badge (۰۱ … ۰۶) as a small pill in the top corner.
	var badge := Label.new()
	badge.name = "ThumbBadge"
	badge.text = UiTheme.fa_digits("%02d" % (index + 1))
	badge.add_theme_font_override("font", UiTheme.font_meta_bold())
	badge.add_theme_font_size_override("font_size", UiTheme.TYPE_CAPTION)
	badge.add_theme_color_override("font_color", UiTheme.COLOR_ON_SURFACE)
	badge.add_theme_stylebox_override("normal", UiTheme.box(Color(UiTheme.COLOR_SURFACE, 0.84), UiTheme.RADIUS_FULL, UiTheme.COLOR_OUTLINE_VARIANT, 1, Vector4(9, 2, 9, 2)))
	badge.set_anchors_preset(Control.PRESET_TOP_LEFT)
	badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tb.add_child(badge)

	# Selected pill: only visible on the active card.
	var sel := Label.new()
	sel.name = "ThumbSelected"
	sel.text = "انتخاب‌شده"
	sel.add_theme_font_override("font", UiTheme.font_meta_bold())
	sel.add_theme_font_size_override("font_size", UiTheme.TYPE_CAPTION)
	sel.add_theme_color_override("font_color", UiTheme.COLOR_ON_PRIMARY)
	# 5.18:1 warm off-white on deep orange (baseline white on #FF5A3C was ~3.1:1).
	sel.add_theme_stylebox_override("normal", UiTheme.box(UiTheme.COLOR_PRIMARY_CONTAINER, UiTheme.RADIUS_FULL, Color(0, 0, 0, 0), 0, Vector4(10, 2, 10, 2)))
	sel.set_anchors_preset(Control.PRESET_TOP_LEFT)
	sel.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sel.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	sel.clip_text = true
	sel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tb.add_child(sel)

	# Name, printed on the darkened lower third of the art.
	var cap := Label.new()
	cap.name = "ThumbCaption"
	cap.text = str(e["short_fa"])
	cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cap.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	cap.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	cap.offset_left = 10.0
	cap.offset_right = -10.0
	cap.offset_top = -46.0
	cap.offset_bottom = -24.0
	cap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cap.theme_type_variation = "LabelStrong"
	cap.add_theme_font_size_override("font_size", 18)
	cap.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.65))
	cap.add_theme_constant_override("shadow_offset_y", 1)
	tb.add_child(cap)
	_thumb_labels.append(cap)

	# Spec line: real numbers from the catalog, Persian digits, units in Latin.
	var spec := Label.new()
	spec.name = "ThumbSpec"
	var spd_run := UiTheme.isolate_ltr("%s km/h" % UiTheme.fa_int(int(round(float(e.get("top_speed_kmh", 0.0))))))
	var mass_run := UiTheme.isolate_ltr("%s kg" % UiTheme.fa_int(int(round(float(e.get("mass_kg", 0.0))))))
	spec.text = "%s  ·  %s" % [spd_run, mass_run]
	spec.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	spec.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	spec.offset_left = 10.0
	spec.offset_right = -10.0
	spec.offset_top = -24.0
	spec.offset_bottom = -8.0
	spec.add_theme_font_override("font", UiTheme.font_meta())
	spec.add_theme_font_size_override("font_size", UiTheme.TYPE_CAPTION)
	spec.add_theme_color_override("font_color", UiTheme.COLOR_ON_SURFACE_VARIANT)
	spec.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.6))
	spec.add_theme_constant_override("shadow_offset_y", 1)
	spec.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tb.add_child(spec)

	# Hover comes from the carousel (`_on_carousel_hovered`): the card itself no longer receives
	# pointer events, which is exactly what lets the finger drag scroll the strip.
	tb.focus_entered.connect(func() -> void:
		_update_card_frame(tb))
	tb.focus_exited.connect(func() -> void:
		_update_card_frame(tb))

	var idx := index
	# Two ways in, one handler. A pointer tap goes through the carousel (the card itself never sees
	# it), while activating the control from the accessibility layer or from code still arrives as
	# `pressed` — the card stays a real toggle Button, so screen readers and keyboard activation keep
	# working. Moving focus alone is not a selection; activation is explicit.
	tb.pressed.connect(func() -> void: _on_carousel_tapped(idx))
	_update_card_frame(tb)
	return tb


## Shader material of a card's art (null when the card has no art).
func _card_art_material(tb: Button) -> ShaderMaterial:
	var art := tb.get_node_or_null("CardArt") as Control
	if art == null:
		return null
	return art.material as ShaderMaterial


## Paints the rounded outline: idle = hairline, hover = brighter hairline, focus = white ring,
## selected = vermilion border with a soft glow. One function owns all four states so they can
## never disagree with `_sync_rail_badges()`.
func _update_card_frame(tb: Button) -> void:
	var frame := tb.get_node_or_null("CardFrame") as Panel
	var mat := _card_art_material(tb)
	var on := tb.button_pressed
	var hot := bool(tb.get_meta("hover", false))
	var foc := tb.has_focus()
	if frame != null:
		var sb: StyleBoxFlat
		if foc:
			# Focus stays visible even on the selected card (selection also has the filled pill).
			sb = UiTheme.box(Color(0, 0, 0, 0), CARD_RADIUS, UiTheme.COLOR_FOCUS, 3)
			sb.set_expand_margin_all(-1.0)
		elif on:
			sb = UiTheme.box(Color(0, 0, 0, 0), CARD_RADIUS, UiTheme.COLOR_PRIMARY, 2)
		elif hot:
			sb = UiTheme.box(Color(0, 0, 0, 0), CARD_RADIUS, Color(1, 1, 1, 0.42), 1)
		else:
			sb = UiTheme.box(Color(0, 0, 0, 0), CARD_RADIUS, UiTheme.COLOR_OUTLINE_VARIANT, 1)
		sb.draw_center = false
		frame.add_theme_stylebox_override("panel", sb)
	if mat != null:
		mat.set_shader_parameter("dim", 0.0 if (on or hot) else 0.16)


## Button styleboxes for a rail card. The button itself only provides the hit area, the
## keyboard focus and a flat card-coloured backing for cards whose art is missing; every
## visible edge comes from `CardFrame` + the art shader.
func _style_rail_card(tb: Button) -> void:
	var idle := UiTheme.box(UiTheme.COLOR_SURFACE_LOW, CARD_RADIUS, Color(0, 0, 0, 0), 0, Vector4(0, 0, 0, 0))
	var hover := UiTheme.box(UiTheme.COLOR_SURFACE_HIGH, CARD_RADIUS, Color(0, 0, 0, 0), 0, Vector4(0, 0, 0, 0))
	var on := UiTheme.box(UiTheme.COLOR_SURFACE_CONTAINER, CARD_RADIUS, Color(0, 0, 0, 0), 0, Vector4(0, 0, 0, 0))
	tb.add_theme_stylebox_override("normal", idle)
	tb.add_theme_stylebox_override("hover", hover)
	tb.add_theme_stylebox_override("pressed", on)
	tb.add_theme_stylebox_override("hover_pressed", on)
	# The focus ring is drawn by `CardFrame` (a Button's focus stylebox would sit behind the art).
	tb.add_theme_stylebox_override("focus", UiTheme.empty_box())


## `canvas_items` may use a logical viewport that differs from the window's rendered pixel size.
## Convert between the two so short landscape phones get readable card typography.
static func _rail_render_scale_y_for(logical_h: float, window_h: float) -> float:
	if logical_h <= 0.0 or window_h <= 0.0:
		return 1.0
	return clampf(window_h / logical_h, 0.1, 8.0)


static func _rail_card_is_tight(card_h: float, render_scale_y: float) -> bool:
	return card_h * render_scale_y < 124.0


func _rail_render_scale_y() -> float:
	var viewport := get_viewport()
	if viewport == null:
		return 1.0
	return _rail_render_scale_y_for(viewport.get_visible_rect().size.y,
		float(DisplayServer.window_get_size().y))


## Sizes every card in the strip and the slab it stands on. The card is one piece of art, so its
## height only has to leave room for the name and the spec line (44 px) on the darkened lower
## third; the strip stays one row by construction — there is no wrap and no second line.
## All geometry is set here, in one place, so the slab, the strip and the progress segments can
## never disagree after a resize.
func _resize_rail_cards(card_w: float, card_h: float) -> void:
	_rail_card_w = card_w
	# `canvas_items` + `keep_height` can expose a 1558x720 logical canvas on an 844x390
	# phone. Scale typography in rendered pixels, then convert it back to logical font units;
	# otherwise the spec line stays visible at only ~6 px and the card name is too small.
	var render_scale := _rail_render_scale_y()
	var card_pixels := card_h * render_scale
	var tight := _rail_card_is_tight(card_h, render_scale)
	var cap_pixels := clampi(int(round(card_pixels * 0.113)), 12, 17)
	var selected_cap_pixels := cap_pixels if tight else clampi(cap_pixels + 2, 13, 19)
	_rail_cap_font_off = maxi(1, int(round(cap_pixels / render_scale)))
	_rail_cap_font_on = maxi(1, int(round(selected_cap_pixels / render_scale)))
	var spec_pixels := clampi(int(round(card_pixels * 0.079)), 9, 12)
	_rail_spec_font = maxi(1, int(round(spec_pixels / render_scale)))
	var spec_h := float(_rail_spec_font + 5)
	var cap_h := float(_rail_cap_font_on + 8)
	for tb in _thumb_buttons:
		tb.custom_minimum_size = Vector2(card_w, card_h)
		var mat := _card_art_material(tb)
		if mat != null:
			mat.set_shader_parameter("rect_size", Vector2(card_w, card_h))
		var spec := tb.get_node_or_null("ThumbSpec") as Label
		if spec != null:
			spec.visible = not tight
			spec.add_theme_font_size_override("font_size", _rail_spec_font)
			spec.offset_top = -(spec_h + 8.0)
			spec.offset_bottom = -8.0
		# The pills are placed absolutely: anchored offsets get mirrored in this RTL tree and a
		# pill could end up half outside a narrow card, clipped by the card's own clip_contents.
		# Their width comes from the font, not from `get_combined_minimum_size()` — that cache is
		# still empty the first time cards are built (the text has not been shaped yet).
		var badge := tb.get_node_or_null("ThumbBadge") as Label
		if badge != null:
			badge.size = Vector2(36.0, 26.0)
			badge.position = Vector2(10.0, 10.0)
		var sel := tb.get_node_or_null("ThumbSelected") as Label
		if sel != null:
			sel.size = Vector2(98.0, 26.0)
			sel.position = Vector2(maxf(10.0, card_w - 10.0 - sel.size.x), 10.0)
		var cap := tb.get_node_or_null("ThumbCaption") as Label
		if cap != null:
			cap.add_theme_font_size_override("font_size", _rail_cap_font_off)
			if tight:
				cap.offset_top = -(cap_h + 14.0)
				cap.offset_bottom = -9.0
			else:
				cap.offset_top = -(spec_h + cap_h + 11.0)
				cap.offset_bottom = -(spec_h + 11.0)
		_update_card_frame(tb)
	if _carousel != null:
		var inner := maxf(160.0, _rail_avail_w - RAIL_SLAB_PAD * 2.0)
		# Size first, then the card size: the carousel's scroll limits are derived from both.
		_carousel.position = Vector2(RAIL_SLAB_PAD, RAIL_SLAB_PAD)
		_carousel.size = Vector2(inner, card_h)
		_carousel.set_card_size(card_w, card_h)
	if _rail_progress != null:
		_rail_progress.position = Vector2(RAIL_SLAB_PAD + RAIL_EDGE_FADE, RAIL_SLAB_PAD + card_h + RAIL_PROGRESS_GAP)
		_rail_progress.size = Vector2(maxf(40.0, _rail_avail_w - (RAIL_SLAB_PAD + RAIL_EDGE_FADE) * 2.0), RAIL_PROGRESS_H)
	if _pager != null:
		_pager.custom_minimum_size = Vector2(0, RAIL_SLAB_PAD * 2.0 + card_h + RAIL_PROGRESS_GAP + RAIL_PROGRESS_H)
		_pager.update_minimum_size()


## Lays the strip out for the space the dock actually gives it. There are no arrows to subtract
## any more: the whole slab width is the strip.
func _layout_vehicle_rail(avail_w: float, max_card_h: float, portrait: bool) -> void:
	if _carousel == null or _pager == null:
		return
	_rail_avail_w = avail_w
	var inner := maxf(160.0, avail_w - RAIL_SLAB_PAD * 2.0)
	var card_w := inner / RAIL_VISIBLE_CARDS
	card_w = clampf(card_w, 148.0 if portrait else 164.0, 268.0)
	# Height is capped by the space the screen can spare, so a short landscape phone
	# gets shorter cards instead of a strip that runs off the bottom edge. 0.72 keeps the card
	# slightly taller than the raw art crop, which leaves the lower third for the caption.
	var card_h := clampf(roundf(card_w * 0.72), 104.0, maxf(104.0, max_card_h))
	_resize_rail_cards(card_w, card_h)
	_sync_rail_badges()
	# Snap, never animate: a resize must not fling the strip.
	_carousel.scroll_to_index(_selected_index, false)


## The selected pill and caption weight follow the chosen car; progress segments follow rail position.
func _sync_rail_badges() -> void:
	for i in range(_thumb_buttons.size()):
		var tb := _thumb_buttons[i]
		var on := (i == _selected_index)
		tb.set_pressed_no_signal(on)
		var sel := tb.get_node_or_null("ThumbSelected") as Control
		if sel != null:
			sel.visible = on
		if i < _thumb_labels.size():
			_thumb_labels[i].text = str(tb.get_meta("name_text"))
			var fs := _rail_cap_font_on if on else _rail_cap_font_off
			_thumb_labels[i].add_theme_font_size_override("font_size", fs)
		_update_card_frame(tb)
	if _carousel != null:
		_carousel.notify_centered(_selected_index)
	if _rail_progress != null:
		_rail_progress.show_index(_selected_index, _thumb_buttons.size())


## Card art for a rail card: the in-engine showroom render first, the baked loading-plate
## crop as a fallback. Missing files degrade to an empty card instead of breaking the rail.
@warning_ignore("unused_private_class_variable")
static var _card_tex_cache: Dictionary = {}

func _vehicle_card(vehicle_id: String) -> Texture2D:
	if _card_tex_cache.has(vehicle_id):
		return _card_tex_cache[vehicle_id] as Texture2D
	var slug := str(VEHICLE_CARD_SLUG.get(vehicle_id, ""))
	var tex: Texture2D = null
	if not slug.is_empty():
		for ext in ["webp", "png"]:
			var path := "res://assets/ui/vehicle_cards/card_%s.%s" % [slug, ext]
			if ResourceLoader.exists(path):
				tex = load(path) as Texture2D
				break
	if tex == null:
		tex = _thumb_texture(vehicle_id)
	_card_tex_cache[vehicle_id] = tex
	return tex


## Car photo for a selector tile (baked from the loading plate). Missing files
## degrade to an empty tile instead of breaking the strip.
static var _thumb_tex_cache: Dictionary = {}

func _thumb_texture(vehicle_id: String) -> Texture2D:
	if _thumb_tex_cache.has(vehicle_id):
		return _thumb_tex_cache[vehicle_id] as Texture2D
	var slug := str(THUMB_PLATE_SLUG.get(vehicle_id, ""))
	var tex: Texture2D = null
	if not slug.is_empty():
		var path := "res://assets/ui/vehicle_thumbs/thumb_%s.png" % slug
		if ResourceLoader.exists(path):
			tex = load(path) as Texture2D
	_thumb_tex_cache[vehicle_id] = tex
	return tex


func _make_overlay(overlay_name: String) -> Control:
	var o := Control.new()
	o.name = overlay_name
	o.set_anchors_preset(Control.PRESET_FULL_RECT)
	o.visible = false
	o.mouse_filter = Control.MOUSE_FILTER_STOP
	_ui_root.add_child(o)
	var scrim := ColorRect.new()
	scrim.name = "Scrim"
	scrim.color = UiTheme.COLOR_SCRIM
	scrim.set_anchors_preset(Control.PRESET_FULL_RECT)
	scrim.mouse_filter = Control.MOUSE_FILTER_STOP
	o.add_child(scrim)
	# Close/cancel settles an interrupted entrance immediately. A reopening
	# starts from a known state instead of racing a still-running tween.
	o.visibility_changed.connect(func() -> void:
		if not o.visible:
			_finish_overlay_animation(o))
	return o


func _make_mode_card_style(accent: Color, active: bool) -> StyleBoxFlat:
	# Quiet V6 surfaces put the real action first; focus still has its own white
	# button ring, distinct from this subtle hover/selection indication.
	var bg := UiTheme.COLOR_SURFACE_CONTAINER
	var border := Color(UiTheme.COLOR_OUTLINE, 0.30)
	if active:
		bg = UiTheme.COLOR_SURFACE_HIGH.lerp(accent, 0.08)
		border = Color(accent.r, accent.g, accent.b, 0.75)
	return UiTheme.box(bg, UiTheme.RADIUS_MD, border, 1, Vector4(20, 18, 20, 18))


func _build_mode_card(card_name: String, accent: Color, icon_name: String, badge_text: String, title_text: String, subtitle_text: String, features: Array, btn_text: String, btn_name: String, btn_variant: String, on_pressed: Callable) -> Dictionary:
	var card := PanelContainer.new()
	card.name = card_name
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var idle_sb := _make_mode_card_style(accent, false)
	var active_sb := _make_mode_card_style(accent, true)
	card.add_theme_stylebox_override("panel", idle_sb)

	var col := VBoxContainer.new()
	col.layout_direction = Control.LAYOUT_DIRECTION_RTL
	col.add_theme_constant_override("separation", UiTheme.SPACE_3)
	_mode_columns.append(col)
	card.add_child(col)

	# Compact icon and neutral status label; the button is the visual action.
	var top_row := HBoxContainer.new()
	top_row.layout_direction = Control.LAYOUT_DIRECTION_RTL
	top_row.add_theme_constant_override("separation", UiTheme.SPACE_2)
	_mode_top_rows.append(top_row)
	col.add_child(top_row)

	var medallion := PanelContainer.new()
	medallion.custom_minimum_size = Vector2(46, 46)
	medallion.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var med_sb := UiTheme.box(Color(accent.r, accent.g, accent.b, 0.10), UiTheme.RADIUS_MD, Color(accent.r, accent.g, accent.b, 0.25), 1, Vector4(10, 10, 10, 10))
	medallion.add_theme_stylebox_override("panel", med_sb)
	var med_center := CenterContainer.new()
	med_center.add_child(UiIcon.make(icon_name, 22, accent))
	medallion.add_child(med_center)
	top_row.add_child(medallion)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_row.add_child(spacer)

	# V6: plain color-coded kicker instead of a second nested pill box.
	var tag_lbl := UiTheme.label(badge_text, "MetaStrongLabel")
	tag_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tag_lbl.add_theme_color_override("font_color", accent)
	_mode_tag_labels.append(tag_lbl)
	top_row.add_child(tag_lbl)

	# Title + subtitle
	var title_box := VBoxContainer.new()
	title_box.layout_direction = Control.LAYOUT_DIRECTION_RTL
	title_box.add_theme_constant_override("separation", 4)
	col.add_child(title_box)
	var title_lbl := UiTheme.label(title_text, "TitleLabel")
	_mode_title_labels.append(title_lbl)
	title_box.add_child(title_lbl)
	var sub_lbl := UiTheme.label(subtitle_text, "HintLabel", true)
	_mode_description_labels.append(sub_lbl)
	title_box.add_child(sub_lbl)

	# Feature bullets (clean motorsport highlights, no extra divider box)
	var feat_wrap := VBoxContainer.new()
	feat_wrap.layout_direction = Control.LAYOUT_DIRECTION_RTL
	feat_wrap.add_theme_constant_override("separation", 6)
	feat_wrap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(feat_wrap)
	_mode_feature_boxes.append(feat_wrap)
	for fitem in features:
		var frow := HBoxContainer.new()
		frow.layout_direction = Control.LAYOUT_DIRECTION_RTL
		frow.add_theme_constant_override("separation", UiTheme.SPACE_2)
		var fico := UiIcon.make(str(fitem[0]), 16, accent)
		fico.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		frow.add_child(fico)
		var flbl := UiTheme.label(str(fitem[1]), "HintLabel", true)
		flbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		frow.add_child(flbl)
		feat_wrap.add_child(frow)

	# Action CTA button at bottom of card
	var btn := UiTheme.make_button(btn_text, btn_name, btn_variant == "primary", Vector2(0, UiTheme.CONTROL_HEIGHT_LG), btn_variant, icon_name)
	btn.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.pressed.connect(on_pressed)
	var set_active := func() -> void: card.add_theme_stylebox_override("panel", active_sb)
	var set_idle := func() -> void:
		if not btn.has_focus():
			card.add_theme_stylebox_override("panel", idle_sb)
	btn.focus_entered.connect(set_active)
	btn.focus_exited.connect(set_idle)
	btn.mouse_entered.connect(set_active)
	btn.mouse_exited.connect(set_idle)
	card.mouse_entered.connect(set_active)
	card.mouse_exited.connect(set_idle)
	col.add_child(btn)

	return {"card": card, "button": btn}


func _build_mode_select_overlay() -> void:
	_mode_box = _make_overlay("ModeSelectOverlay")
	_mode_feature_boxes.clear()
	_mode_title_labels.clear()
	_mode_description_labels.clear()
	_mode_tag_labels.clear()
	_mode_columns.clear()
	_mode_top_rows.clear()
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mode_box.add_child(center)
	_mode_card = PanelContainer.new()
	_mode_card.name = "ModeSelectDialog"
	_mode_card.theme_type_variation = "DialogPanel"
	var modal_sb := UiTheme.box(Color(UiTheme.COLOR_SURFACE, 0.97), UiTheme.RADIUS_XL, Color(UiTheme.COLOR_OUTLINE, 0.38), 1, Vector4(26, 22, 26, 20))
	_mode_dialog_style = UiTheme.with_shadow(modal_sb, 32, 0.60, 12.0)
	_mode_card.add_theme_stylebox_override("panel", _mode_dialog_style)
	_mode_card.custom_minimum_size = Vector2(760.0, 0.0)
	center.add_child(_mode_card)

	var v := VBoxContainer.new()
	v.layout_direction = Control.LAYOUT_DIRECTION_RTL
	v.add_theme_constant_override("separation", UiTheme.SPACE_4)
	_mode_dialog_column = v
	_mode_card.add_child(v)

	# Header bar: title + selected vehicle pill + close button
	var head_row := HBoxContainer.new()
	head_row.layout_direction = Control.LAYOUT_DIRECTION_RTL
	head_row.add_theme_constant_override("separation", UiTheme.SPACE_3)
	v.add_child(head_row)

	var head_titles := VBoxContainer.new()
	head_titles.layout_direction = Control.LAYOUT_DIRECTION_RTL
	head_titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head_titles.add_theme_constant_override("separation", 2)
	head_row.add_child(head_titles)
	var mode_heading := UiTheme.make_heading("انتخاب حالت بازی", "HeadlineLabel")
	_mode_heading_label = mode_heading.get_node("HeadingText") as Label
	head_titles.add_child(mode_heading)
	_mode_header_caption = UiTheme.label("روش رانندگی را انتخاب کنید", "HintLabel")
	head_titles.add_child(_mode_header_caption)

	var car_pill := PanelContainer.new()
	car_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	car_pill.add_theme_stylebox_override("panel", UiTheme.box(UiTheme.COLOR_SURFACE_HIGH, UiTheme.RADIUS_PILL, UiTheme.COLOR_OUTLINE_VARIANT, 1, Vector4(14, 7, 14, 7)))
	var pill_row := HBoxContainer.new()
	pill_row.layout_direction = Control.LAYOUT_DIRECTION_RTL
	pill_row.add_theme_constant_override("separation", 8)
	pill_row.add_child(UiIcon.make("car", 16, UiTheme.COLOR_PRIMARY))
	_mode_car_label = UiTheme.label("", "CaptionLabel")
	_mode_car_label.name = "ModeSelectCarLabel"
	_mode_car_label.add_theme_color_override("font_color", UiTheme.COLOR_ON_SURFACE)
	pill_row.add_child(_mode_car_label)
	car_pill.add_child(pill_row)
	head_row.add_child(car_pill)

	# Two side-by-side (landscape) / stacked (portrait) mode cards
	_mode_cards_row = BoxContainer.new()
	_mode_cards_row.name = "ModeCardsRow"
	_mode_cards_row.layout_direction = Control.LAYOUT_DIRECTION_RTL
	_mode_cards_row.add_theme_constant_override("separation", UiTheme.SPACE_4)
	v.add_child(_mode_cards_row)

	var solo_built := _build_mode_card(
		"SoloModeCard",
		UiTheme.COLOR_PRIMARY,
		"play",
		"آفلاین · آزاد",
		"رانندگی تک‌نفره",
		"رانندگی آزاد در محوطهٔ صنعتی",
		[
			["car", "رانندگی با خودروی انتخابی شما"],
			["tune", "شخصی‌سازی خودرو در گاراژ"],
		],
		"شروع رانندگی",
		"SoloModeButton",
		"primary",
		start_solo_drive
	)
	_mode_solo_card = solo_built["card"] as PanelContainer
	_solo_mode_btn = solo_built["button"] as Button
	_solo_mode_btn.accessibility_name = "شروع بازی تک‌نفره"
	_mode_cards_row.add_child(_mode_solo_card)

	var race_built := _build_mode_card(
		"RaceModeCard",
		UiTheme.COLOR_INFO,
		"speed",
		"۶ خودرو · ۳ دور",
		"مسابقه",
		"رقابت با پنج رقیب هوش مصنوعی",
		[
			["car", "خودروی انتخابی شما"],
			["tune", "شخصی‌سازی ذخیره‌شدهٔ خودرو"],
		],
		"شروع مسابقه",
		"RaceModeButton",
		"secondary",
		start_race_mode
	)
	_mode_race_card = race_built["card"] as PanelContainer
	_race_mode_btn = race_built["button"] as Button
	_race_mode_btn.accessibility_name = "شروع مسابقه با پنج رقیب هوش مصنوعی"
	_mode_cards_row.add_child(_mode_race_card)

	# Footer bar: clean Back button + subtle hint
	var foot := HBoxContainer.new()
	foot.layout_direction = Control.LAYOUT_DIRECTION_RTL
	foot.add_theme_constant_override("separation", UiTheme.SPACE_3)
	v.add_child(foot)

	_mode_cancel_btn = UiTheme.make_button("بازگشت به نمایشگاه", "ModeCancelButton", false, Vector2(180, UiTheme.TOUCH_MIN), "secondary", "back")
	_mode_cancel_btn.pressed.connect(close_mode_select)
	foot.add_child(_mode_cancel_btn)

	var fsp := Control.new()
	fsp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_child(fsp)

	_mode_hint_label = UiTheme.label("خودرو و شخصی‌سازی در گاراژ قابل تغییر است", "HintLabel")
	_mode_hint_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	foot.add_child(_mode_hint_label)


func _build_settings_overlay() -> void:
	_settings_box = _make_overlay("MenuSettingsOverlay")
	_settings_margin = MarginContainer.new()
	_settings_margin.name = "MenuSettingsMargin"
	_settings_margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	_settings_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_settings_box.add_child(_settings_margin)
	var settings_scene := load("res://scenes/ui/settings_panel.tscn") as PackedScene
	if settings_scene != null:
		_settings_panel = settings_scene.instantiate() as SettingsPanel
		_settings_panel.name = "MenuSettingsPanel"
		_settings_margin.add_child(_settings_panel)
		_settings_back_btn = _settings_panel.close_button
		_settings_back_btn.name = "MenuSettingsBackButton"
		_settings_panel.close_requested.connect(_on_settings_back)


func _build_help_overlay() -> void:
	_info_panel = _make_overlay("InfoOverlay")
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_info_panel.add_child(center)
	_info_card = PanelContainer.new()
	_info_card.name = "InfoPanel"
	_info_card.theme_type_variation = "DialogPanel"
	center.add_child(_info_card)
	var box := VBoxContainer.new()
	box.layout_direction = Control.LAYOUT_DIRECTION_RTL
	box.add_theme_constant_override("separation", UiTheme.SPACE_4)
	_info_card.add_child(box)
	box.add_child(UiTheme.make_heading("راهنما", "HeadlineLabel"))
	_help_device = SettingsPanel.Segmented.new()
	_help_device.name = "HelpDeviceTabs"
	for t in ["صفحه‌کلید", "دستهٔ بازی", "لمسی"]:
		_help_device.add_item(t)
	_help_device.item_selected.connect(func(i: int) -> void: _fill_help(i))
	box.add_child(_help_device)
	var scroll := ScrollContainer.new()
	scroll.name = "HelpScroll"
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.follow_focus = true
	box.add_child(scroll)
	# Reserve a real gutter on the left so LTR keycaps never collide with the
	# RTL scrollbar (baseline clipped Esc / touched Space against the grabber).
	var scroll_margin := MarginContainer.new()
	scroll_margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll_margin.add_theme_constant_override("margin_left", 14)
	scroll_margin.add_theme_constant_override("margin_right", 2)
	scroll.add_child(scroll_margin)
	var inner := VBoxContainer.new()
	inner.layout_direction = Control.LAYOUT_DIRECTION_RTL
	inner.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inner.add_theme_constant_override("separation", UiTheme.SPACE_4)
	scroll_margin.add_child(inner)
	_help_list = GridContainer.new()
	_help_list.name = "HelpControls"
	_help_list.layout_direction = Control.LAYOUT_DIRECTION_RTL
	_help_list.columns = 2
	_help_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_help_list.add_theme_constant_override("h_separation", UiTheme.SPACE_3)
	_help_list.add_theme_constant_override("v_separation", UiTheme.SPACE_2)
	inner.add_child(_help_list)
	inner.add_child(HSeparator.new())
	inner.add_child(UiTheme.make_heading("دربارهٔ بازی و مجوزها", "SectionLabel"))
	var about := VBoxContainer.new()
	about.name = "Credits"
	about.add_theme_constant_override("separation", UiTheme.SPACE_1)
	inner.add_child(about)
	about.add_child(UiTheme.ltr_label(VersionInfo.DISPLAY, "LabelStrong"))
	for line in [
		"ساخته‌شده با موتور Godot ۴٫۷ و Jolt Physics (هر دو با مجوز MIT).",
		"قلم‌ها: استعداد (امین عابدی)، وزیرمتن، ساحل و شبنم (صابر راستی‌کردار و همکاران) — مجوز SIL Open Font License 1.1.",
		"ارقام لاتین Changa (Eduardo Tunni) با مجوز SIL OFL 1.1؛ شبنم شامل گلیف‌های Roboto (Apache 2.0) است.",
		"مدل‌های خودرو را سفارش‌دهندهٔ پروژه فراهم کرده است؛ نام‌ها و نشان‌های تجاری متعلق به صاحبانشان است.",
	]:
		about.add_child(UiTheme.label(line, "HintLabel", true))
	# v0.1-b4 — the garage stage model is CC BY-NC 4.0: attribution is a licence
	# requirement, so it lives in the in-game credits, not only in the docs.
	var garage_credit := "محیط گاراژ: «Car Garage | Desert Garage Environment» اثر DevPoly3D (Sketchfab) — مجوز CC BY-NC 4.0 (غیرتجاری؛ قبل از انتشار تجاری باید جایگزین شود)."
	about.add_child(UiTheme.label(garage_credit, "HintLabel", true))
	var credit_link := UiTheme.ltr_label("sketchfab.com/DevPoly3D", "MetaLabel")
	about.add_child(credit_link)
	# v0.3.3 — the map is «MAP V3» (industrial depot). It replaces the racetrack.obj circuit and the
	# desert terrain of v0.2–v0.3, whose credits are retired with the art.
	var map_credit := "نقشه: «MAP V3 — محوطهٔ صنعتی/اسکله» — دارایی اختصاصی پروژه، بهینه‌شده برای موبایل."
	about.add_child(UiTheme.label(map_credit, "HintLabel", true))
	# v0.3.4 — the rail cards are rendered by this build's own showroom
	# (tools/capture_vehicle_cards.gd), so they carry no third-party credit.
	var card_credit := "کارت خودروها: رندر داخلی موتور بازی از همان گاراژ انتخاب خودرو، " \
		+ "با دوربین و نورپردازی خود بازی."
	about.add_child(UiTheme.label(card_credit, "HintLabel", true))
	var help_foot := HBoxContainer.new()
	help_foot.layout_direction = Control.LAYOUT_DIRECTION_RTL
	help_foot.add_theme_constant_override("separation", UiTheme.SPACE_3)
	box.add_child(help_foot)
	var foot_sp := Control.new()
	foot_sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot_sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	help_foot.add_child(foot_sp)
	var close_info := UiTheme.make_button("بستن", "CloseInfoButton", false, Vector2(148, UiTheme.TOUCH_MIN), "secondary", "close")
	close_info.size_flags_horizontal = Control.SIZE_SHRINK_END
	close_info.pressed.connect(_close_help)
	help_foot.add_child(close_info)


## Rebuilds the controls list for one device tab (0 kb, 1 pad, 2 touch).
func _fill_help(device_tab: int) -> void:
	if _help_list == null:
		return
	for c in _help_list.get_children():
		_help_list.remove_child(c)
		c.queue_free()
	var vp_w := get_viewport().get_visible_rect().size.x
	_help_list.columns = 2 if minf(640.0, vp_w - 32.0) >= 560.0 else 1
	if device_tab == 2:
		for row_def in [
			["throttle", "پدال سبز (راست): گاز"],
			["brake", "پدال قرمز: ترمز؛ در توقف، دنده عقب"],
			["handbrake", "نوار کهربایی: ترمز دستی"],
			["wheel", "فرمان چپ: دکمه‌ها، غربیلک یا نوار"],
			["tools", "ابزار: چراغ، بازنشانی، عکس، بازپخش"],
			["pause", "دکمهٔ توقف: منو و تنظیمات"],
		]:
			var cell := PanelContainer.new()
			cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			cell.add_theme_stylebox_override("panel", UiTheme.box(Color(UiTheme.COLOR_SURFACE_LOW, 0.65), UiTheme.RADIUS_SM, Color(0, 0, 0, 0), 0, Vector4(10, 7, 10, 7)))
			var r := HBoxContainer.new()
			r.layout_direction = Control.LAYOUT_DIRECTION_RTL
			r.add_theme_constant_override("separation", UiTheme.SPACE_2)
			r.add_child(UiIcon.make(row_def[0], 20, UiTheme.COLOR_PRIMARY))
			var l := UiTheme.label(row_def[1], "HintLabel", true)
			l.add_theme_color_override("font_color", UiTheme.COLOR_ON_SURFACE)
			l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			r.add_child(l)
			cell.add_child(r)
			_help_list.add_child(cell)
		return
	var dev := InputPrompts.Device.KEYBOARD if device_tab == 0 else InputPrompts.Device.GAMEPAD
	for row_def in [
		["throttle", "گاز"],
		["brake_reverse", "ترمز / دنده عقب (در توقف)"],
		["steer", "فرمان"],
		["handbrake", "ترمز دستی"],
		["toggle_headlights", "چراغ‌ها"],
		["reset_vehicle", "بازنشانی خودرو"],
		["camera_reset", "مرکز کردن دوربین"],
		["photo_mode", "حالت عکس"],
		["pause_game", "توقف بازی"],
		["page", "زبانهٔ قبل / بعد تنظیمات"],
	]:
		var gl := InputPrompts.glyphs(row_def[0], dev)
		var cell := PanelContainer.new()
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cell.add_theme_stylebox_override("panel", UiTheme.box(Color(UiTheme.COLOR_SURFACE_LOW, 0.65), UiTheme.RADIUS_SM, Color(0, 0, 0, 0), 0, Vector4(10, 5, 10, 5)))
		var r := HBoxContainer.new()
		r.layout_direction = Control.LAYOUT_DIRECTION_RTL
		r.add_theme_constant_override("separation", UiTheme.SPACE_2)
		var l := UiTheme.label(row_def[1], "BodyLabel")
		l.add_theme_font_size_override("font_size", UiTheme.TYPE_LABEL)
		l.clip_text = true
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		r.add_child(l)
		if gl.is_empty():
			r.add_child(UiTheme.label("از منوی توقف", "HintLabel"))
		var keys := HBoxContainer.new()
		keys.layout_direction = Control.LAYOUT_DIRECTION_LTR
		keys.add_theme_constant_override("separation", 4)
		keys.mouse_filter = Control.MOUSE_FILTER_IGNORE
		for g in gl:
			keys.add_child(InputPrompts.Glyph.new(str(g), dev))
		r.add_child(keys)
		cell.add_child(r)
		_help_list.add_child(cell)


func _build_quit_overlay() -> void:
	_quit_box = _make_overlay("QuitConfirmOverlay")
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_quit_box.add_child(center)
	_quit_card = PanelContainer.new()
	_quit_card.name = "QuitDialog"
	_quit_card.theme_type_variation = "DialogPanel"
	center.add_child(_quit_card)
	var v := VBoxContainer.new()
	v.layout_direction = Control.LAYOUT_DIRECTION_RTL
	v.add_theme_constant_override("separation", UiTheme.SPACE_4)
	_quit_card.add_child(v)
	v.add_child(UiTheme.label("از بازی خارج می‌شوید؟", "TitleLabel"))
	var body := UiTheme.label("خودروی انتخاب‌شده و تنظیمات شما ذخیره شده‌اند.", "BodyMutedLabel", true)
	body.custom_minimum_size = Vector2(300, 0)
	v.add_child(body)
	var actions := HBoxContainer.new()
	actions.layout_direction = Control.LAYOUT_DIRECTION_RTL
	actions.add_theme_constant_override("separation", UiTheme.SPACE_3)
	v.add_child(actions)
	var cancel := UiTheme.make_button("ماندن در بازی", "QuitCancelButton", false, Vector2(0, UiTheme.TOUCH_MIN), "secondary")
	cancel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cancel.pressed.connect(func() -> void: _modals.close(_quit_box))
	actions.add_child(cancel)
	var ok := UiTheme.make_button("خروج از بازی", "QuitConfirmButton", false, Vector2(0, UiTheme.TOUCH_MIN), "danger", "power")
	ok.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ok.pressed.connect(func() -> void: get_tree().quit())
	actions.add_child(ok)


func _modals_open() -> bool:
	return _modals != null and not _modals.is_empty()


## Kill any unfinished open tween and restore an exact, reusable rest state.
## This also runs when a modal is hidden, without delaying Back or focus.
func _finish_overlay_animation(overlay: Control) -> void:
	if overlay == null or not is_instance_valid(overlay):
		return
	if overlay.has_meta("k2_open_tween"):
		var old: Variant = overlay.get_meta("k2_open_tween")
		if old is Tween and old.is_valid():
			old.kill()
		overlay.remove_meta("k2_open_tween")
	if overlay.has_meta("k2_open_card"):
		var old_card: Variant = overlay.get_meta("k2_open_card")
		if is_instance_valid(old_card) and old_card is Control:
			(old_card as Control).offset_transform_position = Vector2.ZERO
		overlay.remove_meta("k2_open_card")
	overlay.modulate.a = 1.0


## Short open animation for an overlay: scrim fade + card rise. Each
## invocation replaces the preceding tween; reduced motion never translates.
func _animate_overlay_open(overlay: Control, card: Control) -> void:
	if overlay == null:
		return
	_finish_overlay_animation(overlay)
	if card != null:
		card.offset_transform_position = Vector2.ZERO
		overlay.set_meta("k2_open_card", card)
	var d := UiTheme.fade_sec(UiTheme.MOTION_FAST_MS + 60.0)
	if d <= 0.0:
		return
	overlay.modulate.a = 0.0
	var tw := overlay.create_tween()
	overlay.set_meta("k2_open_tween", tw)
	tw.set_parallel(true)
	tw.tween_property(overlay, "modulate:a", 1.0, d)
	if card != null and UiTheme.motion_sec(UiTheme.MOTION_MEDIUM_MS) > 0.0:
		card.offset_transform_enabled = true
		card.offset_transform_position = Vector2(0, 18)
		UiTheme.ease_enter(tw.tween_property(card, "offset_transform_position", Vector2.ZERO, UiTheme.motion_sec(UiTheme.MOTION_MEDIUM_MS)))


func _on_settings_pressed() -> void:
	if _settings_panel != null:
		_settings_panel.refresh_from_settings()
	_update_settings_overlay_layout()
	_modals.push(_settings_box, _settings_panel.default_focus() if _settings_panel != null else null, func() -> void:
		if _settings_panel == null or not _settings_panel.handle_cancel():
			_on_settings_back())
	_animate_overlay_open(_settings_box, _settings_panel)


func _on_settings_back() -> void:
	if _settings_panel != null:
		_settings_panel.flush_pending()
	_modals.close(_settings_box)


func _open_help() -> void:
	var dev_tab := 0
	match InputPrompts.current_device():
		InputPrompts.Device.GAMEPAD:
			dev_tab = 1
		InputPrompts.Device.TOUCH:
			dev_tab = 2
	_help_device.select(dev_tab)
	_fill_help(dev_tab)
	var vp := get_viewport().get_visible_rect().size
	_info_card.custom_minimum_size = Vector2(minf(640.0, vp.x - 32.0), minf(560.0, vp.y - 40.0))
	_help_list.columns = 2 if _info_card.custom_minimum_size.x >= 560.0 else 1
	_modals.push(_info_panel, _help_device.get_button(dev_tab))
	_animate_overlay_open(_info_panel, _info_card)


func _close_help() -> void:
	_modals.close(_info_panel)


## Opens the quit confirmation (focus on the safe choice).
func request_quit() -> void:
	_modals.push(_quit_box, _quit_box.find_child("QuitCancelButton", true, false) as Control)
	_animate_overlay_open(_quit_box, _quit_card)


## Legacy entry point kept for older callers (shows the help dialog).
func _show_info(_msg: String = "") -> void:
	_open_help()


## One-shot entrance: app bar drops in, hero fades in from the start side,
## dock rises. ≤ 380 ms; every property ends at its exact layout value.
func _play_menu_intro() -> void:
	var dur := UiTheme.motion_sec(UiTheme.MOTION_SLOW_MS)
	if dur <= 0.0:
		return
	var tw := create_tween()
	tw.set_parallel(true)
	for pair in [[_top_bar, Vector2(0, -24), 0.0], [_panel, Vector2(28, 0), 0.05], [_dock, Vector2(0, 24), 0.10]]:
		var c := pair[0] as Control
		if c == null:
			continue
		c.offset_transform_enabled = true
		c.offset_transform_position = pair[1]
		c.modulate.a = 0.0
		UiTheme.ease_enter(tw.tween_property(c, "offset_transform_position", Vector2.ZERO, dur).set_delay(pair[2]))
		tw.tween_property(c, "modulate:a", 1.0, dur * 0.85).set_delay(pair[2])


func is_garage_open() -> bool:
	return _garage_open


func open_garage(tab: int = 0) -> void:
	if _leaving:
		return
	_garage_open = true
	_garage_tab = clampi(tab, 0, 1)
	_sync_garage_mode(true)


## Opens customization for the currently selected car, remembering where it
## was opened from so the studio back button can return to that origin.
func open_customization(origin: String = "menu") -> void:
	if _leaving:
		return
	_customization_origin = origin if origin == "select" else "menu"
	_garage_open = true
	_garage_tab = 1
	_sync_garage_mode(true)


func get_customization_origin() -> String:
	return _customization_origin


func _on_studio_back_pressed() -> void:
	if _customization_origin == "select":
		set_garage_tab(0)
	else:
		close_garage()


func close_garage() -> void:
	if not _garage_open:
		return
	_garage_open = false
	_sync_garage_mode(false)
	if _garage_btn != null and is_inside_tree():
		_garage_btn.grab_focus()


func set_garage_tab(tab: int) -> void:
	_garage_tab = clampi(tab, 0, 1)
	if not _garage_open:
		_garage_open = true
	_sync_garage_mode(true)


func _sync_garage_mode(move_focus: bool) -> void:
	var in_select := _garage_open and _garage_tab == 0
	var in_custom := _garage_open and _garage_tab == 1
	if in_custom:
		# The editor keeps a stable stage; the vehicle itself may still turn.
		_tour_blend = 0.0
	if _top_bar != null:
		_top_bar.visible = not _garage_open
	if _garage_top_bar != null:
		_garage_top_bar.visible = in_select
	if _studio_header != null:
		_studio_header.visible = in_custom
	if _studio_index != null:
		_studio_index.visible = in_custom
	if _studio_index_value != null:
		_studio_index_value.text = "%02d" % (_selected_index + 1)
	if _studio_back_btn != null:
		if _customization_origin == "select":
			_studio_back_btn.text = "انتخاب خودرو"
			_studio_back_btn.accessibility_name = "بازگشت به انتخاب خودرو"
		else:
			_studio_back_btn.text = "بازگشت به منو"
			_studio_back_btn.accessibility_name = "بازگشت به منوی اصلی"
	if _cta_box != null:
		_cta_box.visible = not _garage_open
	if _garage_actions_box != null:
		_garage_actions_box.visible = in_select
	if _pager != null:
		_pager.visible = in_select
	if _dock != null:
		_dock.visible = (not _garage_open) or in_select
	if _hint_start_chip != null:
		_hint_start_chip.visible = not _garage_open
	if _hint_back_chip != null:
		_hint_back_chip.visible = in_select
	if _panel != null:
		_panel.visible = (not _garage_open) or in_select
	if _custom_panel != null:
		_custom_panel.visible = in_custom
		if in_custom:
			_custom_panel.bind_vehicle(_selected_index, SettingsManager.get_vehicle_customization(_selected_index))
			_custom_panel.show_category_gallery(false)
		else:
			_custom_panel.dismiss_confirmation()
	if _custom_preview_badge != null:
		_custom_preview_badge.visible = false
		_custom_preview_vehicle.text = str(VehicleCatalog.get_entry(_selected_index)["name_fa"])
	if _vp_size.x > 0.0 and _vp_size.y > 0.0:
		apply_layout(_vp_size)
	# Global mesh transforms are settled on the following frame, not just in
	# the deferred-call queue. Refit after they settle, including reduced motion.
	if in_custom and is_inside_tree():
		_refit_studio_after_frame()
	if move_focus and is_inside_tree():
		if in_select and _selected_index >= 0 and _selected_index < _thumb_buttons.size():
			_thumb_buttons[_selected_index].grab_focus()
		elif in_custom and _custom_panel != null:
			_custom_panel.default_focus().grab_focus()


func _refit_studio_after_frame() -> void:
	await get_tree().process_frame
	if is_inside_tree() and _garage_open and _garage_tab == 1:
		_fit_camera_to_car()


func _on_customization_changed(cfg: Dictionary) -> void:
	SettingsManager.set_vehicle_customization(_selected_index, cfg, true)
	if _car_instance != null and is_instance_valid(_car_instance):
		VehicleCustomization.apply_visual_to_showcase(_car_instance, _selected_index, cfg)
	_refresh_spec_bars(true)
	_idle_time = 0.0


func _on_customization_reset() -> void:
	var def := SettingsManager.reset_vehicle_customization(_selected_index, true)
	if _custom_panel != null:
		_custom_panel.bind_vehicle(_selected_index, def)
	if _car_instance != null and is_instance_valid(_car_instance):
		VehicleCustomization.apply_visual_to_showcase(_car_instance, _selected_index, def)
	_refresh_spec_bars(true)
	_idle_time = 0.0


## The logical canvas can remain tall while a landscape phone renders it at
## a small physical size. Use both dimensions so optional bullets do not
## crowd out legible descriptions and real actions on short windows.
func _layout_mode_select(vp_size: Vector2) -> void:
	if _mode_card == null or vp_size.x <= 0.0 or vp_size.y <= 0.0:
		return
	var mode_portrait := layout_mode == "PORTRAIT" or vp_size.x < 700.0
	var view := get_viewport()
	var render_scale := 1.0
	if view != null:
		render_scale = maxf(0.05, absf(view.get_final_transform().get_scale().y))
	var rendered_height := vp_size.y * render_scale
	var measurable: bool = render_scale >= 0.25 and rendered_height >= 160.0
	var physically_short: bool = measurable and rendered_height < 540.0
	var physically_tiny: bool = measurable and rendered_height < 300.0
	if _mode_cards_row != null:
		_mode_cards_row.vertical = mode_portrait
	if physically_tiny:
		var tiny_dialog_style := UiTheme.dialog_style()
		tiny_dialog_style.content_margin_top = 14.0
		tiny_dialog_style.content_margin_bottom = 14.0
		_mode_card.add_theme_stylebox_override("panel", tiny_dialog_style)
	elif _mode_dialog_style != null:
		# Keep the shadowed dialog style installed by _build_mode_select_overlay;
		# removing the override here used to drop the shadow on desktop layouts.
		_mode_card.add_theme_stylebox_override("panel", _mode_dialog_style)
	if _mode_dialog_column != null:
		_mode_dialog_column.add_theme_constant_override("separation", 4 if physically_tiny else UiTheme.SPACE_4)
	for col in _mode_columns:
		col.add_theme_constant_override("separation", 4 if physically_tiny else UiTheme.SPACE_3)
	for top in _mode_top_rows:
		top.visible = not physically_tiny
	var dialog_w := 440.0 if mode_portrait else 760.0
	if physically_short and not mode_portrait:
		dialog_w = minf(676.0, maxf(0.0, vp_size.x * render_scale - 24.0)) / render_scale
	_mode_card.custom_minimum_size = Vector2(maxf(0.0, minf(dialog_w, vp_size.x - 32.0)), 0.0)
	var show_features: bool = not physically_short and vp_size.y >= (640.0 if mode_portrait else 500.0)
	for fb in _mode_feature_boxes:
		if fb != null:
			fb.visible = show_features
	if _mode_header_caption != null:
		_mode_header_caption.visible = not physically_short
	if _mode_hint_label != null:
		_mode_hint_label.visible = not physically_short

	var description_size := UiTheme.TYPE_BODY
	var title_size := UiTheme.TYPE_TITLE
	var tag_size := UiTheme.TYPE_CAPTION
	var action_size := UiTheme.TYPE_BODY_LG
	var back_size := UiTheme.TYPE_LABEL
	var heading_size := UiTheme.TYPE_HEADLINE
	var action_height := UiTheme.CONTROL_HEIGHT_LG
	var back_height := UiTheme.TOUCH_MIN
	if physically_short and not mode_portrait:
		# Bounded increases respect the viewport while targeting roughly 13px
		# descriptive text and a 44px action on the actual rendered window.
		description_size = clampi(ceili(13.5 / render_scale), UiTheme.TYPE_BODY, 54)
		title_size = clampi(ceili(16.0 / render_scale), UiTheme.TYPE_TITLE, 64)
		tag_size = clampi(ceili(13.0 / render_scale), UiTheme.TYPE_CAPTION, 48)
		action_size = clampi(ceili(13.5 / render_scale), UiTheme.TYPE_BODY_LG, 54)
		back_size = clampi(ceili(12.5 / render_scale), UiTheme.TYPE_LABEL, 50)
		heading_size = clampi(ceili(16.0 / render_scale), UiTheme.TYPE_HEADLINE, 64)
		action_height = clampf(ceilf(44.0 / render_scale), UiTheme.CONTROL_HEIGHT_LG, 180.0)
		back_height = action_height
	if _mode_heading_label != null:
		_mode_heading_label.add_theme_font_size_override("font_size", heading_size)
	for l in _mode_description_labels:
		l.add_theme_font_size_override("font_size", description_size)
	for l in _mode_title_labels:
		l.add_theme_font_size_override("font_size", title_size)
	for l in _mode_tag_labels:
		l.add_theme_font_size_override("font_size", tag_size)
	if _mode_car_label != null:
		_mode_car_label.add_theme_font_size_override("font_size", tag_size)
	for b in [_solo_mode_btn, _race_mode_btn]:
		if b != null:
			b.add_theme_font_size_override("font_size", action_size)
			b.custom_minimum_size.y = action_height
	if _mode_cancel_btn != null:
		_mode_cancel_btn.add_theme_font_size_override("font_size", back_size)
		_mode_cancel_btn.custom_minimum_size.y = back_height


func is_mode_select_open() -> bool:
	return _mode_box != null and _mode_box.visible


func open_mode_select() -> void:
	if _leaving or _mode_box == null:
		return
	var car_name := str(VehicleCatalog.get_entry(_selected_index)["name_fa"])
	var cust := SettingsManager.get_vehicle_customization(_selected_index)
	if _mode_car_label != null:
		_mode_car_label.text = "%s · شخصی‌سازی‌شده" % car_name if VehicleCustomization.is_modified(cust) else car_name
	_layout_mode_select(get_viewport().get_visible_rect().size)
	_modals.push(_mode_box, _solo_mode_btn)
	_animate_overlay_open(_mode_box, _mode_card)


func close_mode_select() -> void:
	if _mode_box != null and _mode_box.visible:
		_modals.close(_mode_box)


## LAN lobby entry retired from the mode menu in v0.3.5 (replaced by the
## race card); the lobby scene and session code stay in the tree and this
## entry point remains for direct/debug launches.
func start_lan_lobby() -> void:
	if _leaving:
		return
	_leaving = true
	if _mode_box != null and _mode_box.visible:
		_modals.close(_mode_box)
	if _start_btn != null:
		_start_btn.disabled = true
	SettingsManager.set_selected_vehicle(_selected_index)
	SettingsManager.save_settings()
	SceneTransitionLayer.go(get_tree(), LAN_LOBBY_SCENE_PATH, "در حال آماده‌سازی بازی شبکه‌ای…")


func _on_lan_pressed() -> void:
	start_lan_lobby()


func start_race_mode() -> void:
	if _leaving:
		return
	_leaving = true
	if _mode_box != null and _mode_box.visible:
		_modals.close(_mode_box)
	var am := get_node_or_null("/root/AudioManager")
	if am != null and am.has_method("play_ui_start_drive"):
		am.call("play_ui_start_drive")
	SettingsManager.set_selected_vehicle(_selected_index)
	SettingsManager.save_settings()
	if _race_mode_btn != null:
		_race_mode_btn.disabled = true
	if _start_btn != null:
		_start_btn.disabled = true
	var car_name := str(VehicleCatalog.get_entry(_selected_index)["name_fa"])
	SceneTransitionLayer.go(get_tree(), RACE_SCENE_PATH, "در حال آماده‌سازی مسابقه — %s" % car_name)


func start_solo_drive() -> void:
	if _leaving:
		return
	_leaving = true
	if _mode_box != null and _mode_box.visible:
		_modals.close(_mode_box)
	var am := get_node_or_null("/root/AudioManager")
	if am != null and am.has_method("play_ui_start_drive"):
		am.call("play_ui_start_drive")
	SettingsManager.set_selected_vehicle(_selected_index)
	SettingsManager.save_settings()
	if _solo_mode_btn != null:
		_solo_mode_btn.disabled = true
	if _start_btn != null:
		_start_btn.disabled = true
	var car_name := str(VehicleCatalog.get_entry(_selected_index)["name_fa"])
	SceneTransitionLayer.go(get_tree(), DRIVING_SCENE_PATH, "در حال آماده‌سازی محوطه — %s" % car_name)


func _on_start_drive() -> void:
	open_mode_select()


## ← / → from the CTA browse cars without leaving it (RTL: ← = next car,
## which sits to the left in the selector).
func _input(event: InputEvent) -> void:
	if _modals_open() or _leaving:
		return
	var focus := get_viewport().gui_get_focus_owner()
	if not _garage_open and focus == _start_btn and focus != null:
		if event.is_action_pressed("ui_left"):
			_step_car(1)
			get_viewport().set_input_as_handled()
		elif event.is_action_pressed("ui_right"):
			_step_car(-1)
			get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if _modals_open():
		if event.is_action_pressed("ui_cancel") or event.is_action_pressed("menu_back"):
			_modals.handle_cancel()
			get_viewport().set_input_as_handled()
		return
	if _leaving:
		return
	if _garage_open:
		if event.is_action_pressed("ui_cancel") or event.is_action_pressed("menu_back"):
			if _garage_tab == 1 and _custom_panel != null and _custom_panel.handle_cancel():
				get_viewport().set_input_as_handled()
				return
			close_garage()
			get_viewport().set_input_as_handled()
			return
		if event.is_action_pressed("ui_page_left") or event.is_action_pressed("ui_page_right"):
			set_garage_tab(1 - _garage_tab)
			get_viewport().set_input_as_handled()
			return
	else:
		if event.is_action_pressed("ui_page_left"):
			_step_car(1)
			get_viewport().set_input_as_handled()
			return
		if event.is_action_pressed("ui_page_right"):
			_step_car(-1)
			get_viewport().set_input_as_handled()
			return
		if event.is_action_pressed("ui_cancel"):
			request_quit()
			get_viewport().set_input_as_handled()
			return
	# Turntable drag (mouse, and touch through emulate_mouse_from_touch).
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			_dragging_car = mb.pressed
	elif event is InputEventMouseMotion and _dragging_car:
		var mm := event as InputEventMouseMotion
		if _car_holder != null:
			_car_holder.rotate_y(mm.relative.x * 0.008)
			_idle_time = 0.0
	if _garage_open and _garage_tab == 0:
		# Arrow navigation in the vehicle rail is a scroll gesture, not a selection.
		# Picking a different car requires explicit card activation.
		if event.is_action_pressed("ui_left"):
			_scroll_carousel_step(1)
			get_viewport().set_input_as_handled()
		elif event.is_action_pressed("ui_right"):
			_scroll_carousel_step(-1)
			get_viewport().set_input_as_handled()
	elif not _garage_open:
		if event.is_action_pressed("ui_left"):
			_step_car(1)
			get_viewport().set_input_as_handled()
		elif event.is_action_pressed("ui_right"):
			_step_car(-1)
			get_viewport().set_input_as_handled()
		elif event.is_action_pressed("ui_accept"):
			_on_start_drive()
			get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	_apply_layout_if_needed(false)
	_idle_time += delta
	var still := SettingsManager.reduce_motion
	if _car_holder != null and not _dragging_car and not still:
		_car_holder.rotate_y(delta * 0.24)
	var in_studio := _garage_open and _garage_tab == 1
	_tour_blend = lerpf(_tour_blend, 1.0 if (_idle_time > 3.5 and not still and not in_studio) else 0.0, clampf(delta * 1.4, 0.0, 1.0))
	if _tour_blend > 0.01:
		_orbit_phase += delta * 0.30
	# The Studio lens is fitted to the complete turntable sweep on layout or
	# vehicle changes. Never refit per-frame or on a drag release: that makes
	# the projection jump even while the camera's eye remains stationary.
	_update_camera_transform()
	if _sweep_light != null and not still:
		_sweep_light.position.x = sin(_idle_time * 0.45) * 3.8
