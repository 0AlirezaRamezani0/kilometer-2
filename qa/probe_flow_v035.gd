extends SceneTree
func _initialize() -> void:
	call_deferred("run")
func run() -> void:
	var seg := SettingsPanel.Segmented.new()
	seg.size = Vector2(340, 200)
	root.add_child(seg)
	for txt in ["آلفا","دوم","سوم","چهارم","پنجم"]:
		seg.add_item(txt)
	var flow := HFlowContainer.new()
	flow.layout_direction = Control.LAYOUT_DIRECTION_RTL
	flow.add_theme_constant_override("h_separation",12)
	flow.add_theme_constant_override("v_separation",12)
	flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	seg.add_child(flow)
	for b in seg._buttons:
		b.custom_minimum_size = Vector2(130,48)
		b.reparent(flow)
	for w in [700,400,280]:
		seg.size=Vector2(w,150)
		for i in range(5): await process_frame
		print("WIDTH ",w," seg ",seg.size," min ",seg.get_combined_minimum_size()," flow ",flow.size," flowmin ",flow.get_combined_minimum_size())
		for b in seg._buttons: print("BUTTON ",b.position," ",b.size)
	seg.queue_free()
	await process_frame
	quit()
