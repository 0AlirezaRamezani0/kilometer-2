extends SceneTree

## Captures the actual project after scripted pointer interaction, never a mockup.
## Run with isolated XDG data/config/cache directories and an Xvfb display.
var out_dir := ""
var failures := 0

func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out_dir = arg.substr(6)
	if out_dir.is_empty():
		push_error("supply --out=/absolute/path")
		quit(2)
		return
	DirAccess.make_dir_recursive_absolute(out_dir)
	call_deferred("_run")

func frames(n: int) -> void:
	for i in range(n):
		await process_frame

func check(ok: bool, label: String) -> void:
	if ok:
		print("CHECK ", label)
	else:
		failures += 1
		push_error("CAPTURE FAIL: " + label)

func click(button: BaseButton) -> void:
	if button == null or not button.is_visible_in_tree() or button.disabled:
		check(false, "clickable button")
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
	up.pressed = false
	Input.parse_input_event(up)

func shot(name: String) -> void:
	await frames(4)
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	var path := out_dir.path_join(name + ".png")
	var result := img.save_png(path)
	check(result == OK and img.get_width() > 0, "saved " + name)
	print("SHOT ", path, " ", img.get_width(), "x", img.get_height())

func set_window(w: int, h: int, scale: float, menu: MainMenu) -> void:
	DisplayServer.window_set_size(Vector2i(w, h))
	root.size = Vector2i(w, h)
	SettingsManager.ui_scale = scale
	SettingsManager.apply_ui_scale()
	await frames(8)
	menu.apply_layout(root.get_visible_rect().size)
	await frames(8)

func _run() -> void:
	DisplayServer.window_set_size(Vector2i(1280, 720))
	root.size = Vector2i(1280, 720)
	SettingsManager.load_settings()
	SettingsManager.ui_scale = 1.0
	SettingsManager.reduce_motion = true
	SettingsManager.graphics_tier = 1
	SettingsManager.set_selected_vehicle(0)
	for i in range(VehicleCatalog.get_count()):
		SettingsManager.reset_vehicle_customization(i, false)
	SettingsManager.apply_ui_scale()
	var menu := (load("res://scenes/ui/main_menu.tscn") as PackedScene).instantiate() as MainMenu
	root.add_child(menu)
	await frames(20)
	menu.open_garage(1)
	await frames(14)
	var panel := menu.find_child("VehicleCustomizationPanel", true, false) as VehicleCustomizationPanel
	check(panel != null and panel.is_visible_in_tree(), "studio opens")
	check(bool(panel.get("_is_gallery")), "initial gallery")
	await shot("01_desktop_appearance_cards")
	var appearance := panel.find_child("AppearanceCategoryTabs", true, false) as SettingsPanel.Segmented
	click(appearance.get_button(0))
	await frames(8)
	check(not bool(panel.get("_is_gallery")), "paint card opens dedicated editor")
	click(panel.find_child("PaintSwatch7", true, false) as Button)
	await frames(8)
	check(int(SettingsManager.get_vehicle_customization(0)["paint_index"]) == 7, "blue paint applied")
	await shot("02_desktop_paint_editor")
	click(panel.find_child("StudioCardsBackButton", true, false) as Button)
	await frames(6)
	check(bool(panel.get("_is_gallery")), "back to cards")
	await shot("03_desktop_cards_after_paint")
	var modes := panel.find_child("CustomizationSubTabs", true, false) as SettingsPanel.Segmented
	click(modes.get_button(1))
	await frames(6)
	await shot("04_desktop_tuning_cards")
	var tuning := panel.find_child("TuningCategoryTabs", true, false) as SettingsPanel.Segmented
	click(tuning.get_button(0))
	await frames(6)
	check(not bool(panel.get("_is_gallery")), "engine card opens")
	click((panel.find_child("EngineTuneSegmented", true, false) as SettingsPanel.Segmented).get_button(2))
	await frames(6)
	check(int(SettingsManager.get_vehicle_customization(0)["engine_level"]) == 2, "engine stage selected")
	await shot("05_desktop_engine_editor")
	click(panel.find_child("CustomResetButton", true, false) as Button)
	await frames(6)
	check((panel.find_child("ResetConfirmation", true, false) as Control).visible, "guarded reset")
	await shot("06_desktop_reset_confirmation")
	click(panel.find_child("CustomResetCancel", true, false) as Button)
	await frames(6)
	check(int(SettingsManager.get_vehicle_customization(0)["engine_level"]) == 2, "cancel retains tuning")
	# Capture the remaining real editors individually, not fabricated variants.
	var detail_shots := [
		[0, 1, "11_desktop_material_editor"],
		[0, 2, "12_desktop_rim_editor"],
		[0, 3, "13_desktop_height_editor"],
		[1, 1, "14_desktop_brake_editor"],
		[1, 2, "15_desktop_suspension_editor"],
		[1, 3, "16_desktop_grip_editor"],
	]
	for detail in detail_shots:
		var group := int(detail[0])
		var category := int(detail[1])
		panel.select_sub_tab(group)
		await frames(4)
		var nav := panel.find_child("AppearanceCategoryTabs" if group == 0 else "TuningCategoryTabs", true, false) as SettingsPanel.Segmented
		click(nav.get_button(category))
		await frames(6)
		check(not bool(panel.get("_is_gallery")), "detail editor " + str(detail[2]))
		await shot(str(detail[2]))
	panel.show_category_gallery(false)
	panel.select_sub_tab(0)
	await set_window(844, 390, 1.2, menu)
	check(bool(panel.get("_is_gallery")), "phone-sized gallery")
	await shot("07_844x390_scale120_cards")
	click((panel.find_child("AppearanceCategoryTabs", true, false) as SettingsPanel.Segmented).get_button(0))
	await frames(6)
	check(not bool(panel.get("_is_gallery")), "phone-sized paint editor")
	await shot("08_844x390_scale120_paint")
	panel.show_category_gallery(false)
	await frames(4)
	click((panel.find_child("AppearanceCategoryTabs", true, false) as SettingsPanel.Segmented).get_button(1))
	await frames(6)
	check(not bool(panel.get("_is_gallery")), "phone-sized material editor")
	await shot("17_844x390_scale120_material")
	panel.show_category_gallery(false)
	await set_window(480, 216, 1.5, menu)
	await shot("09_480x216_scale150_cards")
	var rail := panel.find_child("StudioCategoryRail", true, false) as ScrollContainer
	var tiny_paint := (panel.find_child("AppearanceCategoryTabs", true, false) as SettingsPanel.Segmented).get_button(0)
	rail.ensure_control_visible(tiny_paint)
	await frames(4)
	click(tiny_paint)
	await frames(6)
	check(not bool(panel.get("_is_gallery")), "tiny paint editor")
	var tiny_choice := root.gui_get_focus_owner()
	var tiny_scroll := panel.find_child("AppearancePaintCardScroll", true, false) as ScrollContainer
	var selected_rect := tiny_choice.get_global_rect() if tiny_choice != null else Rect2()
	var clip_rect := tiny_scroll.get_global_rect()
	check(tiny_choice != null and selected_rect.position.y >= clip_rect.position.y - 1.5 and selected_rect.end.y <= clip_rect.end.y + 1.5, "tiny selected choice fully visible")
	await shot("10_480x216_scale150_paint")
	menu.queue_free()
	await frames(5)
	print("CARD CAPTURE RESULT: ", failures, " failed checks")
	quit(0 if failures == 0 else 1)
