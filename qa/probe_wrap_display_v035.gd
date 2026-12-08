extends SceneTree
func _initialize() -> void: call_deferred("run")
func frames(n: int) -> void:
	for i in range(n): await process_frame
func run() -> void:
	SettingsManager.load_settings(); SettingsManager.ui_scale=1.5; SettingsManager.reduce_motion=true; SettingsManager.graphics_tier=1;SettingsManager.set_selected_vehicle(0);SettingsManager.reset_vehicle_customization(0,false);SettingsManager.apply_ui_scale()
	root.size=Vector2i(640,360);await frames(3)
	var menu := (load("res://scenes/ui/main_menu.tscn") as PackedScene).instantiate() as MainMenu
	root.add_child(menu);await frames(8);menu.open_garage(1);await frames(8)
	var panel:=menu.find_child("VehicleCustomizationPanel",true,false) as VehicleCustomizationPanel
	for c in [[640,360],[640,400],[640,480],[600,480],[520,480],[480,480],[480,360],[360,480]]:
		panel.show_category_gallery(false);root.size=Vector2i(c[0],c[1]);await frames(5);menu.apply_layout(root.get_visible_rect().size);await frames(5);panel.open_editor(1,0);await frames(8)
		var seg:=panel.find_child("EngineTuneSegmented",true,false) as SettingsPanel.Segmented
		var scroll:=panel.find_child("TuningCard0Scroll",true,false) as ScrollContainer
		var first:=seg.get_button(0).get_global_rect();var last:=seg.get_button(seg.item_count-1).get_global_rect()
		var content_top:=minf(first.position.y,last.position.y);var content_end:=maxf(first.end.y,last.end.y)
		print("WRAP_CASE ",c," wrapped=",absf(first.position.y-last.position.y)>1.0," choices_span=",content_end-content_top," scroll_h=",scroll.size.y," scroll=",scroll.get_global_rect()," first=",first," last=",last)
	menu.queue_free();await frames(3);quit()
