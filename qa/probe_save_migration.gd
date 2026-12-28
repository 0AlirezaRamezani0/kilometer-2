extends SceneTree

## Save-data migration probe: legacy customizations under retired ids must keep
## recoverable records, generic appearance (paint/finish/tint) must carry over to
## the replacement cars, model-specific tuning must reset, unaffected cars intact.

var passed := 0
var failed := 0

func _check(ok: bool, label: String, detail: String = "") -> void:
	if ok:
		passed += 1
		print("  [PASS] ", label, " ", detail)
	else:
		failed += 1
		print("  [FAIL] ", label, " ", detail)

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("vehicle_customization", "veh_05_samand_ef7", {
		"paint_index": 2, "finish_index": 1, "tint_index": 3, "rim_index": 1,
		"ride_height_index": 4, "engine_level": 1, "brake_level": 1, "suspension_level": 3, "grip_level": 1})
	cfg.set_value("vehicle_customization", "veh_03_pride_132", {
		"paint_index": 4, "finish_index": 0, "tint_index": 2, "rim_index": 2,
		"ride_height_index": 0, "engine_level": 2, "brake_level": 0, "suspension_level": 2, "grip_level": 1})
	cfg.set_value("vehicle_customization", "veh_04_quick", {
		"paint_index": 1, "finish_index": 2, "tint_index": 0, "rim_index": 0,
		"ride_height_index": 3, "engine_level": 0, "brake_level": 2, "suspension_level": 1, "grip_level": 0})
	cfg.set_value("vehicle_customization", "veh_01_ikco_tara", {
		"paint_index": 6, "finish_index": 1, "tint_index": 1, "rim_index": 1,
		"ride_height_index": 2, "engine_level": 2, "brake_level": 1, "suspension_level": 2, "grip_level": 1})
	var err := cfg.save(SettingsManager.SAVE_PATH)
	_check(err == OK, "legacy_cfg_written", str(err))
	SettingsManager.load_settings()
	var dena := SettingsManager.get_vehicle_customization(5)
	var pars := SettingsManager.get_vehicle_customization(3)
	var c206 := SettingsManager.get_vehicle_customization(4)
	var tara := SettingsManager.get_vehicle_customization(1)
	_check(int(dena.get("paint_index", -1)) == 2, "dena_paint_carried_from_samand", str(dena.get("paint_index")))
	_check(int(dena.get("finish_index", -1)) == 1 and int(dena.get("tint_index", -1)) == 3, "dena_finish_tint_carried", str(dena.get("finish_index")) + "/" + str(dena.get("tint_index")))
	_check(int(dena.get("engine_level", -1)) == 0 and int(dena.get("rim_index", -1)) == 0, "dena_body_tuning_reset", str(dena.get("engine_level")) + "/" + str(dena.get("rim_index")))
	_check(int(pars.get("paint_index", -1)) == 4 and int(pars.get("engine_level", -1)) == 0, "pars_paint_carried_tuning_reset", str(pars.get("paint_index")) + "/" + str(pars.get("engine_level")))
	_check(int(c206.get("paint_index", -1)) == 1 and int(c206.get("tint_index", -1)) == 0, "206_paint_tint_carried", str(c206.get("paint_index")) + "/" + str(c206.get("tint_index")))
	_check(int(tara.get("paint_index", -1)) == 6 and int(tara.get("engine_level", -1)) == 2, "tara_untouched_preserved", str(tara.get("paint_index")) + "/" + str(tara.get("engine_level")))
	_check(SettingsManager.vehicle_customizations.has("veh_05_samand_ef7") and SettingsManager.vehicle_customizations.has("veh_03_pride_132") and SettingsManager.vehicle_customizations.has("veh_04_quick"), "legacy_records_retained")
	SettingsManager.save_settings()
	var cfg2 := ConfigFile.new()
	_check(cfg2.load(SettingsManager.SAVE_PATH) == OK, "cfg_reloaded_after_save")
	_check(cfg2.has_section_key("vehicle_customization", "veh_05_samand_ef7"), "legacy_key_survives_save_roundtrip")
	_check(cfg2.has_section_key("vehicle_customization", "veh_03_ikco_dena_plus"), "migrated_key_saved")
	print("SAVE MIGRATION SUMMARY: %d passed, %d failed" % [passed, failed])
	quit(1 if failed > 0 else 0)
