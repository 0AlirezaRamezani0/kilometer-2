extends SceneTree

## Focus/spacing captures from the actual running v0.3.5 scene.
## --out=/absolute/path; virtual Xvfb windows and simulated interaction only.
var out_dir := ""
var failures := 0
func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="): out_dir=arg.substr(6)
	if out_dir.is_empty():
		push_error("supply --out=/absolute/path")
		quit(2)
		return
	DirAccess.make_dir_recursive_absolute(out_dir)
	call_deferred("run")
func frames(n: int) -> void:
	for i in range(n): await process_frame
func check(ok: bool, text: String) -> void:
	if ok: print("CHECK ",text)
	else:
		failures += 1
		push_error("CAPTURE FAIL "+text)
func shot(name: String) -> void:
	await frames(4)
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var p := out_dir.path_join(name+".png")
	check(image.save_png(p)==OK and image.get_width()>0,"saved "+name)
	print("SHOT ",p," ",image.get_size())
func change_window(w: int, h: int, scale: float, menu: MainMenu) -> void:
	DisplayServer.window_set_size(Vector2i(w,h))
	root.size=Vector2i(w,h)
	SettingsManager.ui_scale=scale
	SettingsManager.apply_ui_scale()
	await frames(8)
	menu.apply_layout(root.get_visible_rect().size)
	await frames(8)
func run() -> void:
	DisplayServer.window_set_size(Vector2i(1280,720))
	root.size=Vector2i(1280,720)
	SettingsManager.load_settings()
	SettingsManager.ui_scale=1.0
	SettingsManager.reduce_motion=true
	SettingsManager.graphics_tier=1
	SettingsManager.set_selected_vehicle(0)
	SettingsManager.reset_vehicle_customization(0,false)
	SettingsManager.apply_ui_scale()
	var menu := (load("res://scenes/ui/main_menu.tscn") as PackedScene).instantiate() as MainMenu
	root.add_child(menu)
	await frames(18)
	menu.open_garage(1)
	await frames(12)
	var panel := menu.find_child("VehicleCustomizationPanel",true,false) as VehicleCustomizationPanel
	check(panel != null and panel.is_visible_in_tree(),"studio")
	var modes := panel.find_child("CustomizationSubTabs",true,false) as SettingsPanel.Segmented
	modes.get_button(0).grab_focus()
	await shot("01_desktop_gallery_focused")
	panel.open_editor(0,1)
	await frames(10)
	var finish := panel.find_child("FinishSegmented",true,false) as SettingsPanel.Segmented
	finish.get_button(0).grab_focus()
	await shot("02_desktop_material_focused")
	panel.show_category_gallery(false)
	await change_window(844,390,1.2,menu)
	panel.open_editor(0,1)
	await frames(10)
	finish.get_button(0).grab_focus()
	await shot("03_844x390_material")
	panel.show_category_gallery(false)
	await change_window(480,270,1.5,menu)
	panel.select_sub_tab(1)
	panel.open_editor(1,2)
	await frames(10)
	var suspension := panel.find_child("SuspensionTuneSegmented",true,false) as SettingsPanel.Segmented
	var scroll := panel.find_child("TuningSuspensionCardScroll",true,false) as ScrollContainer
	if scroll == null:
		var v: Array = panel.get("_tuning_views")
		var card := v[2] as Control
		scroll = card.find_child(str(card.name)+"Scroll",true,false) as ScrollContainer
	check(scroll != null,"suspension scroll")
	if scroll != null:
		scroll.ensure_control_visible(suspension.get_button(2))
		suspension.get_button(2).grab_focus()
		await frames(6)
		await shot("04_480x270_suspension_focused")
	panel.show_category_gallery(false)
	await change_window(480,216,1.5,menu)
	panel.select_sub_tab(0)
	panel.open_editor(0,1)
	await frames(10)
	var tint := panel.find_child("TintSegmented",true,false) as SettingsPanel.Segmented
	var material_scroll := panel.find_child("AppearanceFinishCardScroll",true,false) as ScrollContainer
	material_scroll.ensure_control_visible(tint.get_button(3))
	tint.get_button(3).grab_focus()
	await frames(6)
	var focused_bounds := tint.get_button(3).get_global_rect()
	var scroll_bounds := material_scroll.get_global_rect()
	check(focused_bounds.position.y >= scroll_bounds.position.y - 0.5 and focused_bounds.end.y <= scroll_bounds.end.y + 0.5, "focused tint fully visible in scroll")
	print("BEFORE_SHOT_05 button=",focused_bounds," scroll=",scroll_bounds," vertical=",material_scroll.scroll_vertical," root_rect=",root.get_visible_rect()," transform=",root.get_final_transform())
	await shot("05_480x216_tint_scrolled")
	print("AFTER_SHOT_05 button=",tint.get_button(3).get_global_rect()," scroll=",material_scroll.get_global_rect()," vertical=",material_scroll.scroll_vertical)
	menu.close_garage()
	await change_window(844,390,1.2,menu)
	var settings_btn := menu.find_child("MenuSettingsButton",true,false) as Button
	settings_btn.pressed.emit()
	await frames(10)
	menu._settings_panel.call("_select_tab",0)
	await frames(6)
	await shot("06_844x390_settings")
	menu._settings_panel.close_button.pressed.emit()
	menu.queue_free()
	await frames(3)
	print("V035 CAPTURE RESULT: %d failed checks" % failures)
	quit(1 if failures else 0)
