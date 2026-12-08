extends SceneTree

## Card-gallery regression: activates every real option with simulated pointer
## events, verifies per-vehicle storage, preview, card values and layered Escape.
## XDG data should be isolated when run by automation; the old settings are
## restored on a normal test exit. Small windows are simulations, not devices.
var passed := 0
var failed := 0

func _init() -> void:
	call_deferred("_run")

func check(ok: bool, label: String, details: String = "") -> void:
	if ok:
		passed += 1
		print("  [PASS] %s %s" % [label, details])
	else:
		failed += 1
		push_error("  [FAIL] %s %s" % [label, details])

func frames(count: int) -> void:
	for i in range(count):
		await process_frame

func click(button: BaseButton) -> void:
	if button == null or not button.is_visible_in_tree() or button.disabled:
		check(false, "pointer_target_available", str(button))
		return
	var point := root.get_final_transform() * button.get_global_rect().get_center()
	var motion := InputEventMouseMotion.new()
	motion.position = point
	motion.global_position = point
	Input.parse_input_event(motion)
	var down := InputEventMouseButton.new()
	down.position = point
	down.global_position = point
	down.button_index = MOUSE_BUTTON_LEFT
	down.pressed = true
	Input.parse_input_event(down)
	var up := InputEventMouseButton.new()
	up.position = point
	up.global_position = point
	up.button_index = MOUSE_BUTTON_LEFT
	Input.parse_input_event(up)

func action(name: String) -> void:
	var down := InputEventAction.new()
	down.action = name
	down.pressed = true
	Input.parse_input_event(down)
	var up := InputEventAction.new()
	up.action = name
	Input.parse_input_event(up)

func _run() -> void:
	print("=== CUSTOMIZATION CARD FLOW ===")
	SettingsManager.load_settings()
	var old_cfg: Dictionary = SettingsManager.vehicle_customizations.duplicate(true)
	var old_scale := SettingsManager.ui_scale
	var old_motion := SettingsManager.reduce_motion
	var old_vehicle := SettingsManager.selected_vehicle_index
	SettingsManager.ui_scale = 1.0
	SettingsManager.reduce_motion = true
	SettingsManager.apply_ui_scale()
	SettingsManager.set_selected_vehicle(0)
	for i in range(VehicleCatalog.get_count()):
		SettingsManager.reset_vehicle_customization(i, false)
	# MainMenu._ready reloads settings, so commit the isolated fixture before
	# instantiating it; otherwise pre-existing edits leak into this test.
	SettingsManager.save_settings()
	root.size = Vector2i(1280, 720)
	await frames(3)
	var menu := (load("res://scenes/ui/main_menu.tscn") as PackedScene).instantiate() as MainMenu
	root.add_child(menu)
	await frames(6)
	menu.open_garage(1)
	await frames(6)
	var panel := menu.find_child("VehicleCustomizationPanel", true, false) as VehicleCustomizationPanel
	var gallery_scroll := panel.find_child("StudioCategoryRail", true, false) as ScrollContainer
	var back := panel.find_child("StudioCardsBackButton", true, false) as Button
	var modes := panel.find_child("CustomizationSubTabs", true, false) as SettingsPanel.Segmented
	check(bool(panel.get("_is_gallery")) and menu.is_garage_open(), "studio_starts_on_gallery")

	# The shared finish/tint card is deliberately tested twice: every actual
	# preset gets a real pointer click rather than merely emitting a signal.
	var specs := [
		[0, 0, "PaintSwatch", "paint_index", VehicleCustomization.PAINT_PRESETS, "AppearancePaintCard"],
		[0, 1, "FinishSegmented", "finish_index", VehicleCustomization.FINISH_PRESETS, "AppearanceFinishCard"],
		[0, 1, "TintSegmented", "tint_index", VehicleCustomization.TINT_PRESETS, "AppearanceFinishCard"],
		[0, 2, "RimSwatch", "rim_index", VehicleCustomization.RIM_PRESETS, "AppearanceRimCard"],
		[0, 3, "RideHeightSegmented", "ride_height_index", VehicleCustomization.RIDE_HEIGHT_PRESETS, "AppearanceHeightCard"],
		[1, 0, "EngineTuneSegmented", "engine_level", VehicleCustomization.ENGINE_PRESETS, "TuningCard0"],
		[1, 1, "BrakeTuneSegmented", "brake_level", VehicleCustomization.BRAKE_PRESETS, "TuningCard1"],
		[1, 2, "SuspensionTuneSegmented", "suspension_level", VehicleCustomization.SUSPENSION_PRESETS, "TuningCard2"],
		[1, 3, "GripTuneSegmented", "grip_level", VehicleCustomization.GRIP_PRESETS, "TuningCard3"],
	]
	for spec in specs:
		var group := int(spec[0])
		var category := int(spec[1])
		var control_name := str(spec[2])
		var field := str(spec[3])
		var presets: Array = spec[4]
		var card_name := str(spec[5])
		panel.select_sub_tab(group)
		await frames(2)
		var categories := panel.find_child("AppearanceCategoryTabs" if group == 0 else "TuningCategoryTabs", true, false) as SettingsPanel.Segmented
		var card_button := categories.get_button(category)
		gallery_scroll.ensure_control_visible(card_button)
		await frames(2)
		click(card_button)
		await frames(3)
		var view := panel.find_child(card_name, true, false) as Control
		check(not bool(panel.get("_is_gallery")) and view.is_visible_in_tree(), "opens_" + field)
		var scroll := view.find_child(card_name + "Scroll", true, false) as ScrollContainer
		for i in range(presets.size()):
			var choice: Button
			if control_name.ends_with("Swatch"):
				choice = panel.find_child(control_name + str(i), true, false) as Button
			else:
				choice = (panel.find_child(control_name, true, false) as SettingsPanel.Segmented).get_button(i)
			scroll.ensure_control_visible(choice)
			await frames(2)
			click(choice)
			await frames(2)
			var actual := int(SettingsManager.get_vehicle_customization(0).get(field, -1))
			check(actual == i and choice.button_pressed, "pointer_select_%s_%d" % [field, i], "stored=%d" % actual)
			var value := card_button.find_child("CardValue", true, false) as Label
			var expected := str(presets[i]["name_fa"])
			check(value.text.contains(expected) and card_button.accessibility_name.contains(expected), "card_value_%s_%d" % [field, i], value.text)
			if field == "paint_index" and i > 0:
				var live := VehicleCustomization._find_visual_model(menu.get_node("ShowroomCar"))
				check(live != null and live.body_paint_color.is_equal_approx(presets[i]["color"] as Color), "live_paint_%d" % i)
		click(back)
		await frames(2)
		check(bool(panel.get("_is_gallery")) and categories.is_visible_in_tree(), "back_to_same_group_" + field)

	var edited := SettingsManager.get_vehicle_customization(0).duplicate(true)
	SettingsManager.vehicle_customizations.clear()
	SettingsManager.load_settings()
	check(SettingsManager.get_vehicle_customization(0) == edited, "all_selected_values_survive_save_and_reload")
	check(not VehicleCustomization.is_modified(SettingsManager.get_vehicle_customization(1)), "other_vehicle_remains_unchanged")

	# Escape prioritizes confirmation, then the focused editor, then garage.
	panel.select_sub_tab(0)
	await frames(2)
	var visual := panel.find_child("AppearanceCategoryTabs", true, false) as SettingsPanel.Segmented
	click(visual.get_button(0))
	await frames(2)
	var reset := panel.find_child("CustomResetButton", true, false) as Button
	click(reset)
	await frames(2)
	var confirm := panel.find_child("ResetConfirmation", true, false) as Control
	check(confirm.visible and SettingsManager.get_vehicle_customization(0) == edited, "reset_asks_without_modifying")
	action("ui_cancel")
	await frames(2)
	check(menu.is_garage_open() and not confirm.visible and not bool(panel.get("_is_gallery")) and SettingsManager.get_vehicle_customization(0) == edited, "escape_cancels_confirmation_first")
	action("ui_cancel")
	await frames(2)
	check(menu.is_garage_open() and bool(panel.get("_is_gallery")) and root.gui_get_focus_owner() == visual.get_button(0), "escape_returns_to_same_card")
	action("ui_cancel")
	await frames(2)
	check(not menu.is_garage_open(), "escape_from_gallery_closes_garage")
	menu.open_garage(1)
	await frames(3)
	click(reset)
	await frames(2)
	click(panel.find_child("CustomResetConfirm", true, false) as Button)
	await frames(3)
	check(not VehicleCustomization.is_modified(SettingsManager.get_vehicle_customization(0)), "confirmed_reset_restores_this_car")
	check(not VehicleCustomization.is_modified(SettingsManager.get_vehicle_customization(1)), "confirmed_reset_does_not_change_other_car")

	# At a very short simulated window, reach a later card and a full-size
	# swatch through scrolling. This is not a physical touchscreen test.
	SettingsManager.ui_scale = 1.5
	SettingsManager.apply_ui_scale()
	root.size = Vector2i(480, 216)
	await frames(4)
	menu.apply_layout(root.get_visible_rect().size)
	panel.select_sub_tab(0)
	await frames(4)
	gallery_scroll.ensure_control_visible(visual.get_button(2))
	await frames(3)
	click(visual.get_button(2))
	await frames(3)
	var rim_scroll := panel.find_child("AppearanceRimCardScroll", true, false) as ScrollContainer
	var initial_choice := root.gui_get_focus_owner()
	var initial_rect := initial_choice.get_global_rect() if initial_choice != null else Rect2()
	var scroll_rect := rim_scroll.get_global_rect()
	check(initial_choice != null and initial_rect.position.y >= scroll_rect.position.y - 1.5 and initial_rect.end.y <= scroll_rect.end.y + 1.5, "tiny_initial_focus_fully_visible", "choice=%s scroll=%s" % [initial_rect, scroll_rect])
	var last_rim := panel.find_child("RimSwatch7", true, false) as Button
	rim_scroll.ensure_control_visible(last_rim)
	await frames(3)
	click(last_rim)
	await frames(3)
	check(int(SettingsManager.get_vehicle_customization(0)["rim_index"]) == 7, "tiny_scrolled_card_and_choice_click")
	click(back)
	await frames(3)
	check(bool(panel.get("_is_gallery")), "tiny_editor_returns_to_gallery")

	menu.queue_free()
	await frames(3)
	SettingsManager.vehicle_customizations = old_cfg
	SettingsManager.ui_scale = old_scale
	SettingsManager.reduce_motion = old_motion
	SettingsManager.set_selected_vehicle(old_vehicle)
	SettingsManager.apply_ui_scale()
	SettingsManager.save_settings()
	print("=== CUSTOMIZATION CARD FLOW SUMMARY: %d passed, %d failed ===" % [passed, failed])
	quit(1 if failed else 0)
