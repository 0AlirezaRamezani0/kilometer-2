extends SceneTree

## Fresh source-rendered customization screenshots (not an exported build).
## Run with an isolated XDG_DATA_HOME and XDG_CONFIG_HOME:
## xvfb-run -a -s "-screen 0 1920x1080x24" godot --path . --rendering-driver opengl3 \
##   --script res://qa/capture_customization.gd -- --out=/absolute/dir
## Captures are real Godot viewport frames. Initial and phone-sized edits use
## synthetic pointer events mapped from logical Controls to rendered pixels.

var _out := ""
var _errors := 0

func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.substr(6)
	if _out.is_empty():
		push_error("Pass -- --out=/absolute/directory")
		quit(2)
		return
	DirAccess.make_dir_recursive_absolute(_out)
	await _run()
	print("CUSTOMIZATION CAPTURE COMPLETE; checks failed: ", _errors)
	quit(1 if _errors > 0 else 0)

func _frames(n: int) -> void:
	for _i in range(n):
		await process_frame

func _check(ok: bool, what: String) -> void:
	if not ok:
		_errors += 1
		push_error("capture check failed: " + what)
	else:
		print("CHECK ", what)

func _shot(file_name: String) -> void:
	await _frames(3)
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var path := _out.path_join(file_name + ".png")
	var err := image.save_png(path)
	print("SHOT ", path, " ", image.get_width(), "x", image.get_height(), " err=", err)
	_check(err == OK, "saved " + file_name)

## A rendered-pixel check complements AABB geometry: the blue vehicle must
## actually be visible above the dock, not merely project there behind a floor.
func _check_blue_preview(menu: MainMenu, panel: Control, label: String) -> void:
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var header := menu.find_child("StudioTopNav", true, false) as Control
	var t := root.get_final_transform()
	var top := clampi(roundi((t * Vector2(0, header.get_global_rect().end.y)).y), 0, image.get_height())
	var bottom := clampi(roundi((t * Vector2(0, panel.get_global_rect().position.y)).y), top, image.get_height())
	var count := 0
	for y in range(top, bottom):
		for x in range(roundi(image.get_width() * 0.20), roundi(image.get_width() * 0.80)):
			var c := image.get_pixel(x, y)
			if c.b > 0.255 and c.b > c.r * 1.4 and c.b > c.g * 1.2:
				count += 1
	_check(count >= 100, label + " (blue pixels=" + str(count) + ")")

func _size(w: int, h: int, scale: float) -> void:
	SettingsManager.ui_scale = scale
	SettingsManager.apply_ui_scale()
	DisplayServer.window_set_size(Vector2i(w, h))
	root.size = Vector2i(w, h)
	await _frames(8)

## Input events use physical viewport positions; Control rects are logical.
func _click(control: BaseButton) -> void:
	if control == null or not control.is_visible_in_tree() or control.disabled:
		_check(false, "clickable control exists")
		return
	var pos := root.get_final_transform() * control.get_global_rect().get_center()
	var motion := InputEventMouseMotion.new()
	motion.position = pos
	motion.global_position = pos
	Input.parse_input_event(motion)
	var down := InputEventMouseButton.new()
	down.position = pos
	down.global_position = pos
	down.button_index = MOUSE_BUTTON_LEFT
	down.pressed = true
	Input.parse_input_event(down)
	var up := InputEventMouseButton.new()
	up.position = pos
	up.global_position = pos
	up.button_index = MOUSE_BUTTON_LEFT
	up.pressed = false
	Input.parse_input_event(up)

func _run() -> void:
	SettingsManager.load_settings()
	SettingsManager.reduce_motion = true
	SettingsManager.graphics_tier = 1
	SettingsManager.set_selected_vehicle(0)
	for i in range(VehicleCatalog.get_count()):
		SettingsManager.reset_vehicle_customization(i, false)
	await _size(1280, 720, 1.0)
	var menu := (load("res://scenes/ui/main_menu.tscn") as PackedScene).instantiate() as MainMenu
	root.add_child(menu)
	await _frames(35)
	menu.open_garage(1)
	await _frames(16)
	var panel := menu.find_child("VehicleCustomizationPanel", true, false) as VehicleCustomizationPanel
	_check(panel != null and panel.is_visible_in_tree(), "workbench open")
	await _shot("01_1280x720_factory_paint")

	_click(panel.find_child("PaintSwatch7", true, false) as Button)
	await _frames(7)
	_check(int(SettingsManager.get_vehicle_customization(0)["paint_index"]) == 7, "blue paint applied by pointer")
	await _shot("02_1280x720_blue_live_preview")

	var categories := panel.find_child("AppearanceCategoryTabs", true, false) as SettingsPanel.Segmented
	_click(categories.get_button(1))
	await _frames(4)
	_click((panel.find_child("FinishSegmented", true, false) as SettingsPanel.Segmented).get_button(2))
	_click((panel.find_child("TintSegmented", true, false) as SettingsPanel.Segmented).get_button(3))
	await _frames(5)
	_check(int(SettingsManager.get_vehicle_customization(0)["finish_index"]) == 2 and int(SettingsManager.get_vehicle_customization(0)["tint_index"]) == 3, "matte and tint applied")
	await _shot("03_1280x720_finish_and_glass")

	_click(categories.get_button(2))
	await _frames(4)
	_click(panel.find_child("RimSwatch4", true, false) as Button)
	await _frames(5)
	_check(int(SettingsManager.get_vehicle_customization(0)["rim_index"]) == 4, "gold rims applied")
	await _shot("04_1280x720_gold_rims")

	_click(categories.get_button(3))
	await _frames(4)
	_click((panel.find_child("RideHeightSegmented", true, false) as SettingsPanel.Segmented).get_button(1))
	await _frames(5)
	_check(int(SettingsManager.get_vehicle_customization(0)["ride_height_index"]) == 1, "sport ride height applied")
	await _shot("05_1280x720_ride_height")

	_click((panel.find_child("CustomizationSubTabs", true, false) as SettingsPanel.Segmented).get_button(1))
	await _frames(4)
	_click((panel.find_child("EngineTuneSegmented", true, false) as SettingsPanel.Segmented).get_button(2))
	await _frames(5)
	_check(int(SettingsManager.get_vehicle_customization(0)["engine_level"]) == 2, "stage two engine applied")
	await _shot("06_1280x720_engine_tuning")

	_click(panel.find_child("CustomResetButton", true, false) as Button)
	await _frames(3)
	_check((panel.find_child("ResetConfirmation", true, false) as Control).visible, "reset confirmation shown")
	await _shot("07_1280x720_reset_confirmation")
	_click(panel.find_child("CustomResetCancel", true, false) as Button)
	await _frames(3)
	_check(int(SettingsManager.get_vehicle_customization(0)["engine_level"]) == 2, "cancel retains changes")

	panel.select_sub_tab(0)
	panel.call("_select_visual_category", 0)
	(panel.find_child("PaintSwatch7", true, false) as Button).grab_focus()
	await _size(844, 390, 1.2)
	await _frames(10)
	_click(panel.find_child("PaintSwatch5", true, false) as Button)
	await _frames(3)
	_check(int(SettingsManager.get_vehicle_customization(0)["paint_index"]) == 5, "phone pointer applies red")
	_click(panel.find_child("PaintSwatch7", true, false) as Button)
	await _frames(3)
	_check(int(SettingsManager.get_vehicle_customization(0)["paint_index"]) == 7, "phone pointer reapplies blue")
	(panel.find_child("PaintSwatch7", true, false) as Button).grab_focus()
	await _shot("08_844x390_scale120_paint")
	_click((panel.find_child("CustomizationSubTabs", true, false) as SettingsPanel.Segmented).get_button(1))
	await _frames(4)
	_click((panel.find_child("TuningCategoryTabs", true, false) as SettingsPanel.Segmented).get_button(0))
	await _frames(4)
	var phone_engine := panel.find_child("EngineTuneSegmented", true, false) as SettingsPanel.Segmented
	_click(phone_engine.get_button(3))
	await _frames(3)
	_check(int(SettingsManager.get_vehicle_customization(0)["engine_level"]) == 3, "phone pointer changes engine")
	_click(phone_engine.get_button(2))
	await _frames(3)
	_check(int(SettingsManager.get_vehicle_customization(0)["engine_level"]) == 2, "phone pointer restores engine stage two")
	phone_engine.get_button(2).grab_focus()
	await _shot("09_844x390_scale120_engine")
	_click(panel.find_child("CustomResetButton", true, false) as Button)
	await _frames(3)
	_check((panel.find_child("ResetConfirmation", true, false) as Control).visible, "phone pointer opens reset confirmation")
	await _shot("10_844x390_scale120_reset_confirmation")
	_click(panel.find_child("CustomResetCancel", true, false) as Button)
	await _frames(3)
	_check(int(SettingsManager.get_vehicle_customization(0)["engine_level"]) == 2, "phone reset cancel preserves changes")

	panel.select_sub_tab(0)
	panel.call("_select_visual_category", 1)
	(panel.find_child("FinishSegmented", true, false) as SettingsPanel.Segmented).get_button(2).grab_focus()
	await _size(1280, 720, 1.5)
	await _frames(8)
	await _shot("11_1280x720_scale150_material")

	await _size(1280, 720, 1.0)
	menu.set_garage_tab(0)
	await _frames(5)
	(menu.find_child("VehicleThumb1", true, false) as Button).pressed.emit()
	await _frames(12)
	_check(SettingsManager.selected_vehicle_index == 1, "second car selected")
	menu.set_garage_tab(1)
	await _frames(8)
	panel.select_sub_tab(0)
	panel.call("_select_visual_category", 0)
	await _frames(4)
	_click(panel.find_child("PaintSwatch5", true, false) as Button)
	await _frames(12)
	_check(int(SettingsManager.get_vehicle_customization(1)["paint_index"]) == 5, "second car red paint applied")
	await _shot("12_1280x720_tara_red")

	# Compact window: swatches wrap; the first row stays fully tappable.
	menu.set_garage_tab(0)
	await _frames(3)
	(menu.find_child("VehicleThumb0", true, false) as Button).pressed.emit()
	await _frames(4)
	menu.set_garage_tab(1)
	panel.select_sub_tab(0)
	panel.call("_select_visual_category", 0)
	await _size(640, 360, 1.2)
	await _frames(6)
	var paint_scroll := panel.find_child("AppearancePaintCardScroll", true, false) as ScrollContainer
	var first_paint := panel.find_child("PaintSwatch0", true, false) as Button
	paint_scroll.ensure_control_visible(first_paint)
	await _frames(4)
	_check((panel.find_child("PaintSwatchGrid", true, false) as GridContainer).columns < VehicleCustomization.PAINT_PRESETS.size(), "640px swatches reflow")
	await _shot("13_640x360_scale120_wrapped_paint")
	await _check_blue_preview(menu, panel, "640px blue vehicle actually rendered")

	# Very narrow / high scale: the navigation becomes two rows and material
	# groups stack; focused lower controls scroll completely into the card.
	await _size(512, 320, 1.5)
	panel.select_sub_tab(0)
	panel.call("_select_visual_category", 0)
	await _frames(6)
	paint_scroll.ensure_control_visible(first_paint)
	await _frames(4)
	_check(bool(panel.get("_split_navigation")), "512px navigation reflows into two rows")
	await _shot("14_512x320_scale150_two_row_navigation")
	await _check_blue_preview(menu, panel, "512px blue vehicle actually rendered")
	var narrow_categories := panel.find_child("AppearanceCategoryTabs", true, false) as SettingsPanel.Segmented
	_click(narrow_categories.get_button(1))
	await _frames(5)
	var narrow_finish := panel.find_child("FinishSegmented", true, false) as SettingsPanel.Segmented
	var narrow_tint := panel.find_child("TintSegmented", true, false) as SettingsPanel.Segmented
	var material_scroll := panel.find_child("AppearanceFinishCardScroll", true, false) as ScrollContainer
	var material_columns := panel.find_child("MaterialColumns", true, false) as BoxContainer
	_check(material_columns.vertical, "512px material and tint stack")
	material_scroll.ensure_control_visible(narrow_finish.get_button(2))
	await _frames(4)
	await _shot("15_512x320_scale150_finish")
	material_scroll.ensure_control_visible(narrow_tint.get_button(3))
	await _frames(3)
	narrow_tint.get_button(3).grab_focus()
	await _frames(4)
	material_scroll.ensure_control_visible(narrow_tint.get_button(3))
	await _frames(4)
	var tint_rect := narrow_tint.get_button(3).get_global_rect()
	var scroll_rect := material_scroll.get_global_rect()
	_check(tint_rect.position.y >= scroll_rect.position.y - 1.0 and tint_rect.end.y <= scroll_rect.end.y + 1.0, "512px scrolled tint fully visible")
	await _shot("16_512x320_scale150_scrolled_tint")

	await _size(960, 720, 1.0)
	panel.select_sub_tab(0)
	panel.call("_select_visual_category", 0)
	await _frames(7)
	paint_scroll.ensure_control_visible(first_paint)
	await _frames(3)
	await _shot("17_960x720_scale100_four_by_three")
	await _check_blue_preview(menu, panel, "4:3 blue vehicle actually rendered")

	# Fresh individual examples for the rest of the six-car fleet.
	await _size(1280, 720, 1.0)
	var names := ["megan", "pride132", "quick", "samand"]
	var paints := [6, 7, 10, 11]
	for index in range(2, VehicleCatalog.get_count()):
		menu.set_garage_tab(0)
		await _frames(4)
		(menu.find_child("VehicleThumb%d" % index, true, false) as Button).pressed.emit()
		await _frames(7)
		menu.set_garage_tab(1)
		panel.select_sub_tab(0)
		panel.call("_select_visual_category", 0)
		await _frames(5)
		var paint_index: int = paints[index - 2]
		var choice := panel.find_child("PaintSwatch%d" % paint_index, true, false) as Button
		paint_scroll.ensure_control_visible(choice)
		await _frames(3)
		_click(choice)
		await _frames(6)
		_check(SettingsManager.selected_vehicle_index == index and int(SettingsManager.get_vehicle_customization(index)["paint_index"]) == paint_index, "fleet vehicle %d configured by pointer" % index)
		await _shot("%02d_1280x720_%s" % [18 + index - 2, names[index - 2]])
	menu.queue_free()
	await _frames(4)
