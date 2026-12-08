extends SceneTree

## Vehicle carousel — the garage car picker is one horizontal strip of card art that the player
## scrolls with a finger. This suite exists because the three defects the owner hit on a real
## phone are all invisible in a headless run unless they are asserted directly:
##
##   * a drag/wheel/arrow must scroll the strip without changing the selected car;
##   * a deliberate card tap/activation must still select that car;
##   * there must be no corner arrows, and no card may lose opacity at the edges.

const KIT := preload("res://qa/support/test_kit.gd")
const MENU_SCENE := "res://scenes/ui/main_menu.tscn"
const CARD_DIR := "res://assets/ui/vehicle_cards/"

var _kit: RefCounted = null


func _initialize() -> void:
	_kit = KIT.new()
	_run.call_deferred()


func _check(cond: bool, what: String, detail: String = "") -> void:
	_kit.check(cond, what, detail)


func _frames(n: int) -> void:
	for _i in range(n):
		await process_frame


# ------------------------------------------------------------------ input helpers
func _touch_down(car: Control, pos: Vector2) -> void:
	var ev := InputEventScreenTouch.new()
	ev.index = 0
	ev.pressed = true
	ev.position = pos
	car.feed_event(ev)


func _touch_move(car: Control, pos: Vector2, rel: Vector2) -> void:
	var ev := InputEventScreenDrag.new()
	ev.index = 0
	ev.position = pos
	ev.relative = rel
	car.feed_event(ev)


func _touch_up(car: Control, pos: Vector2) -> void:
	var ev := InputEventScreenTouch.new()
	ev.index = 0
	ev.pressed = false
	ev.position = pos
	car.feed_event(ev)


## A finger swipe of `total` pixels, spread over five events so the velocity is realistic.
func _swipe(car: Control, from: Vector2, total: float, steps: int = 5) -> void:
	_touch_down(car, from)
	var pos := from
	var step := total / float(steps)
	for _i in range(steps):
		pos.x += step
		# A real finger moves over several frames; without the spacing every event lands in the
		# same millisecond and the measured flick velocity is absurdly high.
		OS.delay_msec(8)
		_touch_move(car, pos, Vector2(step, 0.0))
	_touch_up(car, pos)


func _tap(car: Control, pos: Vector2) -> void:
	_touch_down(car, pos)
	_touch_up(car, pos)


func _wheel(car: Control, up: bool) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_WHEEL_UP if up else MOUSE_BUTTON_WHEEL_DOWN
	ev.pressed = true
	car.feed_event(ev)


func _run() -> void:
	var phone_scale := MainMenu._rail_render_scale_y_for(720.0, 390.0)
	_check(is_equal_approx(phone_scale, 390.0 / 720.0), "short_phone_uses_rendered_pixel_scale")
	_check(MainMenu._rail_card_is_tight(193.0, phone_scale), "844x390_hides_unreadable_spec_line")
	_check(not MainMenu._rail_card_is_tight(193.0, 1.0), "desktop_keeps_the_spec_line")
	SettingsManager.load_settings()
	SettingsManager.set_selected_vehicle(0)
	var menu := (load(MENU_SCENE) as PackedScene).instantiate()
	root.add_child(menu)
	await _frames(10)
	menu.call("open_garage")
	await _frames(6)
	menu.call("set_garage_tab", 0)
	await _frames(10)

	var car := menu.find_child("VehicleCarousel", true, false) as VehicleCarousel
	var slab := menu.find_child("VehicleRailPanel", true, false) as Panel
	_check(car != null, "carousel_exists")
	_check(slab != null, "carousel_stands_on_a_slab")
	if car == null:
		_kit.finish("VEHICLE CAROUSEL")
		quit(0)
		return
	_check(car.size.x > 0.0 and car.size.y > 0.0, "carousel_has_a_size",
		"%.0fx%.0f" % [car.size.x, car.size.y])

	# ---------------------------------------------------------------- the redesign itself
	_check(menu.find_child("RailPrevButton", true, false) == null, "no_previous_arrow")
	_check(menu.find_child("RailNextButton", true, false) == null, "no_next_arrow")
	_check(menu.find_child("VehicleRail", true, false) == null,
		"no_scroll_container_behind_the_cards")
	var arrows := 0
	for n in menu.find_children("*", "Button", true, false):
		var b := n as Button
		if b != null and (b.text == "‹" or b.text == "›"):
			arrows += 1
	_check(arrows == 0, "no_arrow_glyph_button_left_in_the_menu", "found=%d" % arrows)

	# ---------------------------------------------------------------- one single row
	var cards: Array[Button] = []
	for i in range(VehicleCatalog.get_count()):
		var b := menu.find_child("VehicleThumb%d" % i, true, false) as Button
		_check(b != null, "card_%d_exists" % i)
		if b != null:
			cards.append(b)
	_check(cards.size() == VehicleCatalog.get_count(), "one_card_per_car", "cards=%d" % cards.size())
	_check(car.card_count() == cards.size(), "carousel_holds_every_card",
		"carousel=%d" % car.card_count())

	car.scroll_to_index(0, false)
	await _frames(3)
	if cards.size() > 1:
		var y0 := cards[0].position.y
		var same_row := true
		for b in cards:
			if absf(b.position.y - y0) > 1.0:
				same_row = false
		_check(same_row, "all_cards_share_one_row", "y=%.1f" % y0)
		var card_h := cards[0].size.y
		_check(card_h > 0.0 and cards[0].position.y + card_h <= car.size.y + 1.0,
			"cards_fit_inside_the_carousel",
			"card bottom=%.1f carousel=%.1f" % [cards[0].position.y + card_h, car.size.y])
		# Ordered right-to-left like the rest of the Persian UI: at scroll 0 card 0 sits at the
		# right end and every next car is further left.
		_check(cards[0].position.x > cards[1].position.x, "cards_run_right_to_left",
			"x0=%.1f x1=%.1f" % [cards[0].position.x, cards[1].position.x])
		# The ends are flush, the middle is centred: the slab is never deliberately left half empty,
		# and the car the player is on always ends up in the middle of it.
		var mid := car.size.x * 0.5
		car.scroll_to_index(0, false)
		await _frames(2)
		_check(absf(cards[0].position.x + cards[0].size.x - car.size.x) < 1.5,
			"first_car_starts_at_the_start_edge",
			"right=%.1f edge=%.1f" % [cards[0].position.x + cards[0].size.x, car.size.x])
		var last_index := cards.size() - 1
		car.scroll_to_index(last_index, false)
		await _frames(2)
		var last := cards[last_index]
		_check(absf(last.position.x) < 1.5, "last_car_ends_at_the_far_edge",
			"x=%.1f" % last.position.x)
		var middle := cards.size() / 2
		car.scroll_to_index(middle, false)
		await _frames(2)
		var mc := cards[middle]
		_check(absf(mc.position.x + mc.size.x * 0.5 - mid) < 1.5,
			"a_middle_car_rests_in_the_middle", "centre=%.1f mid=%.1f"
			% [mc.position.x + mc.size.x * 0.5, mid])
		_check(absf(car.max_scroll() - car.scroll_for_index(last_index)) < 0.5,
			"the_scroll_range_ends_on_the_last_car")
		car.scroll_to_index(0, false)
		await _frames(2)

	# ------------------------------------------------------- card renders, not plates
	var textures: Dictionary = {}
	var missing := 0
	var rounded := 0
	var max_radius := 0.0
	for i in range(cards.size()):
		var art := cards[i].get_node_or_null("CardArt") as Control
		var art_mat := art.material as ShaderMaterial if art != null else null
		var tex := art_mat.get_shader_parameter("art") as Texture2D if art_mat != null else null
		if tex == null:
			missing += 1
			continue
		textures[tex.resource_path] = true
		var rad := float(art_mat.get_shader_parameter("radius"))
		if rad >= 12.0:
			rounded += 1
		max_radius = maxf(max_radius, rad)
	_check(missing == 0, "every_card_shows_card_art", "missing=%d" % missing)
	_check(textures.size() == cards.size(), "every_car_has_its_own_card", "unique=%d" % textures.size())
	var off_dir := 0
	for key in textures.keys():
		if not str(key).begins_with(CARD_DIR):
			off_dir += 1
	_check(off_dir == 0, "cards_come_from_the_vehicle_card_folder")
	_check(rounded == cards.size(), "every_card_has_rounded_corners", "radius=%.0f" % max_radius)

	# ------------------------------------------- the edge bug: nothing ever fades to invisible
	var hidden := 0
	var legacy_params := 0
	for b in cards:
		if b.modulate.a < 0.999:
			hidden += 1
		var art := b.get_node_or_null("CardArt") as Control
		var m := art.material as ShaderMaterial if art != null else null
		if m != null and (m.get_shader_parameter("fade_left") != null or m.get_shader_parameter("fade_w") != null):
			legacy_params += 1
	_check(hidden == 0, "no_card_is_made_transparent_at_the_edges", "dimmed=%d" % hidden)
	_check(legacy_params == 0, "no_per_card_fade_left_in_the_art_shader", "cards=%d" % legacy_params)
	var fade_l := car.get_node_or_null("VehicleEdgeFadeLeft") as ColorRect
	var fade_r := car.get_node_or_null("VehicleEdgeFadeRight") as ColorRect
	_check(fade_l != null and fade_r != null, "the_strip_has_two_edge_dissolves")
	if fade_l != null and fade_r != null:
		var ml := fade_l.material as ShaderMaterial
		var mr := fade_r.material as ShaderMaterial
		_check(fade_l.size.x > 8.0 and absf(fade_l.size.x - fade_r.size.x) < 0.5,
			"the_dissolves_are_the_same_width", "%.0f" % fade_l.size.x)
		# V6: compare against the semantic slab token AND the drawn rail panel bg,
		# rather than a stale duplicated hex literal that drifted from UiTheme.
		var col: Color = MainMenu.RAIL_SLAB_COLOR
		var slab_sb := (menu.find_child("VehicleRailPanel", true, false) as Panel).get_theme_stylebox("panel") as StyleBoxFlat
		var cl := ml.get_shader_parameter("edge_color") as Color
		_check(cl != null and cl.is_equal_approx(col) and slab_sb != null and cl.is_equal_approx(slab_sb.bg_color), "dissolve_matches_the_slab_colour",
			str(cl))
		_check(bool(mr.get_shader_parameter("flip")), "right_dissolve_is_mirrored")
		_check(fade_l.mouse_filter == Control.MOUSE_FILTER_IGNORE, "dissolves_never_eat_taps")

	# -------------------------------------------------------------------- the caption
	var caption_ok := true
	for i in range(cards.size()):
		var cap := cards[i].get_node_or_null("ThumbCaption") as Label
		var entry := VehicleCatalog.get_entry(i)
		if cap == null or cap.text != str(entry["short_fa"]):
			caption_ok = false
	_check(caption_ok, "each_card_is_captioned_with_the_persian_name")
	var spec := cards[0].get_node_or_null("ThumbSpec") as Label
	_check(spec != null and spec.text.contains("km/h") and spec.text.contains("kg"),
		"cards_show_real_specs", spec.text if spec != null else "<none>")

	# ---------------------------------------------------------------- the strip overflows
	_check(car.content_width() > car.size.x + 1.0, "strip_overflows_so_it_can_scroll",
		"strip=%.0f carousel=%.0f" % [car.content_width(), car.size.x])

	# ------------------------------------------------- THE PHONE GESTURE: a drag scrolls
	SettingsManager.set_selected_vehicle(0)
	menu.call("_show_vehicle", 0, false)
	await _frames(4)
	var corner := Vector2(car.size.x * 0.5, car.size.y * 0.5)
	var before_idx := SettingsManager.selected_vehicle_index
	# The strip is RTL, so the next car sits to the LEFT of the selected one: the finger pulls the
	# strip to the right and drags that car in. (Content follows the finger, as on every phone.)
	_swipe(car, corner, 320.0)
	# The settle is exponential, so give it long enough to actually arrive before comparing.
	await _frames(45)
	_check(car.scroll_position() > 1.0, "finger_drag_scrolls_the_strip",
		"scroll=%.1f" % car.scroll_position())
	_check(SettingsManager.selected_vehicle_index == before_idx,
		"a_swipe_only_scrolls_and_keeps_the_chosen_car",
		"selected=%d" % SettingsManager.selected_vehicle_index)
	_check(car.current_index() != before_idx,
		"the_rail_can_settle_on_a_different_card_without_selecting_it",
		"center=%d selected=%d" % [car.current_index(), SettingsManager.selected_vehicle_index])
	_check(cards[before_idx].button_pressed,
		"the_selection_marker_stays_on_the_explicitly_chosen_car")

	# ------------------------------------------------------- a tap still picks a card
	SettingsManager.set_selected_vehicle(0)
	menu.call("_show_vehicle", 0, false)
	await _frames(6)
	var target := car.card_at(1)
	var tap_pos := target.position + target.size * 0.5
	_tap(car, tap_pos)
	await _frames(8)
	_check(SettingsManager.selected_vehicle_index == 1, "tapping_a_card_picks_that_car",
		"index=%d" % SettingsManager.selected_vehicle_index)

	# A finger that wobbles a few pixels is still a tap, not a scroll (the deadzone).
	SettingsManager.set_selected_vehicle(0)
	menu.call("_show_vehicle", 0, false)
	await _frames(6)
	var scroll_before := car.scroll_position()
	# Wobble on the card that is already selected: no selection change can move the strip, so what
	# is measured here is purely the deadzone.
	target = car.card_at(0)
	tap_pos = target.position + target.size * 0.5
	_touch_down(car, tap_pos)
	_touch_move(car, tap_pos + Vector2(-5.0, 0.0), Vector2(-5.0, 0.0))
	_touch_move(car, tap_pos + Vector2(-10.0, 0.0), Vector2(-5.0, 0.0))
	_touch_up(car, tap_pos + Vector2(-10.0, 0.0))
	await _frames(8)
	_check(SettingsManager.selected_vehicle_index == 0, "a_wobble_inside_the_deadzone_keeps_the_car",
		"index=%d" % SettingsManager.selected_vehicle_index)
	_check(absf(car.scroll_position() - scroll_before) < 2.0,
		"the_wobble_does_not_scroll_the_strip", "scroll=%.1f" % car.scroll_position())

	# ------------------------------------------------------------- wheel and keyboard
	SettingsManager.set_selected_vehicle(0)
	menu.call("_show_vehicle", 0, false)
	await _frames(6)
	var selected_before_scroll := SettingsManager.selected_vehicle_index
	var rail_index_before_wheel := car.current_index()
	var scroll_before_step := car.scroll_position()
	_wheel(car, false)
	await _frames(24)
	_check(SettingsManager.selected_vehicle_index == selected_before_scroll,
		"mouse_wheel_scroll_does_not_change_selection")
	_check(car.scroll_position() > scroll_before_step + 20.0,
		"mouse_wheel_moves_the_rail", "%.1f -> %.1f" % [scroll_before_step, car.scroll_position()])
	_check(car.current_index() == mini(rail_index_before_wheel + 1, cards.size() - 1),
		"mouse_wheel_advances_the_rail_by_one_card", "index=%d" % car.current_index())
	var scroll_after_down := car.scroll_position()
	_wheel(car, true)
	await _frames(24)
	_check(SettingsManager.selected_vehicle_index == selected_before_scroll,
		"reverse_mouse_wheel_keeps_selection")
	_check(car.scroll_position() < scroll_after_down - 20.0,
		"reverse_mouse_wheel_moves_the_rail_back")
	_check(car.current_index() == rail_index_before_wheel,
		"reverse_mouse_wheel_returns_one_card")
	car.grab_focus()
	await _frames(2)
	var key := InputEventAction.new()
	key.action = "ui_left"
	key.pressed = true
	var scroll_before_key := car.scroll_position()
	car.feed_event(key)
	await _frames(24)
	_check(SettingsManager.selected_vehicle_index == selected_before_scroll,
		"left_arrow_scroll_keeps_selection")
	_check(car.scroll_position() > scroll_before_key + 20.0,
		"left_arrow_scrolls_the_rtl_rail")
	_check(car.current_index() == mini(rail_index_before_wheel + 1, cards.size() - 1),
		"left_arrow_advances_the_rail_by_one_card")
	key = InputEventAction.new()
	key.action = "ui_right"
	key.pressed = true
	car.feed_event(key)
	await _frames(24)
	_check(SettingsManager.selected_vehicle_index == selected_before_scroll,
		"right_arrow_scroll_keeps_selection")
	_check(car.current_index() == rail_index_before_wheel,
		"right_arrow_returns_the_rail_by_one_card")

	# Activating a card from the accessibility layer (screen reader) or from code arrives as
	# `pressed`, not as a pointer event, and must pick the car as well.
	SettingsManager.set_selected_vehicle(0)
	menu.call("_show_vehicle", 0, false)
	await _frames(4)
	cards[3].pressed.emit()
	await _frames(8)
	_check(SettingsManager.selected_vehicle_index == 3, "a_card_activated_from_code_picks_its_car",
		"index=%d" % SettingsManager.selected_vehicle_index)

	# ------------------------------------------------------------------ the progress bar
	var bar := menu.find_child("VehicleRailProgress", true, false) as VehicleRailProgress
	_check(bar != null, "the_strip_has_a_progress_bar")
	_check(bar != null and bar.visible and bar.size.x > 20.0, "the_progress_bar_is_visible",
		"%.0fx%.0f" % [bar.size.x, bar.size.y] if bar != null else "<none>")

	# --------------------------------------------------------- selection is visible
	var sel_marks := 0
	for b in cards:
		var mark := b.get_node_or_null("ThumbSelected") as Control
		if mark != null and mark.visible:
			sel_marks += 1
	_check(sel_marks == 1, "exactly_one_card_looks_selected", "marks=%d" % sel_marks)
	_check(cards[SettingsManager.selected_vehicle_index].button_pressed,
		"selected_card_is_toggled_on")

	# --------------------------------------------------------- resizing keeps it sane
	for vp in [Vector2(844, 390), Vector2(1280, 720), Vector2(1920, 1080)]:
		menu.call("apply_layout", vp)
		await _frames(4)
		var sane := true
		var detail := ""
		for b in cards:
			if is_nan(b.position.x) or is_nan(b.position.y) or b.size.x <= 0.0:
				sane = false
				detail = "card=%s" % b.name
		_check(sane, "layout_%dx%d_keeps_every_card_placed" % [int(vp.x), int(vp.y)], detail)
		_check(car.size.y >= 104.0 and car.size.y <= vp.y * 0.5 + 1.0,
			"layout_%dx%d_card_height_follows_the_budget" % [int(vp.x), int(vp.y)],
			"h=%.0f" % car.size.y)

	_kit.finish("VEHICLE CAROUSEL")
	quit(0)
