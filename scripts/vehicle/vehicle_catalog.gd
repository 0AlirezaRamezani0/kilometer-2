class_name VehicleCatalog
extends RefCounted

## Central registry of all 6 playable & showcase vehicles in Kilometer 2:
## "top_speed_kmh" / "engine_force_n" mirror the physics values in each vehicle scene,
## so the showroom can show honest specs without loading the physics rigs.
## - Index 0: Original baseline Sport Pride (default startup car)
## - Indices 1..5: IKCO Tara, Renault Megan, IKCO Peugeot Pars TU5, Peugeot 206 SD, and IKCO Dena Plus Turbo.

const ENTRIES: Array[Dictionary] = [
	{
		"id": "sport_pride",
		"name_en": "Sport Pride (Tuned)",
		"name_fa": "پراید اسپرت",
		"short_fa": "پراید اسپرت",
		"vehicle_scene": "res://scenes/vehicle/saipa_pride_vehicle.tscn",
		"showcase_scene": "res://scenes/vehicle/saipa_pride_showcase.tscn",
		"visual_scene": "res://scenes/vehicle/saipa_pride_visual.tscn",
		"mass_kg": 950.0,
		"wheel_radius_m": 0.303,
		"wheelbase_m": 2.6693,
		"top_speed_kmh": 165.0,
		"engine_force_n": 2650.0,
		"default_paint": Color(0.95, 0.95, 0.96, 1.0),
	},
	{
		"id": "veh_01_ikco_tara",
		"name_en": "IKCO Tara",
		"name_fa": "ایران‌خودرو تارا",
		"short_fa": "تارا",
		"vehicle_scene": "res://scenes/vehicle/veh_01_ikco_tara_vehicle.tscn",
		"showcase_scene": "res://scenes/vehicle/veh_01_ikco_tara_showcase.tscn",
		"visual_scene": "res://scenes/vehicle/veh_01_ikco_tara_visual.tscn",
		"mass_kg": 1220.0,
		"wheel_radius_m": 0.336,
		"wheelbase_m": 2.9031,
		"top_speed_kmh": 190.0,
		"engine_force_n": 3350.0,
		"default_paint": Color(0.95, 0.95, 0.97, 1.0),
	},
	{
		"id": "veh_02_megan",
		"name_en": "Renault Megan",
		"name_fa": "رنو مگان",
		"short_fa": "مگان",
		"vehicle_scene": "res://scenes/vehicle/veh_02_megan_vehicle.tscn",
		"showcase_scene": "res://scenes/vehicle/veh_02_megan_showcase.tscn",
		"visual_scene": "res://scenes/vehicle/veh_02_megan_visual.tscn",
		"mass_kg": 1315.0,
		"wheel_radius_m": 0.321,
		"wheelbase_m": 2.7736,
		"top_speed_kmh": 195.0,
		"engine_force_n": 3650.0,
		"default_paint": Color(0.76, 0.79, 0.84, 1.0),
	},
	{
		"id": "veh_04_ikco_peugeot_pars_tu5",
		"name_en": "IKCO Peugeot Pars TU5",
		"name_fa": "ایران‌خودرو پژو پارس",
		"short_fa": "پژو پارس TU5",
		"vehicle_scene": "res://scenes/vehicle/veh_04_ikco_peugeot_pars_tu5_vehicle.tscn",
		"showcase_scene": "res://scenes/vehicle/veh_04_ikco_peugeot_pars_tu5_showcase.tscn",
		"visual_scene": "res://scenes/vehicle/veh_04_ikco_peugeot_pars_tu5_visual.tscn",
		"mass_kg": 1250.0,
		"wheel_radius_m": 0.303,
		"wheelbase_m": 2.5656,
		"top_speed_kmh": 195.0,
		"engine_force_n": 3500.0,
		"default_paint": Color(0.88, 0.90, 0.92, 1.0),
	},
	{
		"id": "veh_05_peugeot_206_sd",
		"name_en": "Peugeot 206 SD",
		"name_fa": "پژو ۲۰۶ صندوقدار",
		"short_fa": "پژو ۲۰۶ صندوقدار",
		"vehicle_scene": "res://scenes/vehicle/veh_05_peugeot_206_sd_vehicle.tscn",
		"showcase_scene": "res://scenes/vehicle/veh_05_peugeot_206_sd_showcase.tscn",
		"visual_scene": "res://scenes/vehicle/veh_05_peugeot_206_sd_visual.tscn",
		"mass_kg": 1100.0,
		"wheel_radius_m": 0.303,
		"wheelbase_m": 2.4431,
		"top_speed_kmh": 190.0,
		"engine_force_n": 3200.0,
		"default_paint": Color(0.72, 0.08, 0.08, 1.0),
	},
	{
		"id": "veh_03_ikco_dena_plus",
		"name_en": "IKCO Dena Plus Turbo",
		"name_fa": "ایران‌خودرو دنا پلاس",
		"short_fa": "دنا پلاس",
		"vehicle_scene": "res://scenes/vehicle/veh_03_ikco_dena_plus_vehicle.tscn",
		"showcase_scene": "res://scenes/vehicle/veh_03_ikco_dena_plus_showcase.tscn",
		"visual_scene": "res://scenes/vehicle/veh_03_ikco_dena_plus_visual.tscn",
		"mass_kg": 1300.0,
		"wheel_radius_m": 0.321,
		"wheelbase_m": 2.6691,
		"top_speed_kmh": 205.0,
		"engine_force_n": 3600.0,
		"default_paint": Color(0.93, 0.94, 0.96, 1.0),
	},
]


static func get_count() -> int:
	return ENTRIES.size()


static func get_entry(index: int) -> Dictionary:
	var clamped := posmod(index, ENTRIES.size())
	return ENTRIES[clamped]


static func find_index_by_id(vehicle_id: String) -> int:
	for i in range(ENTRIES.size()):
		if str(ENTRIES[i]["id"]) == vehicle_id:
			return i
	return 0
