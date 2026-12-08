extends SceneTree

## Evidence of a genuinely wrapped option group in the live v0.3.5 scene.
## Invoke with --out=/absolute/path; Xvfb is a simulated display, not a device.
var destination := ""
var failed := 0
func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="): destination=arg.substr(6)
	if destination.is_empty():
		push_error("Expected --out=/absolute/file.png")
		quit(2)
		return
	call_deferred("run")
func frames(n: int) -> void:
	for i in range(n): await process_frame
func check(ok: bool, what: String) -> void:
	if ok: print("CHECK ",what)
	else:
		failed+=1
		push_error("CAPTURE FAIL "+what)
func within(inner: Rect2, outer: Rect2) -> bool:
	return inner.position.y >= outer.position.y-1.0 and inner.end.y <= outer.end.y+1.0
func run() -> void:
	DisplayServer.window_set_size(Vector2i(640,480))
	root.size=Vector2i(640,480)
	SettingsManager.load_settings()
	SettingsManager.ui_scale=1.5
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
	panel.open_editor(1,0)
	await frames(12)
	var seg := panel.find_child("EngineTuneSegmented",true,false) as SettingsPanel.Segmented
	var scroll := panel.find_child("TuningCard0Scroll",true,false) as ScrollContainer
	var last := seg.get_button(seg.item_count-1)
	last.grab_focus()
	await frames(12)
	var first_rect := seg.get_button(0).get_global_rect()
	var last_rect := last.get_global_rect()
	var clip := scroll.get_global_rect()
	check(last_rect.position.y > first_rect.position.y+1.0,"options occupy separate rows")
	check(within(first_rect,clip) and within(last_rect,clip),"both wrapped rows visible")
	print("WRAP first=",first_rect," last=",last_rect," clip=",clip)
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	DirAccess.make_dir_recursive_absolute(destination.get_base_dir())
	check(image.save_png(destination)==OK,"image saved")
	print("SHOT ",destination," ",image.get_size())
	menu.queue_free()
	await frames(3)
	print("WRAPPED CAPTURE: %d failed" % failed)
	quit(1 if failed else 0)
