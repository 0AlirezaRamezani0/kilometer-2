extends SceneTree

## Catalog cleanup guard: the playable fleet, engine-audio slots, and vehicle scenes
## must remain aligned, with no unreferenced vehicle scene left in the project.

const EXPECTED_IDS: Array[String] = [
	"sport_pride",
	"veh_01_ikco_tara",
	"veh_02_megan",
	"veh_04_ikco_peugeot_pars_tu5",
	"veh_05_peugeot_206_sd",
	"veh_03_ikco_dena_plus",
]

var passed := 0
var failed := 0


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, label: String, detail: String = "") -> void:
	if ok:
		passed += 1
		print("  [PASS] %s %s" % [label, detail])
	else:
		failed += 1
		push_error("  [FAIL] %s %s" % [label, detail])


func _run() -> void:
	_check(VehicleCatalog.get_count() == EXPECTED_IDS.size(), "catalog_has_expected_vehicle_count")
	_check(EngineAudio.STREAM_PATHS.size() == VehicleCatalog.get_count(), "engine_slots_match_catalog")
	_check(EngineAudio.BASE_PITCH.size() == VehicleCatalog.get_count(), "pitch_slots_match_catalog")
	_check(EngineAudio.SUB_GAIN.size() == VehicleCatalog.get_count(), "sub_gain_slots_match_catalog")
	# `export_filter=all_resources` includes even unused assets, so removing only the
	# catalog and scenes is insufficient: guard the retired model and loading art too.
	_check(not DirAccess.dir_exists_absolute(ProjectSettings.globalize_path("res://assets/vehicle/carpack/veh_06_shahin")), "retired_model_directory_removed")
	_check(not FileAccess.file_exists("res://assets/ui/loading/plate_shahin.png"), "retired_landscape_plate_removed")
	_check(not FileAccess.file_exists("res://assets/ui/loading/plate_shahin_portrait.png"), "retired_portrait_plate_removed")
	_check(not DirAccess.dir_exists_absolute(ProjectSettings.globalize_path("res://assets/vehicle/carpack/veh_03_pride_132")), "retired_pride132_model_removed")
	_check(not DirAccess.dir_exists_absolute(ProjectSettings.globalize_path("res://assets/vehicle/carpack/veh_04_quick")), "retired_quick_model_removed")
	_check(not DirAccess.dir_exists_absolute(ProjectSettings.globalize_path("res://assets/vehicle/carpack/veh_05_samand_ef7")), "retired_samand_model_removed")
	_check(not FileAccess.file_exists("res://assets/ui/loading/plate_pride132.png"), "retired_pride132_plate_removed")
	_check(not FileAccess.file_exists("res://assets/ui/loading/plate_pride132_portrait.png"), "retired_pride132_portrait_plate_removed")
	_check(not FileAccess.file_exists("res://assets/ui/loading/plate_quick.png"), "retired_quick_plate_removed")
	_check(not FileAccess.file_exists("res://assets/ui/loading/plate_quick_portrait.png"), "retired_quick_portrait_plate_removed")
	_check(not FileAccess.file_exists("res://assets/ui/loading/plate_samand.png"), "retired_samand_plate_removed")
	_check(not FileAccess.file_exists("res://assets/ui/loading/plate_samand_portrait.png"), "retired_samand_portrait_plate_removed")

	var catalogued_scenes: Dictionary = {}
	var ids: Array[String] = []
	for i in range(VehicleCatalog.get_count()):
		var entry := VehicleCatalog.get_entry(i)
		var vehicle_id := str(entry["id"])
		ids.append(vehicle_id)
		_check(vehicle_id == EXPECTED_IDS[i], "catalog_order_%d" % i, vehicle_id)
		for key in ["vehicle_scene", "showcase_scene", "visual_scene"]:
			var scene_path := str(entry[key])
			catalogued_scenes[scene_path] = true
			_check(ResourceLoader.exists(scene_path), "catalog_scene_exists_%d_%s" % [i, key], scene_path)
	_check(ids.size() == EXPECTED_IDS.size(), "all_expected_ids_present")

	var dir := DirAccess.open("res://scenes/vehicle")
	if dir != null:
		dir.list_dir_begin()
		var file_name := dir.get_next()
		while file_name != "":
			if not dir.current_is_dir() and file_name.ends_with(".tscn"):
				var path := "res://scenes/vehicle/" + file_name
				_check(catalogued_scenes.has(path), "vehicle_scene_is_catalogued", file_name)
			file_name = dir.get_next()
		dir.list_dir_end()
	else:
		_check(false, "vehicle_scene_directory_exists")

	print("=== VEHICLE CATALOG INTEGRITY SUMMARY: %d passed, %d failed ===" % [passed, failed])
	quit(1 if failed > 0 else 0)
