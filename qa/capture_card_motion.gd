extends SceneTree

## Short deterministic recording of the real Studio with normal motion on.
## Run under Xvfb with an isolated XDG profile and --write-movie, --fixed-fps 15.
## Pointer events below are simulated, not physical touch/controller input.
var failures := 0

func _init() -> void:
	call_deferred("_run")

func frames(n: int) -> void:
	for i in range(n):
		await process_frame

func check(ok: bool, label: String) -> void:
	if ok:
		print("MOTION CHECK ", label)
	else:
		failures += 1
		push_error("MOTION FAIL " + label)

func click(button: BaseButton) -> void:
	if button == null or not button.is_visible_in_tree() or button.disabled:
		check(false, "available pointer target")
		return
	var p := root.get_final_transform() * button.get_global_rect().get_center()
	var down := InputEventMouseButton.new()
	down.position = p
	down.global_position = p
	down.button_index = MOUSE_BUTTON_LEFT
	down.pressed = true
	Input.parse_input_event(down)
	var up := InputEventMouseButton.new()
	up.position = p
	up.global_position = p
	up.button_index = MOUSE_BUTTON_LEFT
	Input.parse_input_event(up)

func _run() -> void:
	DisplayServer.window_set_size(Vector2i(1280, 720))
	root.size = Vector2i(1280, 720)
	SettingsManager.load_settings()
	SettingsManager.ui_scale = 1.0
	SettingsManager.reduce_motion = false
	SettingsManager.graphics_tier = 1
	SettingsManager.set_selected_vehicle(0)
	SettingsManager.reset_vehicle_customization(0, false)
	SettingsManager.apply_ui_scale()
	SettingsManager.save_settings()
	var menu := (load("res://scenes/ui/main_menu.tscn") as PackedScene).instantiate() as MainMenu
	root.add_child(menu)
	await frames(15)
	menu.open_garage(1)
	await frames(14)
	var panel := menu.find_child("VehicleCustomizationPanel", true, false) as VehicleCustomizationPanel
	var appearance := panel.find_child("AppearanceCategoryTabs", true, false) as SettingsPanel.Segmented
	check(bool(panel.get("_is_gallery")), "appearance gallery")
	click(appearance.get_button(0))
	await frames(10)
	check(not bool(panel.get("_is_gallery")), "paint editor")
	click(panel.find_child("PaintSwatch7", true, false) as Button)
	await frames(10)
	check(int(SettingsManager.get_vehicle_customization(0)["paint_index"]) == 7, "paint applied")
	click(panel.find_child("StudioCardsBackButton", true, false) as Button)
	await frames(8)
	check(bool(panel.get("_is_gallery")), "back to gallery")
	click((panel.find_child("CustomizationSubTabs", true, false) as SettingsPanel.Segmented).get_button(1))
	await frames(8)
	click((panel.find_child("TuningCategoryTabs", true, false) as SettingsPanel.Segmented).get_button(0))
	await frames(10)
	check(not bool(panel.get("_is_gallery")), "engine editor")
	click((panel.find_child("EngineTuneSegmented", true, false) as SettingsPanel.Segmented).get_button(2))
	await frames(12)
	check(int(SettingsManager.get_vehicle_customization(0)["engine_level"]) == 2, "engine tuning applied")
	print("MOTION CAPTURE RESULT: %d failed actions" % failures)
	quit(1 if failures else 0)
