class_name LoadingScene
extends Control

## Dedicated scene-transition loading scene (`res://scenes/ui/loading_scene.tscn`).
##
## Entered IMMEDIATELY when the player triggers any scene change (Start Game, LAN Lobby,
## Enter Track, Return to Showroom). Because this scene is ultra-lightweight, the previous
## heavy scene is freed right away and the loading screen appears BEFORE the target scene
## starts loading — never after.
##
## The target scene (plus optional companion resources such as the selected vehicle scene)
## is loaded asynchronously via `ResourceLoader.load_threaded_request()`, driving the
## vermilion progress rule from real background loading progress before swapping smoothly
## via `change_scene_to_packed()`.

const PLATE_DIR := "res://assets/ui/loading/"
const LOGO_PATH := "res://assets/ui/loading/logo/kilometer_logotype_white.png"
const MIN_DISPLAY_SECONDS := 0.85
const INITIAL_PROGRESS := 0.08
const LOAD_MAX_PROGRESS := 0.92
const PROGRESS_SMOOTH_SPEED := 5.5
const FALLBACK_MENU := "res://scenes/ui/main_menu.tscn"

var _plate: TextureRect
var _scrim: TextureRect
var _logo: TextureRect
var _rule_bg: ColorRect
var _rule: ColorRect

var _target_path := ""
var _stage := "intro"
var _vehicle_id := ""
var _preload_paths: Array[String] = []
var _preload_cache: Array[Resource] = []

var _started_at := 0.0
var _display_progress := 0.0
var _target_progress := INITIAL_PROGRESS
var _loading_started := false
var _finishing := false
var _frames_waited := 0


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	process_mode = Node.PROCESS_MODE_ALWAYS
	_read_request()
	_build_ui()
	_started_at = Time.get_ticks_msec() / 1000.0
	_display_progress = INITIAL_PROGRESS
	_target_progress = INITIAL_PROGRESS
	_apply_progress()


func _read_request() -> void:
	var st := get_node_or_null("/root/SceneTransition")
	if st != null and st.has_method("get_active_request"):
		var req: Dictionary = st.call("get_active_request")
		_target_path = str(req.get("path", ""))
		_stage = str(req.get("stage", "intro"))
		_vehicle_id = str(req.get("vehicle_id", ""))
		var preloads = req.get("preloads", [])
		if preloads is Array:
			for p in preloads:
				var sp := str(p)
				if sp != "" and sp != _target_path and ResourceLoader.exists(sp):
					_preload_paths.append(sp)
	if _target_path == "":
		_target_path = FALLBACK_MENU


func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.name = "Stage"
	bg.color = UiTheme.COLOR_BG
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)

	_plate = TextureRect.new()
	_plate.name = "HeroPlate"
	_plate.texture = _resolve_plate(_stage, _vehicle_id)
	_plate.visible = _plate.texture != null
	_plate.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_plate.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_plate.set_anchors_preset(Control.PRESET_FULL_RECT)
	_plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_plate)

	_scrim = TextureRect.new()
	_scrim.name = "BottomScrim"
	_scrim.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_scrim.stretch_mode = TextureRect.STRETCH_SCALE
	_scrim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var g := Gradient.new()
	# Top veil keeps the white logotype legible even over a white car roof;
	# bottom veil anchors the progress rule.
	g.set_color(0, Color(UiTheme.COLOR_BG, 0.58))
	g.set_color(1, Color(UiTheme.COLOR_BG, 0.94))
	g.add_point(0.24, Color(UiTheme.COLOR_BG, 0.0))
	g.add_point(0.55, Color(UiTheme.COLOR_BG, 0.0))
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.width = 16
	gt.height = 256
	gt.fill_from = Vector2(0.5, 0.0)
	gt.fill_to = Vector2(0.5, 1.0)
	_scrim.texture = gt
	add_child(_scrim)

	_logo = TextureRect.new()
	_logo.name = "Logotype"
	_logo.texture = _load_tex(LOGO_PATH)
	_logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_logo)

	_rule_bg = ColorRect.new()
	_rule_bg.name = "ProgressTrack"
	_rule_bg.color = Color(UiTheme.COLOR_OUTLINE, 0.45)
	_rule_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_rule_bg)

	_rule = ColorRect.new()
	_rule.name = "ProgressRule"
	_rule.color = UiTheme.COLOR_PRIMARY
	_rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_rule)

	get_viewport().size_changed.connect(_layout)
	_layout()


func _layout() -> void:
	var vs := get_viewport().get_visible_rect().size
	if vs.x <= 1.0 or vs.y <= 1.0:
		return
	var wide := vs.x >= vs.y
	var logo_h := clampf(minf(vs.x, vs.y) * (0.062 if wide else 0.085), 22.0, 150.0)
	var margin := clampf(vs.x * 0.055, 18.0, 110.0)
	var logo_w := logo_h * 7.4
	var top := clampf(vs.y * 0.075, 24.0, 150.0)

	_logo.size = Vector2(logo_w, logo_h)
	_logo.position = Vector2((vs.x - logo_w) * 0.5, top)

	var rule_y := vs.y - clampf(vs.y * 0.075, 26.0, 90.0)
	var thick := clampf(vs.y * 0.0038, 2.0, 5.0)
	var track_w := maxf(1.0, vs.x - margin * 2.0)
	_rule_bg.position = Vector2(margin, rule_y)
	_rule_bg.size = Vector2(track_w, thick)
	_rule.position = Vector2(margin, rule_y)
	_rule.size = Vector2(track_w * clampf(_display_progress, 0.0, 1.0), thick)

	# Keep orientation-matched plate if viewport rotates during load
	var next_plate := _resolve_plate(_stage, _vehicle_id)
	if next_plate != null and _plate.texture != next_plate:
		_plate.texture = next_plate
		_plate.visible = true


func _apply_progress() -> void:
	if _rule == null or _rule_bg == null:
		return
	_rule.size.x = _rule_bg.size.x * clampf(_display_progress, 0.0, 1.0)


func _load_tex(path: String) -> Texture2D:
	if ResourceLoader.exists(path):
		return load(path) as Texture2D
	return null


func _resolve_plate(kind: String, vehicle_id: String) -> Texture2D:
	var vs := get_viewport().get_visible_rect().size
	var portrait := vs.y > vs.x
	if portrait and vehicle_id != "":
		var tp := _load_tex(PLATE_DIR + "plate_" + vehicle_id + "_portrait.png")
		if tp != null:
			return tp
	if portrait and kind != "map":
		var ti := _load_tex(PLATE_DIR + "plate_intro_portrait.png")
		if ti != null:
			return ti
	if vehicle_id != "":
		var t := _load_tex(PLATE_DIR + "plate_" + vehicle_id + ".png")
		if t != null:
			return t
	if kind == "map":
		var tm := _load_tex(PLATE_DIR + "plate_map.png")
		if tm != null:
			return tm
	return _load_tex(PLATE_DIR + "plate_intro.png")


func _start_threaded_load() -> void:
	_loading_started = true
	if not ResourceLoader.exists(_target_path):
		push_error("LoadingScene: target scene does not exist: %s" % _target_path)
		_fail_and_recover()
		return
	var err := ResourceLoader.load_threaded_request(_target_path, "PackedScene", true)
	if err != OK:
		push_error("LoadingScene: threaded request failed for %s (%d)" % [_target_path, err])
		_fail_and_recover()
		return
	for p in _preload_paths:
		ResourceLoader.load_threaded_request(p, "", true)


func _process(delta: float) -> void:
	if _finishing:
		_display_progress = move_toward(_display_progress, 1.0, delta * 3.5)
		_apply_progress()
		return

	# Let the Loading Scene render at least 2 frames before starting background I/O
	if not _loading_started:
		_frames_waited += 1
		if _frames_waited >= 2:
			_start_threaded_load()
		return

	var total_items := 1 + _preload_paths.size()
	var sum_progress := 0.0
	var all_loaded := true

	var main_prog: Array = []
	var main_status := ResourceLoader.load_threaded_get_status(_target_path, main_prog)
	if main_status == ResourceLoader.THREAD_LOAD_FAILED or main_status == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
		push_error("LoadingScene: failed loading %s (status=%d)" % [_target_path, main_status])
		_fail_and_recover()
		return
	elif main_status == ResourceLoader.THREAD_LOAD_LOADED:
		sum_progress += 1.0
	else:
		all_loaded = false
		if not main_prog.is_empty():
			sum_progress += clampf(float(main_prog[0]), 0.0, 1.0)

	for p in _preload_paths:
		var p_prog: Array = []
		var st_p := ResourceLoader.load_threaded_get_status(p, p_prog)
		if st_p == ResourceLoader.THREAD_LOAD_LOADED:
			sum_progress += 1.0
		elif st_p == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			all_loaded = false
			if not p_prog.is_empty():
				sum_progress += clampf(float(p_prog[0]), 0.0, 1.0)
		else:
			# Non-fatal companion preload failure: ignore and proceed with main scene.
			sum_progress += 1.0

	var frac := sum_progress / float(maxi(1, total_items))
	var elapsed := Time.get_ticks_msec() / 1000.0 - _started_at
	var min_frac := clampf(elapsed / maxf(0.1, MIN_DISPLAY_SECONDS), 0.0, 1.0)

	if all_loaded:
		_target_progress = lerpf(LOAD_MAX_PROGRESS, 1.0, min_frac)
	else:
		_target_progress = maxf(_target_progress, lerpf(INITIAL_PROGRESS, LOAD_MAX_PROGRESS, frac))

	if SettingsManager.reduce_motion:
		_display_progress = _target_progress
	else:
		_display_progress = lerpf(_display_progress, _target_progress, clampf(delta * PROGRESS_SMOOTH_SPEED, 0.05, 1.0))
	_apply_progress()

	if all_loaded and elapsed >= MIN_DISPLAY_SECONDS and _display_progress >= 0.96:
		_complete_transition()


func _complete_transition() -> void:
	_finishing = true
	_display_progress = 1.0
	_apply_progress()

	# Retain preloaded companion resources through scene switch so spawn_vehicle() hits cache
	_preload_cache.clear()
	for p in _preload_paths:
		if ResourceLoader.load_threaded_get_status(p) == ResourceLoader.THREAD_LOAD_LOADED:
			var r := ResourceLoader.load_threaded_get(p)
			if r != null:
				_preload_cache.append(r)

	var packed := ResourceLoader.load_threaded_get(_target_path) as PackedScene
	if packed == null:
		push_error("LoadingScene: loaded resource is not a PackedScene: %s" % _target_path)
		_fail_and_recover()
		return

	var st := get_node_or_null("/root/SceneTransition")
	if st != null and st.has_method("keep_preload_cache"):
		st.call("keep_preload_cache", _preload_cache)

	var err := get_tree().change_scene_to_packed(packed)
	if err != OK:
		push_error("LoadingScene: change_scene_to_packed failed for %s (%d)" % [_target_path, err])
		_fail_and_recover()
		return

	if st != null and st.has_method("notify_scene_loaded"):
		st.call_deferred("notify_scene_loaded")


func _fail_and_recover() -> void:
	_finishing = true
	var st := get_node_or_null("/root/SceneTransition")
	if st != null and st.has_method("notify_scene_failed"):
		st.call_deferred("notify_scene_failed")
	if _target_path != FALLBACK_MENU and ResourceLoader.exists(FALLBACK_MENU):
		get_tree().change_scene_to_file(FALLBACK_MENU)
