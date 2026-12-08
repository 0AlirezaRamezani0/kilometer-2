extends SceneTree

## v0.3.5 regression: contained focus ink, real option reflow, rendered-pixel
## spacing, viewport clipping and pointer/keyboard reachability. Window sizes
## are simulations and are not a substitute for physical device testing.
var passed := 0
var failed := 0
var wrapped_groups := 0
var keyboard_checked := false

func _initialize() -> void:
	call_deferred("run")

func frames(n: int) -> void:
	for i in range(n):
		await process_frame

func check(ok: bool, label: String, detail: String = "") -> void:
	if ok:
		passed += 1
		print("  [PASS] ", label, " ", detail)
	else:
		failed += 1
		push_error("  [FAIL] " + label + " " + detail)

func within(inner: Rect2, outer: Rect2, tolerance: float = 1.1) -> bool:
	return inner.position.x >= outer.position.x - tolerance and inner.position.y >= outer.position.y - tolerance and inner.end.x <= outer.end.x + tolerance and inner.end.y <= outer.end.y + tolerance

func clipped_rect(control: Control) -> Rect2:
	var result := control.get_global_rect()
	var p := control.get_parent()
	while p != null:
		if p is Control and ((p as Control).clip_contents or p is ScrollContainer):
			result = result.intersection((p as Control).get_global_rect())
		p = p.get_parent()
	return result.intersection(Rect2(Vector2.ZERO, root.get_visible_rect().size))

func assert_no_visible_collisions(scene: Node, label: String, px: float) -> void:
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
			check(inter.size.x * px <= 1.0 or inter.size.y * px <= 1.0, label + "_no_visible_overlap", "%s <> %s overlap=%s" % [a.name, b.name, inter.size * px])

func audit_group(seg: SettingsPanel.Segmented, scroller: ScrollContainer, px: float, tag: String) -> void:
	check(seg != null and seg._flow != null, tag + "_wrap_container_exists")
	if seg == null or seg._flow == null: return
	var first_y := seg.get_button(0).get_global_rect().get_center().y
	var wraps := false
	for i in range(seg.item_count):
		var button := seg.get_button(i)
		scroller.ensure_control_visible(button)
		await frames(3)
		var rect := button.get_global_rect()
		check(within(rect, scroller.get_global_rect()), tag + "_choice_fully_reachable_" + str(i), "%s in %s" % [rect, scroller.get_global_rect()])
		# Native follow-focus runs separately from the preceding explicit ensure.
		# Check the focused state too, after both layout passes have settled.
		button.grab_focus()
		await frames(5)
		rect = button.get_global_rect()
		check(within(rect, scroller.get_global_rect()), tag + "_focus_fully_visible_" + str(i), "%s in %s" % [rect, scroller.get_global_rect()])
		check(button.size.x * px >= 43.9 and button.size.y * px >= 43.9, tag + "_target_" + str(i), str(button.size * px))
		var font := button.get_theme_font("font")
		var text_w := font.get_string_size(button.text, HORIZONTAL_ALIGNMENT_LEFT, -1, button.get_theme_font_size("font_size")).x
		var style_w := 0.0
		for state in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
			var st := button.get_theme_stylebox(state)
			if st != null: style_w = maxf(style_w, st.get_minimum_size().x)
		check(button.size.x + 1.0 >= text_w + style_w, tag + "_full_label_" + str(i))
		for j in range(i):
			var other := seg.get_button(j).get_global_rect()
			var dx := maxf(rect.position.x - other.end.x, other.position.x - rect.end.x)
			var dy := maxf(rect.position.y - other.end.y, other.position.y - rect.end.y)
			var gap := maxf(dx,dy) * px
			check(not rect.intersects(other) and gap >= 7.8, tag + "_spaced_%d_%d" % [j,i], "gap_px=%.2f" % gap)
		if absf(button.get_global_rect().get_center().y - seg.get_button(0).get_global_rect().get_center().y) > 1.0:
			wraps = true
	if wraps:
		wrapped_groups += 1
		# Compare focus paths after scroll has settled; all items are still in
		# the same coordinate space, even when a row is offscreen.
		await frames(4)
		if not keyboard_checked:
			var first := seg.get_button(0)
			var below := first.get_node_or_null(first.focus_neighbor_bottom) as Control
			if below != null and below != first and seg._buttons.has(below) and below.get_global_rect().get_center().y > first.get_global_rect().get_center().y + 1.0:
				first.grab_focus()
				await frames(2)
				var e := InputEventAction.new()
				e.action = "ui_down"
				e.pressed = true
				Input.parse_input_event(e)
				e = InputEventAction.new()
				e.action = "ui_down"
				e.pressed = false
				Input.parse_input_event(e)
				await frames(3)
				check(root.gui_get_focus_owner() == below, tag + "_keyboard_down_to_next_row")
				keyboard_checked = true

func run() -> void:
	print("=== UI v0.3.5 FOCUS AND SPACING ===")
	var ring := UiTheme.focus_ring(6)
	check(not ring.draw_center and ring.border_width_top >= 3 and ring.border_color == UiTheme.COLOR_FOCUS, "focus_remains_visible_and_distinct")
	for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		check(ring.get_expand_margin(side) <= -3.0, "focus_is_inset_side_" + str(side), str(ring.get_expand_margin(side)))
	SettingsManager.load_settings()
	var old_scale := SettingsManager.ui_scale
	var old_motion := SettingsManager.reduce_motion
	SettingsManager.reduce_motion = true
	SettingsManager.set_selected_vehicle(0)
	SettingsManager.reset_vehicle_customization(0,false)
	root.size = Vector2i(1280,720)
	await frames(3)
	var menu := (load("res://scenes/ui/main_menu.tscn") as PackedScene).instantiate() as MainMenu
	root.add_child(menu)
	await frames(8)
	menu.open_garage(1)
	await frames(8)
	var panel := menu.find_child("VehicleCustomizationPanel",true,false) as VehicleCustomizationPanel
	var specs := [[0,1,["FinishSegmented","TintSegmented"]],[0,3,["RideHeightSegmented"]],[1,0,["EngineTuneSegmented"]],[1,1,["BrakeTuneSegmented"]],[1,2,["SuspensionTuneSegmented"]],[1,3,["GripTuneSegmented"]]]
	for c in [[1280,720,1.0],[844,390,1.2],[640,360,1.5],[480,270,1.5],[480,216,1.5],[360,240,1.5]]:
		root.size=Vector2i(c[0],c[1])
		SettingsManager.ui_scale=c[2]
		SettingsManager.apply_ui_scale()
		await frames(4)
		menu.apply_layout(root.get_visible_rect().size)
		await frames(6)
		var px := float(root.size.y)/root.get_visible_rect().size.y
		var prefix := "%dx%d_%d" % [c[0],c[1],roundi(float(c[2])*100)]
		var header := menu.find_child("StudioTopNav",true,false) as Control
		check(not header.get_global_rect().intersects(panel.get_global_rect()), prefix + "_header_dock_separate")
		for s in specs:
			panel.select_sub_tab(s[0])
			panel.open_editor(s[0],s[1])
			await frames(7)
			var views: Array = panel.get("_visual_views") if int(s[0]) == 0 else panel.get("_tuning_views")
			var view := views[int(s[1])] as Control
			var scroll := view.find_child(str(view.name)+"Scroll",true,false) as ScrollContainer
			for name in s[2]:
				var seg := panel.find_child(name,true,false) as SettingsPanel.Segmented
				await audit_group(seg,scroll,px,prefix+"_"+str(name))
			assert_no_visible_collisions(menu,prefix+"_e%d_%d" % [s[0],s[1]],px)
		panel.show_category_gallery(false)
		await frames(3)
	check(wrapped_groups > 0,"exercises_real_multirow_reflow",str(wrapped_groups))
	check(keyboard_checked,"wrapped_keyboard_route_exercised")
	# Reproduce a real state transition: a previously scrolled material editor
	# is reopened after shrinking the window, then another option receives focus.
	# Measuring only before focus misses a late native scroll update.
	panel.show_category_gallery(false)
	root.size=Vector2i(480,270)
	SettingsManager.ui_scale=1.5
	SettingsManager.apply_ui_scale()
	await frames(6)
	menu.apply_layout(root.get_visible_rect().size)
	panel.select_sub_tab(1)
	panel.open_editor(1,2)
	await frames(8)
	panel.show_category_gallery(false)
	root.size=Vector2i(480,216)
	await frames(6)
	menu.apply_layout(root.get_visible_rect().size)
	panel.select_sub_tab(0)
	panel.open_editor(0,1)
	await frames(8)
	var tint := panel.find_child("TintSegmented",true,false) as SettingsPanel.Segmented
	var material_scroll := panel.find_child("AppearanceFinishCardScroll",true,false) as ScrollContainer
	material_scroll.ensure_control_visible(tint.get_button(3))
	tint.get_button(3).grab_focus()
	await frames(8)
	check(within(tint.get_button(3).get_global_rect(),material_scroll.get_global_rect()),"focused_choice_not_clipped_after_resize", "%s in %s scroll=%d" % [tint.get_button(3).get_global_rect(),material_scroll.get_global_rect(),material_scroll.scroll_vertical])
	# A resize with unchanged focus must also keep that same control reachable.
	root.size=Vector2i(640,360)
	await frames(6)
	menu.apply_layout(root.get_visible_rect().size)
	await frames(6)
	root.size=Vector2i(480,216)
	await frames(6)
	menu.apply_layout(root.get_visible_rect().size)
	await frames(6)
	check(root.gui_get_focus_owner() == tint.get_button(3) and within(tint.get_button(3).get_global_rect(),material_scroll.get_global_rect()),"same_focus_remains_visible_after_resize", "%s in %s" % [tint.get_button(3).get_global_rect(),material_scroll.get_global_rect()])
	# Shared SettingsPanel also uses wrapping rows; no loss of its 5 tabs.
	menu.close_garage()
	root.size=Vector2i(480,270)
	SettingsManager.ui_scale=1.5
	SettingsManager.apply_ui_scale()
	await frames(5)
	menu.apply_layout(root.get_visible_rect().size)
	var entry := menu.find_child("MenuSettingsButton",true,false) as Button
	entry.pressed.emit()
	await frames(8)
	var settings := menu._settings_panel
	var settings_px := float(root.size.y)/root.get_visible_rect().size.y
	for tab in range(settings.tab_count()):
		settings.call("_select_tab",tab)
		await frames(4)
		assert_no_visible_collisions(settings,"settings_tab_"+str(tab),settings_px)
	check(settings._gfx_option._flow != null and settings._steer_option._flow != null,"settings_choice_groups_reflow")
	settings.close_button.pressed.emit()
	menu.queue_free()
	await frames(3)
	SettingsManager.ui_scale=old_scale
	SettingsManager.reduce_motion=old_motion
	SettingsManager.apply_ui_scale()
	print("=== UI v0.3.5 SUMMARY: %d passed, %d failed; wrapped=%d ===" % [passed,failed,wrapped_groups])
	quit(1 if failed else 0)
