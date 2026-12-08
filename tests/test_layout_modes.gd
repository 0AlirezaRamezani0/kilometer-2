extends SceneTree

## Landscape-only menu layout — feeds supported landscape canvases and an unsupported
## portrait-shaped simulation into the menu, verifying the project policy and stable rail.

var passed: int = 0
var failed: int = 0


## True when every rail card shares the same y — i.e. the picker is a rail, not a grid
## and not two lines.
func _one_row(menu: Node) -> bool:
	var cards: Array = menu._thumb_buttons
	if cards.size() < 2:
		return false
	var y0: float = (cards[0] as Control).position.y
	for c in cards:
		if absf((c as Control).position.y - y0) > 1.0:
			return false
	return true


func _initialize() -> void:
	await run_checks()
	print("=== LAYOUT MODES SUMMARY: %d passed, %d failed ===" % [passed, failed])
	quit(1 if failed > 0 else 0)


func check(cond: bool, label: String, detail: String = "") -> void:
	if cond:
		passed += 1
		print("  [PASS] %s %s" % [label, detail])
	else:
		failed += 1
		push_error("  [FAIL] %s %s" % [label, detail])


func run_checks() -> void:
	await process_frame
	SettingsManager.load_settings()
	# v0.1-b3: geometry checks assume 100 % UI scale, whatever the persisted value.
	SettingsManager.ui_scale = 1.0
	SettingsManager.apply_ui_scale()
	SettingsManager.save_settings()
	var menu = (load("res://scenes/ui/main_menu.tscn") as PackedScene).instantiate()
	root.add_child(menu)
	await process_frame
	await process_frame

	# Kilometer 2 is locked to landscape; aspect ratio does not create another menu mode.
	check(ProjectSettings.get_setting("display/window/handheld/orientation") == "landscape",
		"handheld_orientation_is_locked_landscape")
	check(menu.compute_layout_mode(1.78) == "LANDSCAPE", "wide_aspect_uses_landscape_layout")
	check(menu.compute_layout_mode(1.0) == "LANDSCAPE", "square_aspect_keeps_landscape_policy")
	check(menu.compute_layout_mode(0.45) == "LANDSCAPE", "portrait_aspect_is_not_a_supported_layout")

	# v0.1-b3: assert real geometry, not literal anchor values. (v0.1-b1
	# asserted anchor_left == 0.72, the value whose RTL mirroring put the
	# "right" hero on the LEFT — the test passed while the layout was wrong.)
	# LANDSCAPE: hero card on the start (right) side, clear of the dock.
	root.size = Vector2i(1280, 720)
	for _i in range(4):
		await process_frame
	var canvas := root.get_visible_rect().size
	menu.apply_layout(canvas)
	await process_frame
	await process_frame
	check(menu.get_layout_mode() == "LANDSCAPE", "landscape_mode")
	var hr: Rect2 = menu._panel.get_global_rect()
	check(hr.get_center().x > canvas.x * 0.5 and hr.end.x <= canvas.x + 1.0, "landscape_hero_on_start_side", str(hr))
	check(not hr.intersects(menu._dock.get_global_rect()), "landscape_hero_clear_of_dock")
	# The car picker is one horizontal rail, so "columns" is gone: assert the rail
	# really is a single scrolling row instead.
	check(menu._carousel != null and menu._thumb_buttons.size() == VehicleCatalog.get_count(),
		"landscape_rail_has_a_card_per_car")
	var land_row := _one_row(menu)
	check(land_row, "landscape_rail_is_one_row")
	check(menu._carousel.content_width() > menu._carousel.size.x, "landscape_rail_scrolls_horizontally",
		"strip=%.0f rail=%.0f" % [menu._carousel.content_width(), menu._carousel.size.x])
	# A square window remains on the same landscape menu composition.
	root.size = Vector2i(1000, 1000)
	for _i in range(4):
		await process_frame
	canvas = root.get_visible_rect().size
	menu.apply_layout(canvas)
	await process_frame
	await process_frame
	check(menu.get_layout_mode() == "LANDSCAPE", "square_window_keeps_landscape_mode")
	hr = menu._panel.get_global_rect()
	check(hr.get_center().x > canvas.x * 0.5, "square_hero_on_start_side", str(hr))
	# A portrait-shaped viewport is unsupported by the Android orientation lock. This
	# synthetic resize only verifies that a second, portrait menu variant is not selected.
	root.size = Vector2i(720, 1600)
	for _i in range(4):
		await process_frame
	canvas = root.get_visible_rect().size
	menu.apply_layout(canvas)
	await process_frame
	await process_frame
	check(menu.get_layout_mode() == "LANDSCAPE", "portrait_ratio_does_not_enable_portrait_mode")
	hr = menu._panel.get_global_rect()
	check(hr.get_center().x > canvas.x * 0.5, "portrait_ratio_keeps_landscape_hero_anchor", str(hr))
	check(_one_row(menu), "portrait_ratio_does_not_wrap_the_vehicle_rail")
	check(menu._carousel.card_count() == VehicleCatalog.get_count(),
		"one_rail_card_per_catalog_vehicle")
	root.size = Vector2i(1280, 720)
	menu.queue_free()
