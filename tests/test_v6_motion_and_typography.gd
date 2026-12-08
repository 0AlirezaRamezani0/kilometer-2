extends SceneTree

## Kilometer 2 — V6 UI/UX redesign gate (delivery 0.3.4.23).
## Guards the V6 additions that pre-V6 suites did not cover:
##   * Sahel / Shabnam role fonts, Vazirmatn em-dash fallback, OFL files bundled;
##   * LTR BiDi isolates on mixed Persian/Latin runs (IPv4, km/h, N, filenames);
##   * V6 brand/CTA/focus contrast pairs (WCAG 2.2 AA text >= 4.5, non-text >= 3.0);
##   * reduced-motion behaviour across theme helpers, loading module, LAN spinner,
##     HUD vignette/photo flash and menu modal entrance;
##   * screen-level V6 regressions: Help keycaps vs scrollbar, Settings row cards,
##     LAN lobby 1280x720 fit + hidden idle cancel, content-hugging QuickSettingsSheet,
##     dark toast cleared on pause, steering-wheel ring/hint inside its control.
## Run headless:
##   godot --headless --path . --audio-driver Dummy --script res://tests/test_v6_motion_and_typography.gd

var passed: int = 0
var failed: int = 0


func _initialize() -> void:
	await _run()
	print("=== V6 MOTION & TYPOGRAPHY SUMMARY: %d passed, %d failed ===" % [passed, failed])
	quit(1 if failed > 0 else 0)


func check(cond: bool, name: String, detail: String = "") -> void:
	if cond:
		passed += 1
		print("  [PASS] %s %s" % [name, detail])
	else:
		failed += 1
		push_error("  [FAIL] %s %s" % [name, detail])


func frames(n: int) -> void:
	for _i in range(n):
		await process_frame


func _lin(c: float) -> float:
	return c / 12.92 if c <= 0.04045 else pow((c + 0.055) / 1.055, 2.4)


func _lum(col: Color) -> float:
	return 0.2126 * _lin(col.r) + 0.7152 * _lin(col.g) + 0.0722 * _lin(col.b)


func contrast(a: Color, b: Color) -> float:
	var la := _lum(a)
	var lb := _lum(b)
	return (maxf(la, lb) + 0.05) / (minf(la, lb) + 0.05)


func _inside(r: Rect2, canvas: Vector2, tol: float = 1.5) -> bool:
	return r.position.x >= -tol and r.position.y >= -tol and r.end.x <= canvas.x + tol and r.end.y <= canvas.y + tol


func _run() -> void:
	SettingsManager.ensure_loaded()
	SettingsManager.ui_scale = 1.0
	SettingsManager.reduce_motion = false
	SettingsManager.apply_ui_scale()
	root.size = Vector2i(1280, 720)
	await frames(2)
	var canvas := root.get_visible_rect().size

	# ---------------------------------------------------------- 1. Fonts & roles
	for path in [
		UiTheme.FONT_PROSE_PATH, UiTheme.FONT_PROSE_BOLD_PATH,
		UiTheme.FONT_META_PATH, UiTheme.FONT_META_BOLD_PATH,
		"res://assets/fonts/OFL-Sahel.txt", "res://assets/fonts/OFL-Shabnam.txt",
	]:
		check(FileAccess.file_exists(path), "bundled_asset_" + path.get_file())
	var prose := UiTheme.font_prose()
	var prose_b := UiTheme.font_prose_bold()
	var meta := UiTheme.font_meta()
	var meta_b := UiTheme.font_meta_bold()
	check(prose != null and prose.resource_path == UiTheme.FONT_PROSE_PATH, "prose_font_is_sahel_regular", prose.resource_path if prose != null else "<null>")
	check(prose_b != null and prose_b.resource_path == UiTheme.FONT_PROSE_BOLD_PATH, "prose_bold_is_sahel_semibold")
	check(meta != null and meta.resource_path == UiTheme.FONT_META_PATH, "meta_font_is_shabnam_medium")
	check(meta_b != null and meta_b.resource_path == UiTheme.FONT_META_BOLD_PATH, "meta_bold_is_shabnam_bold")
	var fallback_ok := true
	for f in [prose, prose_b, meta, meta_b]:
		if f == null or not f.fallbacks.has(UiTheme.font_body()):
			fallback_ok = false
	check(fallback_ok, "v6_fonts_attach_vazirmatn_fallback")
	# Shabnam lacks U+2014 em dash; TextServer must find it through the fallback chain.
	var ts := TextServerManager.get_primary_interface()
	var rids: Array[RID] = []
	if meta_b != null:
		for r in meta_b.get_rids():
			rids.append(r)
	for fb in meta_b.fallbacks:
		for r in fb.get_rids():
			rids.append(r)
	var dash_covered := false
	for r in rids:
		if ts.font_has_char(r, 0x2014):
			dash_covered = true
	check(dash_covered, "em_dash_covered_through_fallback_chain")

	var theme := UiTheme.get_theme()
	check(theme.get_font("font", "HintLabel") == prose, "hint_variation_uses_sahel")
	check(theme.get_font("font", "ProseLabel") == prose, "prose_variation_uses_sahel")
	check(theme.get_font("font", "ProseStrongLabel") == prose_b, "prose_strong_uses_sahel_semibold")
	check(theme.get_font("font", "MetaLabel") == meta, "meta_variation_uses_shabnam")
	check(theme.get_font("font", "MetaStrongLabel") == meta_b, "meta_strong_uses_shabnam_bold")
	check(theme.get_font("font", "OverlineLabel") == meta_b, "overline_uses_shabnam_bold")

	# ---------------------------------------------------------- 2. BiDi, ZWNJ & stress strings
	var iso := UiTheme.isolate_ltr("192.168.1.2")
	check(iso.begins_with("\u2066") and iso.ends_with("\u2069") and iso.length() == 13, "isolate_ltr_wraps_lri_pdi")
	check(UiTheme.isolate_ltr("") == "", "isolate_ltr_empty_passthrough")

	var zwnj_re := RegEx.new()
	zwnj_re.compile("(می|نمی) (شود|شوند|شد|کند|رود|گردد)|انتخاب شده|شخصی سازی|پیش فرض")
	var broken_joins: Array[String] = []
	var zwnj_total := 0
	for dir_path in ["res://scripts/ui", "res://scripts/multiplayer"]:
		for f in DirAccess.get_files_at(dir_path):
			if not f.ends_with(".gd"):
				continue
			var src := FileAccess.get_file_as_string(dir_path.path_join(f))
			zwnj_total += src.count("\u200c")
			for m in zwnj_re.search_all(src):
				broken_joins.append(f + ":" + m.get_string())
	check(broken_joins.is_empty() and zwnj_total >= 100, "ui_persian_strings_have_no_broken_zwnj_joins", "zwnj=%d broken=%s" % [zwnj_total, str(broken_joins)])

	var stress := [
		"شروع مسابقه", "انتخاب خودرو", "تنظیمات گرافیکی", "بازگشت به منوی اصلی",
		"قدرت موتور و میزان شتاب", "زمان دور: ۰۱:۲۴٫۵۶", "Nissan GT-R — مشخصات خودرو",
		"تنظیمات کنترل و فرمان", "ذخیره تغییرات", "آیا از خروج مطمئن هستید؟",
	]
	var missing := 0
	for f in [prose, UiTheme.font_body(), meta_b]:
		var chain: Array[RID] = []
		for r in f.get_rids():
			chain.append(r)
		for fb in f.fallbacks:
			for r in fb.get_rids():
				chain.append(r)
		for s_variant in stress:
			var s := str(s_variant)
			for i in range(s.length()):
				var cp: int = s.unicode_at(i)
				if cp < 0x21 or (cp >= 0x200C and cp <= 0x200F) or (cp >= 0x2066 and cp <= 0x2069):
					continue
				var covered := false
				for r in chain:
					if ts.font_has_char(r, cp):
						covered = true
						break
				if not covered:
					missing += 1
	check(missing == 0, "v6_stress_strings_covered_across_sahel_vazirmatn_shabnam", "missing=%d" % missing)

	# ---------------------------------------------------------- 3. V6 WCAG pairs
	var text_pairs := [
		[UiTheme.COLOR_PRIMARY, UiTheme.COLOR_BG, "primary_on_bg"],
		[UiTheme.COLOR_PRIMARY, UiTheme.COLOR_SURFACE, "primary_on_surface"],
		[UiTheme.COLOR_PRIMARY, UiTheme.COLOR_SURFACE_LOW, "primary_on_low"],
		[UiTheme.COLOR_PRIMARY, UiTheme.COLOR_SURFACE_CONTAINER, "primary_on_container"],
		[UiTheme.COLOR_PRIMARY, UiTheme.COLOR_SURFACE_HIGH, "primary_on_high"],
		[UiTheme.COLOR_ON_PRIMARY, UiTheme.COLOR_PRIMARY_CONTAINER, "cta_label_on_container"],
		[UiTheme.COLOR_ON_SURFACE, UiTheme.COLOR_PRIMARY_CONTAINER, "on_surface_on_cta"],
		[UiTheme.COLOR_ON_ACCENT, UiTheme.COLOR_PRIMARY, "dark_ink_on_solid_primary"],
		[UiTheme.COLOR_ON_SURFACE_VARIANT, UiTheme.COLOR_SURFACE_CONTAINER, "muted_on_container"],
		[UiTheme.COLOR_ON_SURFACE_VARIANT, UiTheme.COLOR_SURFACE_LOW, "muted_on_row_card"],
	]
	for p in text_pairs:
		var cr := contrast(p[0], p[1])
		check(cr >= 4.5, "wcag_text_" + str(p[2]), "%.2f:1" % cr)
	check(contrast(UiTheme.COLOR_FOCUS, UiTheme.COLOR_PRIMARY_CONTAINER) >= 3.0, "wcag_focus_ring_on_cta", "%.2f:1" % contrast(UiTheme.COLOR_FOCUS, UiTheme.COLOR_PRIMARY_CONTAINER))
	check(contrast(UiTheme.COLOR_OUTLINE, UiTheme.COLOR_SURFACE_CONTAINER) >= 3.0, "wcag_outline_nontext", "%.2f:1" % contrast(UiTheme.COLOR_OUTLINE, UiTheme.COLOR_SURFACE_CONTAINER))

	# ---------------------------------------------------------- 4. Reduced motion
	SettingsManager.reduce_motion = true
	check(UiTheme.motion_sec(240.0) == 0.0, "reduced_motion_zero_translation_duration")
	check(UiTheme.fade_sec(200.0) <= 0.09, "reduced_motion_fade_capped_90ms", "%.3fs" % UiTheme.fade_sec(200.0))
	var loader := LoadingScreen.new()
	root.add_child(loader)
	await frames(2)
	loader.present_immediate("map", "megan")
	loader.set_progress(0.75, false)
	check(is_equal_approx(float(loader.get("_value")), 0.75), "loading_progress_instant_under_reduced_motion")
	check((loader.find_child("ProgressRule", true, false) as ColorRect).color.is_equal_approx(UiTheme.COLOR_PRIMARY), "loading_rule_uses_v6_primary")
	check((loader.find_child("Stage", true, false) as ColorRect).color.is_equal_approx(UiTheme.COLOR_BG), "loading_stage_uses_v6_bg")
	loader.queue_free()
	await frames(2)

	# ---------------------------------------------------------- 5. Main menu: rail, help, settings, quit
	var menu := (load("res://scenes/ui/main_menu.tscn") as PackedScene).instantiate()
	root.add_child(menu)
	await frames(6)
	# Reduced motion modal entrance has zero translation.
	menu.open_mode_select()
	var mode_card := menu.find_child("ModeSelectDialog", true, false) as PanelContainer
	check(mode_card.offset_transform_position == Vector2.ZERO, "reduced_motion_mode_select_no_slide")
	var mode_sb := mode_card.get_theme_stylebox("panel") as StyleBoxFlat
	check(mode_sb != null and mode_sb.shadow_size >= 24, "mode_select_desktop_keeps_dialog_shadow", "shadow=%d" % (mode_sb.shadow_size if mode_sb != null else -1))
	menu.close_mode_select()
	SettingsManager.reduce_motion = false
	await frames(2)
	var hint_plate := menu.find_child("GamepadHintPlate", true, false) as PanelContainer
	var hint_sb := hint_plate.get_theme_stylebox("panel") as StyleBoxFlat if hint_plate != null else null
	check(hint_sb != null and _lum(hint_sb.bg_color) < 0.05 and hint_sb.bg_color.a >= 0.85, "showroom_prompt_chips_have_dark_plate")

	menu.set_garage_tab(1)
	await frames(5)
	var thumb_spec := menu.find_child("ThumbSpec", true, false) as Label
	check(thumb_spec != null and thumb_spec.text.contains("\u2066") and thumb_spec.text.contains("\u2069"), "rail_specs_ltr_isolated", thumb_spec.text if thumb_spec != null else "<null>")
	var thumb_sel := menu.find_child("ThumbSelected", true, false) as Label
	if thumb_sel != null:
		var sel_sb := thumb_sel.get_theme_stylebox("normal") as StyleBoxFlat
		check(sel_sb != null and contrast(thumb_sel.get_theme_color("font_color"), sel_sb.bg_color) >= 4.5, "rail_selected_pill_contrast", "%.2f:1" % contrast(thumb_sel.get_theme_color("font_color"), sel_sb.bg_color))

	# Help: 2-column grid on desktop; keycaps never intersect the scrollbar.
	menu.set_garage_tab(0)
	menu._open_help()
	await frames(4)
	var help_grid := menu.find_child("HelpControls", true, false) as GridContainer
	check(help_grid != null and help_grid.columns == 2 and help_grid.get_child_count() == 10, "help_two_column_grid_desktop")
	var hscroll := menu.find_child("HelpScroll", true, false) as ScrollContainer
	var vsb := hscroll.get_v_scroll_bar()
	var keycap_clear := true
	for g in help_grid.find_children("*", "Control", true, false):
		if g is InputPrompts.Glyph:
			var gr: Rect2 = (g as Control).get_global_rect()
			if vsb.visible and gr.intersects(vsb.get_global_rect()):
				keycap_clear = false
			if not _inside(gr, canvas):
				keycap_clear = false
	check(keycap_clear, "help_keycaps_clear_of_scrollbar_and_screen")
	var close_info := menu.find_child("CloseInfoButton", true, false) as Button
	check(close_info.size.x < 220.0, "help_close_is_compact_not_full_width", "%.0fpx" % close_info.size.x)
	menu._close_help()
	await frames(2)

	# Settings: every row wrapped in a surface card; safe cancel focused on reset.
	menu._on_settings_pressed()
	await frames(4)
	var sp := menu.get("_settings_panel") as SettingsPanel
	var rows: Array = sp.get("_rows")
	var all_cards := rows.size() > 10
	for r in rows:
		if not ((r as Control).get_parent() is PanelContainer):
			all_cards = false
	check(all_cards, "settings_rows_have_surface_cards", "rows=%d" % rows.size())
	(sp.find_child("SettingsResetButton", true, false) as Button).pressed.emit()
	await frames(2)
	check(root.gui_get_focus_owner() == sp.find_child("ResetCancelButton", true, false), "settings_reset_focuses_safe_cancel")
	(sp.find_child("ResetCancelButton", true, false) as Button).pressed.emit()
	await frames(2)
	menu._on_settings_back()
	await frames(2)
	menu.queue_free()
	await frames(3)

	# ---------------------------------------------------------- 6. LAN lobby fit + spinner
	var lobby := (load("res://scenes/multiplayer/lan_lobby.tscn") as PackedScene).instantiate()
	root.add_child(lobby)
	await frames(5)
	var lp := lobby.get("_panel") as PanelContainer
	check(_inside(lp.get_global_rect(), canvas), "lan_panel_fits_1280x720_without_clip", str(lp.get_global_rect()))
	var cancel_room := lobby.find_child("CancelRoom", true, false) as Button
	check(cancel_room.disabled and not cancel_room.visible, "lan_idle_cancel_hidden_and_disabled")
	var spinner := lobby.get("_spinner") as Control
	spinner.visible = true
	SettingsManager.reduce_motion = true
	var rot0 := spinner.rotation
	await frames(6)
	check(is_equal_approx(spinner.rotation, rot0), "lan_spinner_frozen_under_reduced_motion")
	SettingsManager.reduce_motion = false
	await frames(6)
	check(absf(spinner.rotation - rot0) > 0.01, "lan_spinner_rotates_when_motion_enabled")
	spinner.visible = false
	(lobby.find_child("JoinRoom", true, false) as Button).pressed.emit()
	await frames(2)
	check((lobby.find_child("IpError", true, false) as Label).text.contains("\u2066"), "lan_empty_ip_error_isolates_ip")
	lobby.queue_free()
	await frames(3)

	# ---------------------------------------------------------- 7. HUD: sheet, toast, wheel, flash
	SettingsManager.set_selected_vehicle(2)
	var main := (load("res://scenes/main/main_driving_template.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await frames(8)
	var hud: VehicleHud = main.hud
	hud._open_sheet()
	await frames(4)
	var sheet := hud.find_child("QuickSettingsSheet", true, false) as Control
	check(_inside(sheet.get_global_rect(), canvas), "quick_sheet_inside_1280x720", str(sheet.get_global_rect()))
	check(sheet.size.y < canvas.y * 0.85, "quick_sheet_hugs_content_on_desktop", "h=%.0f of %.0f" % [sheet.size.y, canvas.y])
	hud._close_sheet()
	await frames(2)

	hud.show_toast("نمونهٔ پیام", "check")
	await frames(3)
	var toast := hud.find_child("Toast", true, false) as PanelContainer
	var toast_sb := toast.get_theme_stylebox("panel") as StyleBoxFlat
	check(toast_sb != null and _lum(toast_sb.bg_color) < 0.10, "toast_is_dark_elevated_surface")
	hud.set_game_paused(true)
	await frames(3)
	check(not toast.visible, "pause_clears_active_hud_toast")
	hud.set_game_paused(false)
	await frames(3)

	SettingsManager.reduce_motion = true
	var vignette := hud.get("_vignette") as ColorRect
	var dmg_before: float = hud.damage_percent
	hud._on_vehicle_impact(5.0)
	await frames(1)
	check(hud.damage_percent > dmg_before, "impact_damage_accounting_preserved_under_reduced_motion")
	check(vignette == null or vignette.color.a == 0.0, "impact_vignette_suppressed_under_reduced_motion")
	SettingsManager.reduce_motion = false
	await frames(2)

	# Short landscape phone: quick sheet still fits and scrolls.
	root.size = Vector2i(844, 390)
	SettingsManager.ui_scale = 1.2
	SettingsManager.apply_ui_scale()
	await frames(5)
	var phone_canvas := root.get_visible_rect().size
	hud._open_sheet()
	await frames(4)
	check(_inside(sheet.get_global_rect(), phone_canvas), "quick_sheet_inside_844x390_s120", str(sheet.get_global_rect()))
	hud._close_sheet()

	hud.steer_ui_mode = VehicleHud.SteerUiMode.WHEEL
	await frames(3)
	var wheel := hud.steering_wheel_pad
	var wm: Dictionary = wheel._wheel_metrics()
	var d: float = wm["d"]
	var r_amb: float = float(wm["r_out"]) + float(wm["rim_w"]) * 0.5 + maxf(1.5, d * 0.008)
	check(r_amb + maxf(1.0, d * 0.006) <= d * 0.5 + 0.5, "wheel_ring_strictly_inside_bounds", "r_amb=%.2f half=%.2f" % [r_amb, d * 0.5])
	# Force hint visible and verify its TextLine box stays inside the widget below the rim.
	wheel.set("_hint_alpha", 1.0)
	wheel.set("_glow", 0.0)
	wheel.queue_redraw()
	await frames(1)
	var tl: TextLine = wheel.get("_tl_pct")
	var c: Vector2 = wm["c"]
	var strip_top: float = c.y + r_amb + 1.0
	var top_y: float = strip_top + maxf(0.0, (wheel.size.y - strip_top - tl.get_size().y) * 0.5)
	check(top_y >= c.y + r_amb and top_y + tl.get_size().y <= wheel.size.y + 0.5, "wheel_hint_fits_below_rim", "bottom=%.1f h=%.1f" % [top_y + tl.get_size().y, wheel.size.y])
	check(wheel._grab_radius() >= 0.5 * minf(wheel.size.x, wheel.size.y), "wheel_hit_area_unchanged")

	main.queue_free()
	await frames(3)

	# Restore neutral persisted state for subsequent suites in the same profile.
	SettingsManager.ui_scale = 1.0
	SettingsManager.reduce_motion = false
	SettingsManager.set_selected_vehicle(0)
	SettingsManager.apply_ui_scale()
	SettingsManager.save_settings()
