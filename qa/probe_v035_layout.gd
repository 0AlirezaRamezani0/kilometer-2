extends SceneTree

## Diagnostic only: reports actual clipped interactive-rect collisions in Studio.
## Run with the isolated Godot --headless profile; no screenshots are fabricated.
var collision_count := 0
var min_gap := INF

func _initialize() -> void:
	call_deferred("run")

func frames(n: int) -> void:
	for i in range(n):
		await process_frame

func clipped_rect(control: Control) -> Rect2:
	var result := control.get_global_rect()
	var p := control.get_parent()
	while p != null:
		if p is Control and ((p as Control).clip_contents or p is ScrollContainer):
			result = result.intersection((p as Control).get_global_rect())
		p = p.get_parent()
	return result.intersection(Rect2(Vector2.ZERO, root.get_visible_rect().size))

func scan(scene: Node, tag: String, scale: float) -> void:
	var nodes := scene.find_children("*", "BaseButton", true, false)
	for i in range(nodes.size()):
		var a := nodes[i] as BaseButton
		if not a.is_visible_in_tree(): continue
		var ar := clipped_rect(a)
		if ar.size.x < 1.0 or ar.size.y < 1.0: continue
		for j in range(i + 1, nodes.size()):
			var b := nodes[j] as BaseButton
			if not b.is_visible_in_tree() or a.is_ancestor_of(b) or b.is_ancestor_of(a): continue
			var br := clipped_rect(b)
			if br.size.x < 1.0 or br.size.y < 1.0: continue
			var inter := ar.intersection(br)
			if inter.size.x * scale > 1.0 and inter.size.y * scale > 1.0:
				collision_count += 1
				print("OVERLAP ",tag," ",a.get_path()," | ",b.get_path()," area_px=",inter.size*scale)
	for n in nodes:
		var b := n as BaseButton
		if not b.is_visible_in_tree() or not b is Button: continue
		var style := (b as Button).get_theme_stylebox("focus")
		if style is StyleBoxFlat and (style as StyleBoxFlat).get_expand_margin(SIDE_LEFT) > 0:
			print("OUTSIDE_FOCUS ",tag," ",b.get_path()," expand=",(style as StyleBoxFlat).get_expand_margin(SIDE_LEFT))
			break
	for seg in scene.find_children("*", "", true, false):
		if not seg is SettingsPanel.Segmented or not (seg as Control).is_visible_in_tree(): continue
		var s := seg as SettingsPanel.Segmented
		for i in range(s.item_count):
			var a := clipped_rect(s.get_button(i))
			if a.size.x < 1 or a.size.y < 1: continue
			for j in range(i + 1,s.item_count):
				var b := clipped_rect(s.get_button(j))
				if b.size.x < 1 or b.size.y < 1: continue
				var dx := maxf(a.position.x-b.end.x,b.position.x-a.end.x)
				var dy := maxf(a.position.y-b.end.y,b.position.y-a.end.y)
				if dy < 0 and dx >= 0: min_gap = minf(min_gap,dx*scale)
				if dx < 0 and dy >= 0: min_gap = minf(min_gap,dy*scale)

func run() -> void:
	SettingsManager.load_settings()
	SettingsManager.reduce_motion = true
	SettingsManager.set_selected_vehicle(0)
	root.size = Vector2i(1280,720)
	await frames(2)
	var menu := (load("res://scenes/ui/main_menu.tscn") as PackedScene).instantiate() as MainMenu
	root.add_child(menu)
	await frames(8)
	menu.open_garage(1)
	await frames(8)
	var panel := menu.find_child("VehicleCustomizationPanel",true,false) as VehicleCustomizationPanel
	for c in [[1280,720,1.0],[844,390,1.2],[720,320,1.5],[480,270,1.5],[480,216,1.5],[360,240,1.5]]:
		root.size=Vector2i(c[0],c[1])
		SettingsManager.ui_scale=c[2]
		SettingsManager.apply_ui_scale()
		await frames(4)
		menu.apply_layout(root.get_visible_rect().size)
		await frames(6)
		var scale := float(root.size.y)/root.get_visible_rect().size.y
		for group in range(2):
			panel.select_sub_tab(group)
			await frames(3)
			scan(menu,"%dx%d_%d_g%d" % [c[0],c[1],roundi(c[2]*100),group],scale)
			for category in range(4):
				panel.open_editor(group,category)
				await frames(5)
				scan(menu,"%dx%d_%d_e%d-%d" % [c[0],c[1],roundi(c[2]*100),group,category],scale)
				panel.show_category_gallery(false)
				await frames(2)
	print("PROBE SUMMARY: overlaps=",collision_count," minimum_visible_group_gap_px=",min_gap)
	menu.queue_free()
	await frames(3)
	quit(0)
