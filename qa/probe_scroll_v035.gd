extends SceneTree
func _initialize() -> void: call_deferred("run")
func frames(n: int) -> void:
	for i in range(n): await process_frame
func report(label: String, button: Control, scroll: ScrollContainer, panel: Control) -> void:
	var sb := scroll.get_v_scroll_bar()
	print("PROBE ",label," button=",button.get_global_rect()," scroll=",scroll.get_global_rect()," panel=",panel.get_global_rect()," val=",scroll.scroll_vertical," max=",sb.max_value," page=",sb.page," bar=",sb.visible," ancestors:")
	var p := button.get_parent()
	while p != null and p != scroll:
		if p is Control: print(" ",p.name," rect=",(p as Control).get_global_rect()," clip=",(p as Control).clip_contents)
		p=p.get_parent()
func run() -> void:
	DisplayServer.window_set_size(Vector2i(480,216)); root.size=Vector2i(480,216)
	SettingsManager.load_settings(); SettingsManager.ui_scale=1.5;SettingsManager.reduce_motion=true;SettingsManager.graphics_tier=1;SettingsManager.set_selected_vehicle(0);SettingsManager.reset_vehicle_customization(0,false);SettingsManager.apply_ui_scale()
	var menu := (load("res://scenes/ui/main_menu.tscn") as PackedScene).instantiate() as MainMenu
	root.add_child(menu);await frames(18);menu.open_garage(1);await frames(12)
	var panel:=menu.find_child("VehicleCustomizationPanel",true,false) as VehicleCustomizationPanel
	panel.select_sub_tab(0);panel.open_editor(0,1);await frames(12)
	var seg:=panel.find_child("TintSegmented",true,false) as SettingsPanel.Segmented
	var scroll:=panel.find_child("AppearanceFinishCardScroll",true,false) as ScrollContainer
	var b:=seg.get_button(3)
	report("BEFORE",b,scroll,panel)
	scroll.ensure_control_visible(b);await frames(6);report("AFTER_ENSURE",b,scroll,panel)
	b.grab_focus();await frames(8);report("AFTER_FOCUS",b,scroll,panel)
	scroll.ensure_control_visible(b);await frames(8);report("AFTER_ENSURE_AGAIN",b,scroll,panel)
	menu.queue_free();await frames(3);quit()
