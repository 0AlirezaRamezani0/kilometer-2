extends SceneTree

## Kilometer 2 — Garage submenu & per-vehicle customization test suite.
## Covers:
##   1. Clean main menu (6-car pager hidden behind GarageButton).
##   2. Unified Garage submenu (Tab 0: Vehicle Selection, Tab 1: Customization).
##   3. Live 3D visual customization (paint, finish, window tint, rim color, ride height) across all 6 cars.
##   4. Performance tuning (engine, brakes, suspension, grip) updating specs & physics.
##   5. Per-vehicle persistence across save/load + reset to factory defaults.
##   6. Landscape geometry (1280x720); a portrait-shaped resize is only an unsupported-mode regression probe.
##   7. LAN RPC sanitization and visual-only remote replica application.
##
## Run headless: godot --headless --path . --script res://tests/test_garage_customization.gd

var passed: int = 0
var failed: int = 0


func _init() -> void:
	call_deferred("_run_all")


func check(cond: bool, label: String, detail: String = "") -> void:
	if cond:
		passed += 1
		print("  [PASS] %s %s" % [label, detail])
	else:
		failed += 1
		push_error("  [FAIL] %s %s" % [label, detail])


func frames(n: int) -> void:
	for _i in range(n):
		await process_frame


func _press_action(action: String) -> void:
	var down := InputEventAction.new()
	down.action = action
	down.pressed = true
	Input.parse_input_event(down)
	var up := InputEventAction.new()
	up.action = action
	up.pressed = false
	Input.parse_input_event(up)


func _inside(r: Rect2, canvas: Vector2) -> bool:
	return r.position.x >= -1.5 and r.position.y >= -1.5 and r.end.x <= canvas.x + 1.5 and r.end.y <= canvas.y + 1.5


func _run_all() -> void:
	print("=== GARAGE SUBMENU & CUSTOMIZATION SUITE ===")
	root.size = Vector2i(1280, 720)
	SettingsManager.load_settings()
	var saved_scale := SettingsManager.ui_scale
	var saved_motion := SettingsManager.reduce_motion
	var saved_vehicle := SettingsManager.selected_vehicle_index
	SettingsManager.ui_scale = 1.0
	SettingsManager.apply_ui_scale()
	SettingsManager.reduce_motion = true
	for i in range(VehicleCatalog.get_count()):
		SettingsManager.reset_vehicle_customization(i, false)
	SettingsManager.set_selected_vehicle(0)

	# 1) Main menu starts clean: Garage closed, pager hidden, GarageButton visible.
	var menu: MainMenu = (load("res://scenes/ui/main_menu.tscn") as PackedScene).instantiate() as MainMenu
	root.add_child(menu)
	await frames(6)
	var garage_btn := menu.find_child("GarageButton", true, false) as Button
	var start_btn := menu.find_child("StartDriveButton", true, false) as Button
	var old_lan_btn := menu.find_child("LanButton", true, false)
	var pager := menu.find_child("VehiclePager", true, false) as Control
	var custom_panel := menu.find_child("VehicleCustomizationPanel", true, false) as VehicleCustomizationPanel
	var garage_top := menu.find_child("GarageTopNav", true, false) as Control
	var main_top := menu.find_child("ShowroomTopNav", true, false) as Control
	var cta_box := menu.find_child("CtaBox", true, false) as Control

	check(not menu.is_garage_open(), "main_menu_starts_with_garage_closed")
	check(garage_btn != null and garage_btn.is_visible_in_tree(), "main_menu_shows_garage_button")
	check(old_lan_btn == null, "main_menu_removes_standalone_lan_button")
	check(pager != null and not pager.visible, "main_menu_hides_6_car_pager")
	check(custom_panel != null and not custom_panel.visible, "main_menu_hides_customization_panel")
	check(main_top != null and main_top.visible and garage_top != null and not garage_top.visible, "main_menu_shows_main_top_bar")

	# 1b) Clicking Start opens Mode Select overlay (Solo + Race) and Esc closes it cleanly.
	check(not menu.is_mode_select_open(), "mode_select_starts_closed")
	start_btn.pressed.emit()
	await frames(4)
	var solo_btn := menu.find_child("SoloModeButton", true, false) as Button
	var race_mode_btn := menu.find_child("RaceModeButton", true, false) as Button
	var mode_dialog := menu.find_child("ModeSelectDialog", true, false) as Control
	check(menu.is_mode_select_open(), "start_button_opens_mode_select")
	check(solo_btn != null and solo_btn.is_visible_in_tree(), "mode_select_shows_solo_option")
	check(race_mode_btn != null and race_mode_btn.is_visible_in_tree(), "mode_select_shows_race_option")
	check(root.gui_get_focus_owner() == solo_btn, "mode_select_focuses_solo_by_default")
	check(mode_dialog != null and _inside(mode_dialog.get_global_rect(), root.get_visible_rect().size), "mode_select_fits_viewport")
	var esc_mode := InputEventAction.new()
	esc_mode.action = "ui_cancel"
	esc_mode.pressed = true
	menu._unhandled_input(esc_mode)
	await frames(3)
	check(not menu.is_mode_select_open(), "esc_closes_mode_select")
	check(root.gui_get_focus_owner() == start_btn, "esc_from_mode_select_restores_start_focus")

	# 2) Clicking GarageButton opens Garage submenu on Tab 0 (Vehicle Selection).
	garage_btn.pressed.emit()
	await frames(4)
	check(menu.is_garage_open(), "garage_button_opens_garage_submenu")
	check(garage_top.visible and not main_top.visible, "garage_swaps_top_bar")
	check(pager.is_visible_in_tree(), "garage_tab0_shows_6_car_pager")
	check(not cta_box.visible, "garage_tab0_hides_main_cta_box")
	check(not custom_panel.visible, "garage_tab0_keeps_customization_panel_hidden")
	(menu.find_child("VehicleThumb1", true, false) as Button).pressed.emit()
	await frames(4)
	check(SettingsManager.selected_vehicle_index == 1, "garage_tab0_selects_tara")

	# 3) Vehicle Selection has no customization shortcut or coupled tab.
	# Customization is a separate main-menu entry opening for the selected car.
	check(menu.find_child("GarageOpenCustomButton", true, false) == null, "vehicle_selection_has_no_customization_shortcut")
	check(menu.find_child("GarageTabs", true, false) == null, "coupled_garage_tab_strip_removed")
	menu.close_garage()
	await frames(4)
	var main_custom_btn := menu.find_child("MainCustomButton", true, false) as Button
	check(main_custom_btn != null and main_custom_btn.is_visible_in_tree(), "main_menu_has_separate_customization_entry")
	check(garage_btn.text == "انتخاب خودرو", "main_menu_vehicle_selection_entry_label", garage_btn.text)
	main_custom_btn.pressed.emit()
	await frames(4)
	check(menu.get_customization_origin() == "menu", "customization_origin_is_main_menu")
	await frames(4)
	var canvas := root.get_visible_rect().size
	check(custom_panel.is_visible_in_tree(), "garage_tab1_shows_customization_panel")
	check(not pager.visible, "garage_tab1_hides_pager_for_clear_viewport")
	check(_inside(custom_panel.get_global_rect(), canvas), "custom_panel_inside_landscape", str(custom_panel.get_global_rect()))

	# Apply visual customization on Car 1 (IKCO Tara): sport red (5), matte (2), dark tint (3), gold rims (4), slammed (0).
	(custom_panel.find_child("PaintSwatch5", true, false) as Button).pressed.emit()
	(custom_panel.find_child("FinishSegmented", true, false) as SettingsPanel.Segmented).get_button(2).pressed.emit()
	(custom_panel.find_child("TintSegmented", true, false) as SettingsPanel.Segmented).get_button(3).pressed.emit()
	(custom_panel.find_child("RimSwatch4", true, false) as Button).pressed.emit()
	(custom_panel.find_child("RideHeightSegmented", true, false) as SettingsPanel.Segmented).get_button(0).pressed.emit()
	await frames(4)

	var tara_vm := VehicleCustomization._find_visual_model(menu.get_node("ShowroomCar"))
	check(tara_vm != null, "showcase_visual_model_found")
	var expected_red: Color = VehicleCustomization.PAINT_PRESETS[5]["color"] as Color
	check(tara_vm != null and tara_vm.body_paint_color.is_equal_approx(expected_red), "paint_applied_live_to_3d_car")
	check(tara_vm != null and is_equal_approx(tara_vm.paint_roughness, float(VehicleCustomization.FINISH_PRESETS[2]["roughness"])), "matte_finish_applied_live")
	check(tara_vm != null and is_equal_approx(tara_vm.window_glass_opacity, float(VehicleCustomization.TINT_PRESETS[3]["opacity"])), "window_tint_applied_live")
	check(tara_vm != null and tara_vm.position.y < -0.02, "slammed_stance_lowers_body_on_turntable", "(y=%.4f)" % (tara_vm.position.y if tara_vm != null else 0.0))

	# Switch to Performance Tuning sub-tab & apply Stage 2 engine + sport brakes + track suspension + slick grip.
	custom_panel.select_sub_tab(1)
	await frames(2)
	(custom_panel.find_child("EngineTuneSegmented", true, false) as SettingsPanel.Segmented).get_button(2).pressed.emit()
	(custom_panel.find_child("BrakeTuneSegmented", true, false) as SettingsPanel.Segmented).get_button(1).pressed.emit()
	(custom_panel.find_child("SuspensionTuneSegmented", true, false) as SettingsPanel.Segmented).get_button(3).pressed.emit()
	(custom_panel.find_child("GripTuneSegmented", true, false) as SettingsPanel.Segmented).get_button(2).pressed.emit()
	await frames(3)

	var tara_entry := VehicleCatalog.get_entry(1)
	var expected_tuned_spd := int(round(float(tara_entry["top_speed_kmh"]) * float(VehicleCustomization.ENGINE_PRESETS[2]["speed_mult"])))
	var spd_lbl := menu.find_child("SpecValue_top_speed_kmh", true, false) as Label
	check(spd_lbl != null and spd_lbl.text == UiTheme.fa_int(expected_tuned_spd) + " کیلومتر بر ساعت", "engine_tuning_updates_hero_spec_live", spd_lbl.text if spd_lbl != null else "null")

	# 4) Portrait-shaped resize is unsupported; it must not enable another menu mode.
	root.size = Vector2i(720, 1280)
	await frames(4)
	canvas = root.get_visible_rect().size
	menu.apply_layout(canvas)
	await frames(3)
	check(menu.get_layout_mode() == "LANDSCAPE", "portrait_resize_keeps_landscape_policy")
	root.size = Vector2i(1280, 720)
	await frames(3)
	menu.apply_layout(root.get_visible_rect().size)
	await frames(2)

	# 5) Esc closes Garage back to Main Menu (NOT Quit confirm) and restores focus to GarageButton.
	_press_action("ui_cancel")
	await frames(3)
	var quit_ov := menu.find_child("QuitConfirmOverlay", true, false) as Control
	check(not menu.is_garage_open() and not quit_ov.visible, "esc_closes_garage_not_quit")
	check(root.gui_get_focus_owner() == garage_btn, "esc_from_garage_restores_focus_to_garage_btn")
	var badge := menu.find_child("CustomStatusChip", true, false) as Control
	check(badge != null and badge.visible, "hero_shows_customized_chip_on_main_menu")

	# 6) Per-vehicle persistence across reload: Car 1 keeps customization, Car 0 remains stock.
	SettingsManager.vehicle_customizations.clear()
	SettingsManager.load_settings()
	var reloaded_tara := SettingsManager.get_vehicle_customization(1)
	var reloaded_pride := SettingsManager.get_vehicle_customization(0)
	check(int(reloaded_tara["paint_index"]) == 5 and int(reloaded_tara["engine_level"]) == 2 and int(reloaded_tara["rim_index"]) == 4, "tara_customization_persisted_to_disk", str(reloaded_tara))
	check(not VehicleCustomization.is_modified(reloaded_pride), "other_cars_stay_independent_stock")

	# Verify visual application succeeds on every catalog showcase model without errors.
	var all_six_ok := true
	for i in range(VehicleCatalog.get_count()):
		menu.open_garage(0)
		(menu.find_child("VehicleThumb%d" % i, true, false) as Button).pressed.emit()
		await frames(2)
		var vm_i := VehicleCustomization._find_visual_model(menu.get_node("ShowroomCar"))
		# v0.3.3: the two rigs keep their paint lists under different private names, so the question
		# is asked through the rig API instead of reaching into a subclass field.
		if vm_i == null or not vm_i.has_tunable_paint():
			all_six_ok = false
	check(all_six_ok, "every_vehicle_has_tunable_paint_materials")
	menu.queue_free()
	await frames(3)

	# 7) Solo driving applies both visual customization AND physics tuning to SaipaVehicleController.
	SettingsManager.set_selected_vehicle(1)
	SettingsManager.graphics_tier = 1
	var main := (load("res://scenes/main/main_driving_template.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await frames(8)
	var car: SaipaVehicleController = main.vehicle
	check(car != null and car.vehicle_id == "veh_01_ikco_tara", "driving_spawns_customized_tara")
	var expected_force := float(tara_entry["engine_force_n"]) * float(VehicleCustomization.ENGINE_PRESETS[2]["force_mult"])
	var expected_speed := float(tara_entry["top_speed_kmh"]) * float(VehicleCustomization.ENGINE_PRESETS[2]["speed_mult"])
	check(car != null and absf(car.max_engine_force_n - expected_force) < 1.0, "driving_applies_engine_force_tuning", "(got=%.1f exp=%.1f)" % [car.max_engine_force_n, expected_force])
	check(car != null and absf(car.max_forward_speed_kmh - expected_speed) < 0.5, "driving_applies_top_speed_tuning", "(got=%.1f exp=%.1f)" % [car.max_forward_speed_kmh, expected_speed])
	check(car != null and car.visual_model != null and car.visual_model.body_paint_color.is_equal_approx(expected_red), "driving_applies_visual_paint")
	check(SettingsManager.graphics_tier == 1, "customization_never_mutates_graphics_tier")
	main.queue_free()
	await frames(3)

	# 8) LAN RPC sanitization & visual-only remote application.
	var hostile := {
		"paint_index": 999,
		"finish_index": -42,
		"tint_index": 500,
		"rim_index": -5,
		"ride_height_index": 99,
		"engine_level": 999,
		"brake_level": -1,
		"suspension_level": 88,
		"grip_level": 77,
		"injected_key": "bad",
	}
	var clean := VehicleCustomization.sanitize(hostile)
	check(not clean.has("injected_key"), "lan_sanitize_drops_unknown_keys")
	check(int(clean["paint_index"]) == VehicleCustomization.PAINT_PRESETS.size() - 1 and int(clean["finish_index"]) == 0, "lan_sanitize_clamps_ranges")

	var packed_remote := load(str(VehicleCatalog.get_entry(2)["vehicle_scene"])) as PackedScene
	var remote_car := packed_remote.instantiate() as SaipaVehicleController
	root.add_child(remote_car)
	await frames(2)
	var stock_force := remote_car.max_engine_force_n
	VehicleCustomization.apply_to_vehicle_controller(remote_car, 2, reloaded_tara, false)
	check(remote_car.visual_model.body_paint_color.is_equal_approx(expected_red), "lan_remote_replica_gets_visual_paint")
	check(is_equal_approx(remote_car.max_engine_force_n, stock_force), "lan_remote_replica_skips_physics_tuning")
	remote_car.queue_free()
	await frames(2)

	# 9) Reset restores factory defaults cleanly.
	var reset_cfg := SettingsManager.reset_vehicle_customization(1, true)
	check(not VehicleCustomization.is_modified(reset_cfg), "reset_restores_factory_defaults")

	# 10) Every catalog vehicle: window tint ONLY tints cabin windows (never lamps).
	#     (The former Pride 132 taillight-UV sub-check retired with that model.)
	var dark_tint_cfg := VehicleCustomization.default_config()
	dark_tint_cfg["tint_index"] = 3 # 85% dark tint
	for i in range(VehicleCatalog.get_count()):
		var ent := VehicleCatalog.get_entry(i)
		var sc := (load(str(ent["showcase_scene"])) as PackedScene).instantiate() as Node3D
		root.add_child(sc)
		await frames(2)
		VehicleCustomization.apply_visual_to_showcase(sc, i, dark_tint_cfg)
		# Assert through the shared rig base class and public API, not a concrete rig.
		var vm: VehicleVisualModel = null
		var vstack: Array[Node] = [sc]
		while not vstack.is_empty():
			var vn: Node = vstack.pop_back()
			if vn is VehicleVisualModel:
				vm = vn as VehicleVisualModel
				break
			for ch in vn.get_children():
				vstack.append(ch)
		check(vm != null and vm.has_cabin_window_materials(), "car_%d_has_cabin_window_mats" % i)
		# Verify NO clear_light_glass / headlamp / taillamp lens surface turned dark (>= 0.80 alpha)
		var lamp_leak := false
		var stack: Array[Node] = []
		if vm != null:
			stack.append(vm)
		while not stack.is_empty():
			var n: Node = stack.pop_back()
			if n is MeshInstance3D:
				var mi := n as MeshInstance3D
				if mi.mesh != null:
					var rel_tf := vm.global_transform.affine_inverse() * mi.global_transform
					for s in range(mi.mesh.get_surface_count()):
						var m := mi.get_active_material(s)
						if not (m is StandardMaterial3D):
							continue
						var sm := m as StandardMaterial3D
						var mn := sm.resource_name.to_lower()
						if mn == "clear_light_glass" or mn == "glass_cccccc_a102" or mn == "glass_333333_a102":
							if sm.albedo_color.a > 0.45:
								lamp_leak = true
						elif mn == "glass" or mn.begins_with("glass."):
							var stats: Dictionary = vm.measure_surface_bounds(mi.mesh, s, rel_tf)
							if float(stats.get("max_y", 99.0)) < 0.96 and vm.is_cabin_window_material(sm):
								lamp_leak = true
			for ch in n.get_children():
				stack.append(ch)
		check(not lamp_leak, "car_%d_lamp_lenses_isolated_from_window_tint" % i)
		sc.queue_free()
		await frames(1)

	# Restore clean factory settings state so subsequent suites see pristine defaults.
	for i in range(VehicleCatalog.get_count()):
		SettingsManager.reset_vehicle_customization(i, false)
	SettingsManager.ui_scale = 1.0
	SettingsManager.apply_ui_scale()
	SettingsManager.reduce_motion = false
	SettingsManager.set_selected_vehicle(0)
	SettingsManager.save_settings()

	print("=== GARAGE CUSTOMIZATION SUMMARY: %d passed, %d failed ===" % [passed, failed])
	quit(1 if failed > 0 else 0)
