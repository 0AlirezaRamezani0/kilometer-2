class_name SceneTransitionLayer
extends CanvasLayer

## Autoload «SceneTransition»: coordinates every scene change in Kilometer 2.
##
## Flow (v0.3.2):
##   1. Caller invokes `SceneTransitionLayer.go(get_tree(), target_path, caption)`.
##   2. `SceneTransition` stores the target request and IMMEDIATELY switches to the
##      dedicated lightweight scene `res://scenes/ui/loading_scene.tscn`.
##   3. The old heavy scene is freed right away and the full-screen KILOMETER loading
##      screen (studio vehicle / map / intro plate + logotype + vermilion progress bar)
##      is presented BEFORE any bytes of the target scene are loaded.
##   4. `LoadingScene` loads the target scene (and companion vehicle scene when entering
##      the track) asynchronously via `ResourceLoader.load_threaded_request()`, updating
##      the progress bar from real load progress, then swaps cleanly via
##      `change_scene_to_packed()` and calls `race_ready()` on the new scene if present.
##
## Also preserves `_ensure_loader()` (the standalone `LoadingScreen` overlay module) for
## backwards compatibility with existing tools and automated tests.

signal loading_finished

const LOADER_SCENE := "res://scenes/ui/loading_screen.tscn"
const LOADING_SCENE_PATH := "res://scenes/ui/loading_scene.tscn"

var _loader: LoadingScreen = null
var _busy := false
var _active_request: Dictionary = {}
var _preload_hold: Array[Resource] = []

var _has_pending := false
var _pending_path := ""
var _pending_caption := ""


func _ready() -> void:
	layer = 128
	process_mode = Node.PROCESS_MODE_ALWAYS


func is_busy() -> bool:
	return _busy


func get_active_request() -> Dictionary:
	return _active_request.duplicate(true)


func keep_preload_cache(items: Array[Resource]) -> void:
	_preload_hold = items.duplicate()


## Standalone LoadingScreen overlay helper (retained for tools and tests).
func _ensure_loader() -> LoadingScreen:
	if _loader != null and is_instance_valid(_loader):
		return _loader
	var ps: PackedScene = load(LOADER_SCENE)
	if ps != null:
		var inst := ps.instantiate()
		if inst is LoadingScreen:
			_loader = inst
			add_child(_loader)
	return _loader


## Immediately enters the dedicated LoadingScene, which loads `path` in the background
## and then transitions cleanly into the loaded scene.
func change_scene(path: String, caption: String = "") -> void:
	if _busy:
		# Never drop a state-driven transition (e.g. LAN handshake/disconnect while loading):
		# keep the latest requested target and run it as soon as the current load completes.
		_has_pending = true
		_pending_path = path
		_pending_caption = caption
		return

	_busy = true
	_preload_hold.clear()

	var stage := _stage_for(path, caption)
	var vehicle_id := _vehicle_id_for(path, stage, caption)
	var preloads := _preloads_for(path)
	_active_request = {
		"path": path,
		"caption": caption,
		"stage": stage,
		"vehicle_id": vehicle_id,
		"preloads": preloads,
	}

	var err := get_tree().change_scene_to_file(LOADING_SCENE_PATH)
	if err != OK:
		push_error("SceneTransition: could not enter LoadingScene (%d), falling back to %s" % [err, path])
		_active_request.clear()
		_busy = false
		get_tree().change_scene_to_file(path)
		_flush_pending()


## Called deferred by `LoadingScene` right after `change_scene_to_packed()` succeeds.
func notify_scene_loaded() -> void:
	# Allow one frame for the newly mounted scene's _ready() and first render to settle.
	await get_tree().process_frame
	var current := get_tree().current_scene
	if current != null and is_instance_valid(current) and current.has_method("race_ready"):
		current.call("race_ready")
	_preload_hold.clear()
	_active_request.clear()
	_busy = false
	loading_finished.emit()
	_flush_pending()


## Called deferred by `LoadingScene` if threaded loading fails.
func notify_scene_failed() -> void:
	_preload_hold.clear()
	_active_request.clear()
	_busy = false
	loading_finished.emit()
	_flush_pending()


func _flush_pending() -> void:
	if not _has_pending:
		return
	var next_path := _pending_path
	var next_caption := _pending_caption
	_has_pending = false
	_pending_path = ""
	_pending_caption = ""
	change_scene.call_deferred(next_path, next_caption)


## Which background plate category to use for a destination.
func _stage_for(path: String, caption: String) -> String:
	if path.ends_with("lan_game.tscn"):
		return "map"
	if path.ends_with("main_driving_template.tscn"):
		return "map"
	if caption.contains("پیست") or caption.contains("بارگذاری"):
		return "map"
	return "intro"


## Selects the hero vehicle plate when entering solo drive, the Desert Circuit map plate
## when entering multiplayer race, and the 3-car intro formation for menu/lobby transitions.
func _vehicle_id_for(path: String, stage: String, caption: String) -> String:
	if path.ends_with("lan_game.tscn") or caption.contains("شبکه‌ای"):
		if stage == "map":
			return ""
		return ""
	if path.ends_with("main_driving_template.tscn"):
		var idx := posmod(SettingsManager.selected_vehicle_index, VehicleCatalog.get_count())
		var entry := VehicleCatalog.get_entry(idx)
		return _plate_id(str(entry.get("id", "")))
	return ""


## Preload the selected vehicle scene alongside the driving track so spawn_vehicle() is instant.
func _preloads_for(path: String) -> Array[String]:
	var out: Array[String] = []
	if path.ends_with("main_driving_template.tscn") or path.ends_with("lan_game.tscn"):
		var idx := posmod(SettingsManager.selected_vehicle_index, VehicleCatalog.get_count())
		var entry := VehicleCatalog.get_entry(idx)
		var veh_scene := str(entry.get("vehicle_scene", ""))
		if veh_scene != "" and ResourceLoader.exists(veh_scene):
			out.append(veh_scene)
	return out


func _plate_id(catalog_id: String) -> String:
	match catalog_id:
		"sport_pride":
			return "pride"
		"veh_01_ikco_tara":
			return "tara"
		"veh_02_megan":
			return "megan"
		"veh_03_ikco_dena_plus":
			return "dena_plus"
		"veh_04_ikco_peugeot_pars_tu5":
			return "pars_tu5"
		"veh_05_peugeot_206_sd":
			return "206_sd"
		_:
			return "pride"


## Helper for callers that must also work when the autoload is absent
## (isolated tests): falls back to a direct scene change.
static func go(tree: SceneTree, path: String, caption: String = "") -> void:
	var st := tree.root.get_node_or_null("SceneTransition")
	if st != null and st.has_method("change_scene"):
		st.call("change_scene", path, caption)
	else:
		tree.change_scene_to_file(path)
