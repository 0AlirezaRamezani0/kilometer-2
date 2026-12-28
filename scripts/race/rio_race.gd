class_name RioRace
extends Node3D

## Kilometer 2 race mode: one player + five independent AI rivals on the
## surveyed Rio de Janeiro loop (scaled from the imported diorama asset). Every car is the catalog VehicleBody3D/Jolt rig;
## AI drivers only feed set_control_inputs() (see AiRaceDriver). The player
## slot uses the SAME driving UI as free driving (VehicleHud: touch pads,
## pause drawer, gauge cluster, top bar) with race panels added around it,
## or an AiRaceDriver when test_mode is on (headless soak; never enabled in
## ordinary play).

const TOTAL_LAPS := 3
const TRACK_SCENE := "res://assets/race/rio_package/rio_track.glb"
const TRACK_TRIGGERS_SCENE := "res://assets/race/rio_package/RioTrack_Triggers.tscn"
const CAMERA_RIG_SCENE := "res://scenes/camera/vehicle_camera_rig.tscn"
const MENU_SCENE := "res://scenes/ui/main_menu.tscn"
const HUD_SCENE := "res://scenes/ui/vehicle_hud.tscn"
## Real photographic equirect sky (Poly Haven «sky_37», CC0) used by the race
## environment. It is a 2:1 panorama whose lower half is open sea, so the
## horizon of the sky meets the extended sea plane of the coast.
const RACE_SKY_PANORAMA_PATH := "res://assets/environment/sky/k2_race_sky_37.png"
## Rebranded copies of the package's baked textures, keyed by the source
## material name. The GLB still embeds the original "Rio de Janeiro" artwork;
## these 1:1 replacements (same pixel size and UV layout) are swapped in at
## runtime, exactly like the START/FINISH banner. The GLB file itself stays
## untouched.
const RIO_TEXTURE_REPLACEMENTS := {
	"M_Billboards": "res://assets/race/rio_package/rio_track_0740_billboards_RioDeJaneiro_v2.jpg",
	"M_Checkpoint": "res://assets/race/rio_package/rio_track_15_checkpoint_banner.png",
	"M_RioAtlas": "res://assets/race/rio_package/rio_track_rioTex.jpg",
	"M_Spectators": "res://assets/race/rio_package/rio_track_spectators.jpg",
}

enum Phase { GRID, COUNTDOWN, RACING, RESULTS }

var test_mode := false
var debug_enabled := false
var player_catalog_override := -1
var built := false

var phase: int = Phase.GRID
var race_clock := 0.0
var racers: Array[Dictionary] = []

var _grid_timer := 0.0
var _countdown_left := 0.0
var _results_shown := false
var _player_slot := -1
var _camera_rig: Node = null
var _hud: VehicleHud = null
var _sun: DirectionalLight3D = null
var _debug_lines: MeshInstance3D = null
var _debug_material: StandardMaterial3D = null
var _sky_panorama_mat: PanoramaSkyMaterial = null

var _standings_label: Label = null
var _countdown_label: Label = null
var _state_label: Label = null
var _minimap: RaceMinimap = null
var _results_panel: PanelContainer = null
var _results_rows: Label = null
var _map_panel: PanelContainer = null
var _hud_layer: CanvasLayer = null

const _LANES := [-2.0, -0.9, 0.2, 1.1, 2.0]
const _SKILLS := [0.94, 0.975, 1.0, 0.96, 0.915]

## Grid geometry, measured from the start/finish gantry (round 3).
const GRID_FIRST_ROW_BACK_M := 8.0
const GRID_ROW_PITCH_M := 9.5

## Per-map chase-camera framing (round 3). The free-drive default is tuned for
## the tight city streets; the Rio boulevard is 8.25 m wide and much faster, so
## the camera sits further back, higher and wider, and looks further up the road.
const RIO_CAM_DISTANCE_SCALE := 1.18   ## x the player's own distance setting
const RIO_CAM_HEIGHT_ADD := 0.10       ## + metres, on top of the player's height
const RIO_CAM_LOOK_HEIGHT := 1.10
const RIO_CAM_FOV := 50.0
const RIO_CAM_YAW_RATE := 7.0


static func fa_digits(s: String) -> String:
	var out := ""
	for ch in s:
		var c := ch.unicode_at(0)
		if c >= 48 and c <= 57:
			out += String.chr(0x06F0 + (c - 48))
		else:
			out += ch
	return out


static func fmt_time(t: float) -> String:
	if t <= 0.0:
		return fa_digits("--:--.-")
	var minutes := int(t) / 60
	var seconds := int(t) % 60
	var tenths := int(fmod(t, 1.0) * 10.0)
	return fa_digits("%d:%02d.%d" % [minutes, seconds, tenths])


func _ready() -> void:
	# ALWAYS so _process can hide the race additions under the pause
	# drawer; _physics_process self-guards on get_tree().paused below.
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args():
		if a == "--k2-debug" or a == "--race-debug":
			debug_enabled = true
	call_deferred("_build")


func _build() -> void:
	VehicleInputMap.ensure_actions()
	SettingsManager.load_settings()
	RioTrackData._ensure()
	AiRaceDriver.track_data = RioTrackData
	RaceMinimap.track_data = RioTrackData
	_build_environment()
	_build_grade_pass()
	# ---------------------------------------------------------------------
	# ACTIVE RACE MAP = the delivered Rio package (`Race map (476)`).
	#   assets/race/rio_package/rio_track.glb            visual + collision
	#   assets/race/rio_package/RioTrack_Triggers.tscn   4 gate volumes
	# The GLB is authored in metres with its origin at the world origin and the
	# road surface at its real elevation, so no scale or offset is applied.
	# The retired diorama import (rio.fbx + its textures) was removed from the
	# 0.3.5 source; the game-built ribbon/collision (RioCollisionBuilder) is
	# still compiled but is no longer part of the race scene.
	# ---------------------------------------------------------------------
	var packed := load(TRACK_SCENE) as PackedScene
	if packed == null:
		push_error("RioRace: failed to load " + TRACK_SCENE)
		return
	var track := packed.instantiate() as Node3D
	track.name = "RioTrack"
	track.scale = Vector3.ONE
	# Datum shift only (see RioTrackData.MAP_Y_OFFSET): the package is authored
	# with the sea at y = 0, which puts the road at -11.33 m and would trip the
	# shared vehicle controller's under-world safety net (< -8 m). Lifting the
	# map as a whole keeps the car physics script untouched.
	track.position = Vector3(0.0, RioTrackData.MAP_Y_OFFSET, 0.0)
	add_child(track)
	await get_tree().process_frame
	await get_tree().process_frame
	# The package ships no cameras/lights (the game adds its own), but drop any
	# that a future re-export might carry so the scene stays exactly one sky +
	# one sun.
	for c in track.get_children():
		if c is Camera3D or c is OmniLight3D or c is SpotLight3D or c is DirectionalLight3D:
			c.visible = false
	# The package still ships its own baked sky dome (`Sky_Dome`, a 1.1 km
	# shell with the original Rio sky painted on it). It sits inside the
	# camera's far plane and covers the HDRI sky behind it, so the race would
	# keep showing the old sky no matter what Environment.sky is set to.
	# Hide only that shell — same rule the Gauntlet builder uses.
	_hide_package_sky_shell(track)
	# Swap the package's baked Rio branding for the K2 RACE textures. Runs before
	# _place_start_line so the START/FINISH banner override still wins on the gate.
	_apply_rebranded_textures(track)
	# Wider beach + open sea to the horizon (runtime meshes beside the package).
	add_child(RioCoastExtension.build())
	# Collision: keep the package as the visual world, drive the game-built
	# ribbon + barriers from the package centreline (see RioPackageCollision).
	var disabled: Array[String] = RioPackageCollision.disable_package_collision(track)
	if not disabled.is_empty():
		print("RioRace: package collision bodies disabled: ", disabled)
	add_child(RioPackageCollision.build())
	var triggers := load(TRACK_TRIGGERS_SCENE) as PackedScene
	if triggers != null:
		var gates := triggers.instantiate() as Node3D
		gates.name = "RioTrackTriggers"
		track.add_child(gates)
	else:
		push_warning("RioRace: package trigger scene not found; progress-based laps unaffected")
	if debug_enabled:
		_build_debug_lines()
	_place_start_line(track)
	_spawn_field()
	_build_driving_ui()
	_build_hud()
	if not test_mode:
		var am := get_node_or_null("/root/AudioManager")
		if am != null and am.has_method("play_driving_music"):
			am.call("play_driving_music", false)
	reset_race()
	built = true
	print("RioRace built: test_mode=", test_mode, " debug=", debug_enabled, " racers=", racers.size(), " track_length=", RioTrackData.track_length())


## Sky + sun for the Rio loop.
##
## Round 5 (owner report: "the lighting is not balanced — make something like the
## free-drive section, except the shadows are too dark"). The free-drive look is
## the depot rig in `scenes/map/depot_map.tscn`; every value below was measured
## from that scene (Environment + ProceduralSkyMaterial + SunLight) and copied
## here, so the race and free drive now grade identically:
##     sky top (0.267,0.443,0.678) / horizon (0.722,0.749,0.780) / curve 0.15 /
##     energy 1.04 / sun_angle_max 22 / sun_curve 0.11,
##     ground bottom (0.243,0.255,0.278) / horizon (0.706,0.722,0.741),
##     ambient = sky, colour (0.878,0.898,0.937), contribution 0.72,
##     ACES, exposure 0.94, white 1.0,
##     fog colour (0.784,0.804,0.827), energy 0.92,
##     sun colour (1.00,0.968,0.925), energy 1.32, angular 1.2, -38 / -48 deg.
## The two deliberate departures are exactly the owner's exception:
##   1. SHADOWS ARE NOT BLACK — `shadow_opacity = 0.60` (depot uses 1.0), so a
##      shadow stays readable instead of collapsing to black, and
##   2. ambient is 0.62 (depot 0.52) plus a 0.16 cool bounce fill from the
##      opposite azimuth, so the shaded side of a car keeps its paint colour.
## SSAO/glow/colour-adjustment stay OFF like the depot rig; the depot is a flat
## yard and the Rio package already ships baked shading in its textures.
## Hides the package's baked sky shell so the real HDRI sky is what the race
## camera actually sees. Only the shell mesh qualifies: a MeshInstance3D whose
## global AABB is wider than 400 m on X AND Z *and* whose box is nearly as tall
## as it is wide (the dome is a 1.1 km sphere; the track ribbon is 325 x 562 m
## and only 26 m tall, the palm cluster 80 x 431 m and 5 m tall). The same
## name check is kept as a safety net.
func _hide_package_sky_shell(track_root: Node) -> void:
	var stack: Array[Node] = [track_root]
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		if node is MeshInstance3D:
			var mi := node as MeshInstance3D
			var ga := mi.get_aabb()
			var t := mi.global_transform
			var out := AABB()
			var first := true
			for ix in [0.0, 1.0]:
				for iy in [0.0, 1.0]:
					for iz in [0.0, 1.0]:
						var corner: Vector3 = t * Vector3(
							lerpf(ga.position.x, ga.end.x, ix),
							lerpf(ga.position.y, ga.end.y, iy),
							lerpf(ga.position.z, ga.end.z, iz))
						if first:
							out = AABB(corner, Vector3.ZERO)
							first = false
						else:
							out = out.expand(corner)
			var wide := out.size.x > 400.0 and out.size.z > 400.0
			var tall := out.size.y > 0.5 * maxf(out.size.x, out.size.z)
			var named := String(mi.name).to_lower().contains("sky")
			if (wide and tall) or named:
				mi.visible = false
				print("RioRace: package sky shell hidden: ", mi.name)
		for c in node.get_children():
			stack.append(c)


## Replaces the baked albedo of every surface whose material is in
## RIO_TEXTURE_REPLACEMENTS. The source material is duplicated per surface so
## the shared asset stays intact and roughness/double-sided settings are kept.
func _apply_rebranded_textures(track_root: Node) -> void:
	var replaced := 0
	var stack: Array[Node] = [track_root]
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		if node is MeshInstance3D and (node as MeshInstance3D).mesh != null:
			var mi := node as MeshInstance3D
			for i in range(mi.mesh.get_surface_count()):
				var src: Material = mi.get_surface_override_material(i)
				if src == null:
					src = mi.mesh.surface_get_material(i)
				if src == null:
					continue
				var path := String(RIO_TEXTURE_REPLACEMENTS.get(src.resource_name, ""))
				if path == "" or not ResourceLoader.exists(path):
					continue
				var tex := load(path) as Texture2D
				if tex == null:
					continue
				var mat := src.duplicate() as StandardMaterial3D
				if mat == null:
					continue
				mat.albedo_texture = tex
				mi.set_surface_override_material(i, mat)
				replaced += 1
		for c in node.get_children():
			stack.append(c)
	print("RioRace: rebranded package textures applied: ", replaced, " surfaces")


func _build_environment() -> void:
	var we := WorldEnvironment.new()
	we.name = "Environment"
	var env := Environment.new()
	var sky := Sky.new()
	# Photographic 360 sky: Poly Haven "sky_37" 2K equirect, CC0. One texture is
	# both the visible background and the light source (ambient + reflections);
	# its lower half is sea, which continues the extended sea plane to the
	# horizon.
	var sky_mat := PanoramaSkyMaterial.new()
	sky_mat.panorama = load(RACE_SKY_PANORAMA_PATH) as Texture2D
	sky_mat.energy_multiplier = 1.0
	sky_mat.filter = true
	sky.sky_material = sky_mat
	sky.radiance_size = Sky.RADIANCE_SIZE_256
	_sky_panorama_mat = sky_mat
	env.sky = sky
	env.background_mode = Environment.BG_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_color = Color(0.878, 0.898, 0.937)
	env.ambient_light_sky_contribution = 0.72
	env.ambient_light_energy = 0.86
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 0.68
	env.tonemap_white = 1.0
	env.ssao_enabled = false
	env.glow_enabled = false
	env.adjustment_enabled = false
	# Same haze as free drive (the depot reaches ~0.9 transmittance at 100 m);
	# expressed as a depth ramp because the Rio loop is 1.4 km long.
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_light_color = Color(0.72, 0.83, 0.91)
	env.fog_light_energy = 0.96
	env.fog_sun_scatter = 0.0
	env.fog_density = 1.0
	env.fog_sky_affect = 0.28
	env.fog_depth_begin = 90.0
	env.fog_depth_end = 1650.0
	env.fog_depth_curve = 1.3
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	sun.rotation_degrees = Vector3(-38.0, -48.0, 0.0)
	sun.light_color = Color(1.0, 0.968, 0.925)
	sun.light_energy = 0.86
	sun.light_specular = 1.0
	sun.light_angular_distance = 1.2
	sun.shadow_enabled = true
	sun.shadow_opacity = 0.85
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_max_distance = 220.0
	sun.shadow_blur = 1.6
	sun.shadow_bias = 0.055
	sun.shadow_normal_bias = 1.8
	sun.directional_shadow_split_1 = 0.24
	sun.directional_shadow_fade_start = 0.80
	sun.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_AND_SKY
	add_child(sun)
	_sun = sun
	_apply_shadow_quality(SettingsManager.graphics_tier)
	# The owner's exception made explicit: a shadowless, cool bounce from the
	# opposite azimuth. Free drive does not need it (a flat sunlit yard); the Rio
	# boulevard has 40 m facades whose shaded side went black without it.
	var fill := DirectionalLight3D.new()
	fill.name = "SkyFill"
	fill.rotation_degrees = Vector3(-16.0, 132.0, 0.0)
	fill.light_color = Color(0.72, 0.80, 0.95)
	fill.light_energy = 0.34
	fill.light_specular = 0.0
	fill.shadow_enabled = false
	fill.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	add_child(fill)


## Shadow budget per graphics tier. The sun itself always keeps a shadow (the
## owner's rule: shadows are never removed); only the split count and the
## shadow map distance scale with the quality setting, exactly like the
## depot map's set_shadow_quality().
func _apply_shadow_quality(tier: int) -> void:
	if _sun == null:
		return
	match tier:
		0: # سریع موبایل — یک اسپلیت، برد کوتاه
			_sun.shadow_enabled = true
			_sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
			_sun.directional_shadow_max_distance = 90.0
		1: # متعادل — دو اسپلیت
			_sun.shadow_enabled = true
			_sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
			_sun.directional_shadow_split_1 = 0.24
			_sun.directional_shadow_max_distance = 150.0
		_: # کیفیت بالا — چهار اسپلیت، برد کامل
			_sun.shadow_enabled = true
			_sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
			_sun.directional_shadow_split_1 = 0.24
			_sun.directional_shadow_max_distance = 220.0


func set_shadow_quality(tier: int) -> void:
	_apply_shadow_quality(clampi(tier, 0, 2))


## Screen-space highlight grade, applied between the 3D pass and the HUD
## (CanvasLayer 0; the free-drive HUD is layer 1, race panels layer 2).
##
## Owner report after the free-drive lighting match was applied: "the beach side
## is far too bright". Measured: 17% of the boulevard frame was clipped at or
## above 0.98, and almost all of it was the sand, the sea and the white facades,
## which the package paints into a single atlas material. A material fix is
## therefore impossible; this pass compresses only the highlight shoulder.
func _build_grade_pass() -> void:
	var layer := CanvasLayer.new()
	layer.name = "GradePass"
	layer.layer = 0
	var rect := ColorRect.new()
	rect.name = "HighlightGrade"
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	var sh := load("res://assets/shaders/race_highlight_grade.gdshader") as Shader
	if sh == null:
		return
	mat.shader = sh
	mat.set_shader_parameter("threshold", 0.62)
	mat.set_shader_parameter("strength", 0.62)
	mat.set_shader_parameter("desat", 0.22)
	rect.material = mat
	layer.add_child(rect)
	add_child(layer)


## The free-drive driving UI, reused whole: VehicleCameraRig bound to the
## player car + VehicleHud (touch pads, gauge cluster, top bar, pause
## drawer). Race panels are additive layers around it (see _build_hud).
func _build_driving_ui() -> void:
	var rig_packed := load(CAMERA_RIG_SCENE) as PackedScene
	if rig_packed != null:
		_camera_rig = rig_packed.instantiate()
		_camera_rig.name = "VehicleCameraRig"
		add_child(_camera_rig)
	var hud_packed := load(HUD_SCENE) as PackedScene
	if hud_packed == null:
		push_error("RioRace: failed to load vehicle HUD scene " + HUD_SCENE)
		return
	_hud = hud_packed.instantiate() as VehicleHud
	if _hud == null:
		push_error("RioRace: vehicle HUD scene is not a VehicleHud")
		return
	_hud.name = "VehicleHud"
	add_child(_hud)
	var pv := _player_vehicle()
	if pv != null:
		if _camera_rig != null and _camera_rig.has_method("bind_vehicle"):
			_camera_rig.call("bind_vehicle", pv)
		_hud.bind_systems(pv, _camera_rig as VehicleCameraRig, null, self)
		_hud.apply_graphics_quality(SettingsManager.graphics_tier)
		# IMPORTANT: bind_systems() runs SettingsManager.apply_to_systems(), which
		# writes the player's own camera distance/FOV/smoothing into the rig. The
		# per-map profile therefore has to be applied AFTER it, or it is silently
		# overwritten (measured: the rig came back at the saved 5.15 m / 55 deg even
		# though the map values had been set). The profile scales the player's
		# settings rather than replacing them, so their camera slider still works.
		_apply_map_camera_profile()
	# The free-drive pause item "reset vehicle" would teleport the player
	# back to the grid pose mid-race; retire that one item in race mode.
	# Restart (scene reload), settings and back-to-menu stay functional.
	var reset_btn := _hud.find_child("PauseResetButton", true, false) as Button
	if reset_btn != null:
		for conn in reset_btn.pressed.get_connections():
			reset_btn.pressed.disconnect(conn.callable)
		reset_btn.visible = false


## Per-map chase framing (round 3). The free-drive default is tuned for the tight
## city streets; the Rio boulevard is 8.25 m wide and much faster, so the camera
## sits further back, higher and wider, and looks further up the road.
func _apply_map_camera_profile() -> void:
	if _camera_rig == null:
		return
	var dist := clampf(float(_camera_rig.get("follow_distance_m")) * RIO_CAM_DISTANCE_SCALE, 4.2, 12.0)
	_camera_rig.set("follow_distance_m", dist)
	_camera_rig.set("follow_height_m", clampf(float(_camera_rig.get("follow_height_m")) + RIO_CAM_HEIGHT_ADD, 1.2, 5.0))
	_camera_rig.set("look_target_height_m", RIO_CAM_LOOK_HEIGHT)
	_camera_rig.set("base_fov_deg", maxf(float(_camera_rig.get("base_fov_deg")), RIO_CAM_FOV))
	_camera_rig.set("smooth_yaw_rate", minf(float(_camera_rig.get("smooth_yaw_rate")), RIO_CAM_YAW_RATE))
	if _camera_rig.has_method("snap_immediately"):
		_camera_rig.call("snap_immediately")
	print("RioRace: map camera profile -> distance=%.2f height=%.2f look=%.2f fov=%.1f yaw_rate=%.1f" % [
		float(_camera_rig.get("follow_distance_m")), float(_camera_rig.get("follow_height_m")),
		float(_camera_rig.get("look_target_height_m")), float(_camera_rig.get("base_fov_deg")),
		float(_camera_rig.get("smooth_yaw_rate"))])


func _player_catalog() -> int:
	if player_catalog_override >= 0:
		return posmod(player_catalog_override, VehicleCatalog.get_count())
	return SettingsManager.selected_vehicle_index


func _spawn_field() -> void:
	racers.clear()
	var player_cat := _player_catalog()
	var player_cfg := SettingsManager.get_vehicle_customization(player_cat)
	var player_paint := int(player_cfg.get("paint_index", 0))
	var paint_count := maxi(VehicleCustomization.PAINT_PRESETS.size(), 1)
	var used_paints := {player_paint: true}
	var rival_cats: Array[int] = []
	for i in range(VehicleCatalog.get_count()):
		if i != player_cat:
			rival_cats.append(i)
	var order: Array[int] = rival_cats.duplicate()
	order.append(player_cat)
	for slot in range(order.size()):
		var cat := order[slot]
		var is_player := cat == player_cat
		var cfg := SettingsManager.get_vehicle_customization(cat)
		if not is_player:
			var chosen := (5 + slot * 4) % paint_count
			while used_paints.has(chosen):
				chosen = (chosen + 1) % paint_count
			used_paints[chosen] = true
			cfg["paint_index"] = chosen
		var entry := VehicleCatalog.get_entry(cat)
		var car_packed := load(str(entry["vehicle_scene"])) as PackedScene
		if car_packed == null:
			push_error("RioRace: cannot load vehicle scene " + str(entry["vehicle_scene"]))
			continue
		var car := car_packed.instantiate() as SaipaVehicleController
		if car == null:
			push_error("RioRace: vehicle scene is not a SaipaVehicleController")
			continue
		car.name = "Racer_%d_%s" % [slot, str(entry["id"])]
		add_child(car)
		VehicleCustomization.apply_to_vehicle_controller(car, cat, cfg, true)
		car.set_graphics_quality_tier(SettingsManager.graphics_tier)
		car.auto_recover_rollover = false
		# Round 3 (owner report: "the six AI cars are badly configured — delete
		# them and bring back the cars that were already in the game"): the AI
		# rivals now drive the SAME catalog vehicles as the player. The six
		# supplied GLB variants, their attach layer and their assets are gone
		# (removed from the 0.3.5 source), so every car on the grid is an in-game car
		# with its own physics rig, its own animation and the collision hull that
		# was measured from its own shell.
		# Rivals are told apart by paint, not by a different model: the paint
		# rotation above already gives each AI slot a unique preset.
		var driver: AiRaceDriver = null
		if is_player:
			_player_slot = racers.size()
			car.read_desktop_input = not test_mode
			if test_mode:
				driver = _make_driver(slot, 0.0, 0.98)
			else:
				var audio := EngineAudio.new()
				audio.name = "EngineAudio"
				car.add_child(audio)
				audio.configure(car, cat)
		else:
			car.read_desktop_input = false
			var rival_i := slot
			driver = _make_driver(slot, _LANES[rival_i % _LANES.size()], _SKILLS[rival_i % _SKILLS.size()])
		var row := slot / 2
		var lat := -1.85 if slot % 2 == 0 else 1.85
		# Round 3 (owner report: "the start point is wrong — the big billboard is
		# the start, start from there"): the grid used to sit 65 m up the road
		# from the start/finish gantry, so the race began on a bend with the
		# banner out of sight. The field now lines up immediately behind the
		# START/FINISH billboard: front row 8 m behind the line, rows 9.5 m
		# apart, so every car crosses the banner within the first second.
		var slot_progress := _start_progress - GRID_FIRST_ROW_BACK_M - float(row) * GRID_ROW_PITCH_M
		racers.append({
			"vehicle": car,
			"driver": driver,
			"catalog_index": cat,
			"slot": slot,
			"slot_progress": slot_progress,
			"slot_lateral": lat,
			"is_player": is_player,
			"name_fa": str(entry["name_fa"]),
			"progress": slot_progress,
			"last_progress": slot_progress,
			"lateral": lat,
			"speed": 0.0,
			# -1 = line not crossed yet; each crossing of the START/FINISH banner adds 1.
			"max_lap_index": -1,
			"lap_start": 0.0,
			"best_lap": 0.0,
			"finished": false,
			"finish_clock": 0.0,
			"rank": slot + 1,
			"recoveries": 0,
		})
		# Round 4 (owner report: "the cars sit higher than the road"): the grid pose
		# used to be the centreline + 0.65 m "clearance", so every car hovered ~0.62 m
		# over the asphalt and dropped during the countdown. The pose is now raycast
		# onto the road under the car and the body starts at its resting ride height.
		var grid_pose := RioTrackData.grounded_pose(get_world_3d(), slot_progress, lat, [car])
		car.set_spawn_transform(grid_pose)
		car.reset_vehicle(grid_pose)


func _make_driver(slot: int, lane: float, skill: float) -> AiRaceDriver:
	var d := AiRaceDriver.new()
	d.name = "AiDriver_%d" % slot
	d.base_lane = lane
	d.speed_scale = skill
	add_child(d)
	return d


func _player_vehicle() -> SaipaVehicleController:
	if _player_slot >= 0 and _player_slot < racers.size():
		return racers[_player_slot]["vehicle"] as SaipaVehicleController
	return null


func get_racers_snapshot() -> Array:
	var out: Array = []
	for r in racers:
		out.append({"vehicle": r["vehicle"], "is_player": bool(r["is_player"]), "progress": float(r["progress"]), "lateral": float(r["lateral"]), "speed": float(r["speed"]), "finished": bool(r["finished"])})
	return out


func reset_race() -> void:
	race_clock = 0.0
	phase = Phase.GRID
	_grid_timer = 0.9
	_countdown_left = 0.0
	_results_shown = false
	if _results_panel != null:
		_results_panel.visible = false
	for r in racers:
		var car := r["vehicle"] as SaipaVehicleController
		var pose := RioTrackData.grounded_pose(get_world_3d(), float(r["slot_progress"]), float(r["slot_lateral"]), [car])
		car.set_spawn_transform(pose)
		car.reset_vehicle(pose)
		r["progress"] = float(r["slot_progress"])
		r["last_progress"] = float(r["slot_progress"])
		r["lateral"] = float(r["slot_lateral"])
		r["speed"] = 0.0
		r["max_lap_index"] = -1
		r["lap_start"] = 0.0
		r["best_lap"] = 0.0
		r["finished"] = false
		r["finish_clock"] = 0.0
		r["recoveries"] = 0
		var d := r["driver"] as AiRaceDriver
		if d != null:
			d.reset_driver_state(true)
		if bool(r["is_player"]) and not test_mode:
			car.read_desktop_input = false
			car.set_control_inputs(0.0, 0.0, 0.0, true)


func _physics_process(delta: float) -> void:
	if not built or racers.is_empty() or get_tree().paused:
		return
	var length := RioTrackData.track_length()
	# Phase timers.
	if phase == Phase.GRID:
		_grid_timer -= delta
		if _grid_timer <= 0.0:
			phase = Phase.COUNTDOWN
			_countdown_left = 2.7
	elif phase == Phase.COUNTDOWN:
		_countdown_left -= delta
		if _countdown_left <= 0.0:
			phase = Phase.RACING
			race_clock = 0.0
			var pv := _player_vehicle()
			if pv != null and not test_mode:
				pv.read_desktop_input = true
				pv.clear_external_inputs()
	elif phase == Phase.RACING:
		race_clock += delta

	# Progress/lateral from the surveyed centreline (hinted, seam-safe).
	for r in racers:
		var car := r["vehicle"] as SaipaVehicleController
		var near := RioTrackData.nearest_on_track(car.global_position, float(r["progress"]))
		r["progress"] = float(near["progress"])
		r["lateral"] = float(near["lateral"])
		r["speed"] = Vector3(car.linear_velocity.x, 0.0, car.linear_velocity.z).length()

	# Lap timing at the START/FINISH banner (arc length _start_progress).
	# A lap ends only when the car crosses the banner forward, so the seam at
	# arc length 0 no longer ends a lap ~340 m past the banner. The first
	# crossing (right after the grid) starts lap 1 and starts its clock;
	# reverse moves across the line cannot recount because only forward
	# crossings of the pre-computed line trigger the count.
	if phase == Phase.RACING:
		for r in racers:
			_advance_laps(r, float(r["progress"]))

	# Drivers.
	var snapshot := get_racers_snapshot()
	for idx in range(racers.size()):
		var r := racers[idx]
		var d := r["driver"] as AiRaceDriver
		if d == null:
			continue
		var others: Array = []
		for j in range(snapshot.size()):
			if j != idx:
				others.append(snapshot[j])
		d.update_driver(delta, r["vehicle"], others, phase, float(r["progress"]), float(r["lateral"]), bool(r["finished"]))
		r["recoveries"] = d.recovery_count
	# Human player is held on the grid during countdown. The free-drive
	# HUD polls touch pads into vehicle.touch_* every idle frame; this
	# parent physics callback runs after that poll and before the cars
	# integrate, so the hold wins over pedals/wheel until the green.
	if phase == Phase.GRID or phase == Phase.COUNTDOWN:
		var pv2 := _player_vehicle()
		if pv2 != null and not test_mode:
			pv2.read_desktop_input = false
			pv2.set_control_inputs(0.0, 0.0, 0.0, true)

	_update_ranking()
	if phase == Phase.RACING:
		if test_mode:
			if all_finished():
				phase = Phase.RESULTS
		elif _player_slot >= 0 and bool(racers[_player_slot]["finished"]) and not _results_shown:
			_show_results()


## Counts one lap each time the car crosses the START/FINISH banner forward.
## `cur` is the wrapped centreline progress (0..track_length).
func _advance_laps(r: Dictionary, cur: float) -> void:
	var line := _start_progress
	var prev := float(r["last_progress"])
	if prev < line and cur >= line and cur - prev < 40.0:
		var li := int(r["max_lap_index"]) + 1
		if int(r["max_lap_index"]) >= 0:
			var lap_time := race_clock - float(r["lap_start"])
			if lap_time > 1.0:
				if float(r["best_lap"]) <= 0.0 or lap_time < float(r["best_lap"]):
					r["best_lap"] = lap_time
			r["lap_start"] = race_clock
		if li >= TOTAL_LAPS and not bool(r["finished"]):
			r["finished"] = true
			r["finish_clock"] = race_clock
		r["max_lap_index"] = li
	r["last_progress"] = cur


func _rank_less(a: Dictionary, b: Dictionary) -> bool:
	var af := bool(a["finished"])
	var bf := bool(b["finished"])
	if af != bf:
		return af
	if af and bf:
		if absf(float(a["finish_clock"]) - float(b["finish_clock"])) > 0.0001:
			return float(a["finish_clock"]) < float(b["finish_clock"])
	else:
		if absf(float(a["progress"]) - float(b["progress"])) > 0.0001:
			return float(a["progress"]) > float(b["progress"])
	return int(a["slot"]) < int(b["slot"])


func _update_ranking() -> void:
	var order: Array[int] = []
	for i in range(racers.size()):
		order.append(i)
	order.sort_custom(func(a: int, b: int) -> bool: return _rank_less(racers[a], racers[b]))
	for pos in range(order.size()):
		racers[order[pos]]["rank"] = pos + 1


func all_finished() -> bool:
	if racers.is_empty():
		return false
	for r in racers:
		if not bool(r["finished"]):
			return false
	return true


func get_results() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for r in racers:
		out.append(r.duplicate())
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return _rank_less(a, b))
	var rows: Array[Dictionary] = []
	for i in range(out.size()):
		var r := out[i]
		var d := r["driver"] as AiRaceDriver
		rows.append({
			"rank": i + 1,
			"catalog_index": int(r["catalog_index"]),
			"name_fa": str(r["name_fa"]),
			"is_player": bool(r["is_player"]),
			"finished": bool(r["finished"]),
			"finish_clock": float(r["finish_clock"]),
			"best_lap": float(r["best_lap"]),
			"progress": float(r["progress"]),
			"recoveries": int(r["recoveries"]) if d == null else d.recovery_count,
			"slot": int(r["slot"]),
		})
	return rows


func debug_force_finish_all() -> void:
	# Dev-capture helper only: marks a plausible finished order for the card.
	var order := get_results()
	for i in range(order.size()):
		var slot: int = int(order[i]["slot"])
		for r in racers:
			if int(r["slot"]) == slot:
				r["finished"] = true
				r["finish_clock"] = 75.0 + float(i) * 2.5
				if float(r["best_lap"]) <= 0.0:
					r["best_lap"] = 24.0 + float(i)
	phase = Phase.RESULTS
	_update_ranking()
	_show_results()


func debug_jump_to_countdown() -> void:
	phase = Phase.COUNTDOWN
	_countdown_left = 1.35


func _process(_delta: float) -> void:
	if not built:
		return
	_refresh_hud()
	if _minimap != null:
		_minimap.queue_redraw()
	if debug_enabled and _debug_lines != null:
		_rebuild_debug_lines()


func _current_lap(r: Dictionary) -> int:
	return clampi(int(r["max_lap_index"]) + 1, 1, TOTAL_LAPS)


func _refresh_hud() -> void:
	if _hud_layer != null:
		_hud_layer.visible = _hud == null or not _hud.is_game_paused
	var lines: Array[String] = []
	var order: Array[int] = []
	for i in range(racers.size()):
		order.append(i)
	order.sort_custom(func(a: int, b: int) -> bool: return _rank_less(racers[a], racers[b]))
	for idx in order:
		var r := racers[idx]
		var mark := "شما" if bool(r["is_player"]) else ""
		lines.append("%s. %s · دور %s %s" % [fa_digits(str(int(r["rank"]))), str(r["name_fa"]), fa_digits(str(_current_lap(r))), mark])
	if _standings_label != null:
		_standings_label.text = "\n".join(lines)
	if phase == Phase.COUNTDOWN:
		var step := clampi(int(ceil(_countdown_left / 0.9)), 1, 3)
		_countdown_label.text = fa_digits(str(step))
		_countdown_label.visible = true
		_state_label.text = "آماده..."
		_state_label.visible = true
	elif phase == Phase.GRID:
		_countdown_label.visible = false
		_state_label.text = "در انتظار شروع..."
		_state_label.visible = true
	elif phase == Phase.RACING and race_clock < 0.9:
		_countdown_label.text = "برو!"
		_countdown_label.visible = true
		_state_label.visible = false
	else:
		_countdown_label.visible = false
		_state_label.visible = false


func _show_results() -> void:
	_results_shown = true
	if _results_panel == null:
		return
	var rows := get_results()
	var lines: Array[String] = ["نتایج نهایی مسابقه", ""]
	for r in rows:
		var suffix := fmt_time(float(r["finish_clock"])) if bool(r["finished"]) else "دور %s از %s" % [fa_digits(str(TOTAL_LAPS)), fa_digits(str(TOTAL_LAPS))]
		lines.append("%s. %s — %s · بهترین دور %s" % [fa_digits(str(int(r["rank"]))), str(r["name_fa"]), suffix, fmt_time(float(r["best_lap"]))])
	_results_rows.text = "\n".join(lines)
	_results_panel.visible = true


func _build_debug_lines() -> void:
	_debug_lines = MeshInstance3D.new()
	_debug_lines.name = "RaceDebugLines"
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_debug_material = mat
	_debug_lines.material_override = mat
	_debug_lines.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_debug_lines)


func _rebuild_debug_lines() -> void:
	var verts := PackedVector3Array()
	var colors := PackedColorArray()
	var pts := RioTrackData.dense_points()
	var rights := RioTrackData.dense_rights()
	var n := pts.size()
	_line(verts, colors, pts, rights, 0.0, 0.7, Color(1, 1, 1))
	_line(verts, colors, pts, rights, -RioTrackData.LANE_LIMIT, 0.7, Color(0.3, 0.9, 1))
	_line(verts, colors, pts, rights, RioTrackData.LANE_LIMIT, 0.7, Color(0.3, 0.9, 1))
	_line(verts, colors, pts, rights, -RioTrackData.WALL_OFFSET, 1.6, Color(1, 0.6, 0.2))
	_line(verts, colors, pts, rights, RioTrackData.WALL_OFFSET, 1.6, Color(1, 0.6, 0.2))
	for r in racers:
		var d := r["driver"] as AiRaceDriver
		var car := r["vehicle"] as SaipaVehicleController
		if d == null or car == null:
			continue
		var a := car.global_position + Vector3.UP * 1.2
		var b := d.lookahead_point + Vector3.UP * 0.4
		verts.append_array(PackedVector3Array([a, b]))
		colors.append(Color(1, 0.9, 0.2))
		colors.append(Color(1, 0.9, 0.2))
		var fwd := car.global_transform.basis.z.normalized()
		verts.append_array(PackedVector3Array([a, a + fwd * 6.0]))
		colors.append(Color(0.3, 1, 0.3))
		colors.append(Color(0.3, 1, 0.3))
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_COLOR] = colors
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_LINES, arrays)
	_debug_lines.mesh = mesh


func _line(verts: PackedVector3Array, colors: PackedColorArray, pts: PackedVector3Array, rights: Array, offset: float, height: float, color: Color) -> void:
	var n := pts.size()
	for i in range(n):
		var a: Vector3 = pts[i] + (rights[i] as Vector3) * offset
		var b: Vector3 = pts[(i + 1) % n] + (rights[(i + 1) % n] as Vector3) * offset
		a.y = height
		b.y = height
		verts.append_array(PackedVector3Array([a, b]))
		colors.append(color)
		colors.append(color)


func _hud_label(text: String, size_px: int, color: Color = Color(1, 1, 1)) -> Label:
	var l := UiTheme.label(text, "TitleLabel")
	l.add_theme_font_size_override("font_size", size_px)
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _panel_with(child: Control, bg: Color = Color(0.05, 0.05, 0.07, 0.72)) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UiTheme.box(bg, UiTheme.RADIUS_MD, Color(1, 1, 1, 0.18), 1, Vector4(12, 8, 12, 8)))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_left", 6)
	m.add_theme_constant_override("margin_right", 6)
	m.add_theme_constant_override("margin_top", 4)
	m.add_theme_constant_override("margin_bottom", 4)
	m.add_child(child)
	p.add_child(m)
	return p


func _build_hud() -> void:
	# Additive race layer ABOVE the free-drive VehicleHud (touch pads,
	# gauge cluster and top bar keep their zones; the pause drawer is
	# covered only by the finish results card).
	var layer := CanvasLayer.new()
	layer.name = "RaceHud"
	layer.layer = 2
	_hud_layer = layer
	add_child(layer)
	# Standings panel and the position/lap chip are both removed at owner
	# request; the top-left corner stays clear.
	# Minimap: top-right below the top bar, shrunk on short viewports so
	# it never reaches the pedal column.
	_minimap = RaceMinimap.new()
	_minimap.name = "RaceMinimap"
	_map_panel = _panel_with(_minimap)
	_map_panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_map_panel.offset_right = -14
	layer.add_child(_map_panel)
	_minimap.bind(self)
	_layout_additions()
	get_tree().root.size_changed.connect(_layout_additions)
	# Countdown centre.
	_countdown_label = _hud_label("", 110, Color(1, 0.8, 0.25))
	_countdown_label.set_anchors_preset(Control.PRESET_CENTER)
	_countdown_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_countdown_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_countdown_label.offset_left = -160
	_countdown_label.offset_right = 160
	_countdown_label.offset_top = -90
	_countdown_label.offset_bottom = 90
	_countdown_label.visible = false
	layer.add_child(_countdown_label)
	# Phase hint just above the gauge cluster.
	_state_label = _hud_label("", 24)
	_state_label.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_state_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_state_label.offset_left = -220
	_state_label.offset_right = 220
	_state_label.offset_top = -238
	_state_label.offset_bottom = -196
	layer.add_child(_state_label)
	_build_results(layer)


func _layout_additions() -> void:
	if _map_panel == null:
		return
	var vh := get_viewport().get_visible_rect().size.y
	var side := clampf(vh * 0.34, 132.0, 210.0)
	_map_panel.offset_left = -14.0 - side
	_map_panel.offset_top = 72.0
	_map_panel.offset_right = -14.0
	_map_panel.offset_bottom = 72.0 + side


func _build_results(layer: CanvasLayer) -> void:
	_results_panel = PanelContainer.new()
	_results_panel.name = "RaceResultsPanel"
	_results_panel.set_anchors_preset(Control.PRESET_CENTER)
	_results_panel.offset_left = -330
	_results_panel.offset_right = 330
	_results_panel.offset_top = -225
	_results_panel.offset_bottom = 225
	_results_panel.add_theme_stylebox_override("panel", UiTheme.box(Color(UiTheme.COLOR_SURFACE, 0.97), UiTheme.RADIUS_XL, Color(UiTheme.COLOR_OUTLINE, 0.4), 1, Vector4(26, 22, 26, 20)))
	_results_panel.visible = false
	layer.add_child(_results_panel)
	var v := VBoxContainer.new()
	v.layout_direction = Control.LAYOUT_DIRECTION_RTL
	v.add_theme_constant_override("separation", 14)
	_results_panel.add_child(v)
	var title := _hud_label("نتایج مسابقه", 30, Color(1, 0.85, 0.4))
	v.add_child(title)
	_results_rows = _hud_label("", 19)
	v.add_child(_results_rows)
	var buttons := HBoxContainer.new()
	buttons.layout_direction = Control.LAYOUT_DIRECTION_RTL
	buttons.add_theme_constant_override("separation", 10)
	v.add_child(buttons)
	var again := UiTheme.make_button("مسابقه مجدد", "RaceAgainButton", true, Vector2(190, 56), "primary", "play")
	again.pressed.connect(func() -> void: reset_race())
	buttons.add_child(again)
	var back := UiTheme.make_button("بازگشت", "RaceBackButton", false, Vector2(160, 56), "secondary", "back")
	back.pressed.connect(func() -> void: SceneTransitionLayer.go(get_tree(), MENU_SCENE, "بازگشت به منوی اصلی"))
	buttons.add_child(back)

## Start/finish line of the ACTIVE map.
##
## The package already ships the start/finish gantry (`Render/Checkpoint_Gate`)
## and the matching gate volume (`TRG_StartFinish`, arc length 1093.37 m), so the
## race simply adopts that arc length instead of re-detecting a banner and
## re-building one on top of the map (the retired code path did that because the
## old diorama's banner sat below the synthetic ribbon).
var _start_progress := 0.0

func _place_start_line(track: Node3D) -> void:
	_start_progress = RioTrackData.wrap_progress(RioTrackData.START_PROGRESS)
	# Round 3 fix: the lookups used to ask for "Render/Checkpoint_Gate" and
	# "RioTrackTriggers/TRG_StartFinish", but the package nests everything under
	# "Rio_Track/". Both lookups silently returned null, so the start gantry was
	# never addressed and its banner was never relabelled. Search by name instead
	# of by a hand-written path, and fall back to the whole tree.
	var gate := track.get_node_or_null("Rio_Track/Render/Checkpoint_Gate") as MeshInstance3D
	if gate == null:
		gate = track.find_child("Checkpoint_Gate", true, false) as MeshInstance3D
	if gate != null:
		gate.visible = true
		_relabel_gate_as_start(gate)
	var gate_area := track.get_node_or_null("Rio_Track/Triggers/TRG_StartFinish")
	if gate_area == null:
		gate_area = track.find_child("TRG_StartFinish", true, false)
	if gate_area != null:
		gate_area.set_meta("start_progress", _start_progress)
	print("RioRace: start/finish at package arc length ", _start_progress, " m (gate node: ", gate != null, ")")


## The package ships the start/finish gantry with a "CHECKPOINT" banner, which is
## exactly what made the start point read as "some banner up the road". The gantry
## is the start/finish line (its trigger TRG_StartFinish is at the same arc
## length), so it now says so: the same weathered yellow panel, redrawn as
## START / FINISH in Latin and Persian. The package asset itself is untouched —
## only the material of this one mesh is overridden at runtime.
const START_BANNER_TEXTURE := "res://assets/race/rio_package/k2_start_finish_banner.png"

func _relabel_gate_as_start(gate: MeshInstance3D) -> void:
	if gate == null or gate.mesh == null:
		return
	if not ResourceLoader.exists(START_BANNER_TEXTURE):
		push_warning("RioRace: start banner texture missing, keeping package banner")
		return
	var tex := load(START_BANNER_TEXTURE) as Texture2D
	if tex == null:
		return
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = tex
	mat.roughness = 0.82
	mat.metallic = 0.0
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
	for i in range(gate.mesh.get_surface_count()):
		gate.set_surface_override_material(i, mat)
	print("RioRace: start/finish gantry relabelled START / FINISH (", gate.mesh.get_surface_count(), " surfaces)")
