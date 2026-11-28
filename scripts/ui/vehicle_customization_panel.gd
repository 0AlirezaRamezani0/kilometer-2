class_name VehicleCustomizationPanel
extends PanelContainer

## Kilometer 2 — Garage Customization panel ("Proving Ground" design system).
## Lives inside the MainMenu Garage submenu over the live 3D showroom so every
## paint, finish, tint, rim, stance and performance change previews immediately
## on the turntable and persists per vehicle in SettingsManager.

signal customization_changed(cfg: Dictionary)
signal reset_requested

var _vehicle_index: int = 0
var _config: Dictionary = VehicleCustomization.default_config()
var _syncing: bool = false

var _title_car_label: Label = null
var _saved_chip: PanelContainer = null
var _sub_tabs: SettingsPanel.Segmented = null
var _page_visual: VBoxContainer = null
var _page_tuning: VBoxContainer = null
var _scroll: ScrollContainer = null

var _paint_name_label: Label = null
var _paint_buttons: Array[Button] = []
var _paint_group := ButtonGroup.new()
var _finish_seg: SettingsPanel.Segmented = null
var _tint_seg: SettingsPanel.Segmented = null
var _rim_name_label: Label = null
var _rim_buttons: Array[Button] = []
var _rim_group := ButtonGroup.new()
var _height_seg: SettingsPanel.Segmented = null

var _engine_seg: SettingsPanel.Segmented = null
var _brake_seg: SettingsPanel.Segmented = null
var _suspension_seg: SettingsPanel.Segmented = null
var _grip_seg: SettingsPanel.Segmented = null

var _live_speed_lbl: Label = null
var _live_force_lbl: Label = null
var _reset_btn: Button = null


## Tactile color swatch button for body paint and rim presets.
class SwatchButton extends Button:
	var swatch_color: Color = Color.WHITE
	var is_factory: bool = false
	var _sb := StyleBoxFlat.new()

	func _init(col: Color, factory: bool, label_fa: String, btn_name: String) -> void:
		swatch_color = col
		is_factory = factory
		name = btn_name
		toggle_mode = true
		text = ""
		tooltip_text = label_fa
		accessibility_name = label_fa
		custom_minimum_size = Vector2(44, 42)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		theme_type_variation = "ChipButton"
		_sb.set_corner_radius_all(UiTheme.RADIUS_XS)

	func _draw() -> void:
		var pad := 6.0
		var r := Rect2(Vector2(pad, pad), size - Vector2(pad * 2.0, pad * 2.0))
		if r.size.x <= 4.0 or r.size.y <= 4.0:
			return
		_sb.bg_color = swatch_color
		var bw := 2 if button_pressed else 1
		_sb.border_width_left = bw
		_sb.border_width_top = bw
		_sb.border_width_right = bw
		_sb.border_width_bottom = bw
		_sb.border_color = UiTheme.COLOR_PRIMARY if button_pressed else UiTheme.COLOR_LINE_BRIGHT
		draw_style_box(_sb, r)
		if button_pressed:
			var lum := swatch_color.r * 0.299 + swatch_color.g * 0.587 + swatch_color.b * 0.114
			var check_col := UiTheme.COLOR_BG if lum > 0.55 else UiTheme.COLOR_ON_PRIMARY
			var ic := UiIcon.texture("check", 20)
			if ic != null:
				var sz := Vector2(18, 18)
				draw_texture_rect(ic, Rect2((size - sz) * 0.5, sz), false, check_col)
		elif is_factory:
			var lum := swatch_color.r * 0.299 + swatch_color.g * 0.587 + swatch_color.b * 0.114
			var dot_col := UiTheme.COLOR_BG if lum > 0.55 else UiTheme.COLOR_ON_PRIMARY
			draw_circle(size * 0.5, 3.2, Color(dot_col, 0.72))


func _ready() -> void:
	theme = UiTheme.get_theme()
	theme_type_variation = "GlassPanel"
	add_theme_stylebox_override("panel", UiTheme.glass_style(UiTheme.RADIUS_LG, Vector4(18, 14, 18, 14)))
	clip_contents = true
	_build_ui()


func _build_ui() -> void:
	var outer := VBoxContainer.new()
	outer.name = "CustomOuter"
	outer.layout_direction = Control.LAYOUT_DIRECTION_RTL
	outer.add_theme_constant_override("separation", UiTheme.SPACE_3)
	outer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	outer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(outer)

	# Header: title + active car name + saved chip.
	var hdr := HBoxContainer.new()
	hdr.layout_direction = Control.LAYOUT_DIRECTION_RTL
	hdr.add_theme_constant_override("separation", UiTheme.SPACE_2)
	outer.add_child(hdr)
	hdr.add_child(UiIcon.make("tune", 22, UiTheme.COLOR_PRIMARY))
	var titles := VBoxContainer.new()
	titles.add_theme_constant_override("separation", 0)
	titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_child(titles)
	titles.add_child(UiTheme.label("شخصی‌سازی خودرو", "TitleLabel"))
	_title_car_label = UiTheme.label("", "CaptionLabel")
	titles.add_child(_title_car_label)

	_saved_chip = PanelContainer.new()
	_saved_chip.name = "CustomSavedChip"
	_saved_chip.theme_type_variation = "ChipPanel"
	_saved_chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_saved_chip.modulate.a = 0.0
	var srow := HBoxContainer.new()
	srow.layout_direction = Control.LAYOUT_DIRECTION_RTL
	srow.add_theme_constant_override("separation", 4)
	srow.add_child(UiIcon.make("check", 14, UiTheme.COLOR_SUCCESS))
	srow.add_child(UiTheme.label("ذخیره شد", "CaptionLabel"))
	_saved_chip.add_child(srow)
	hdr.add_child(_saved_chip)

	# Sub-tabs: Appearance vs Performance Tuning.
	_sub_tabs = SettingsPanel.Segmented.new()
	_sub_tabs.name = "CustomizationSubTabs"
	_sub_tabs.add_item("ظاهر خودرو")
	_sub_tabs.add_item("تیونینگ فنی")
	_sub_tabs.item_selected.connect(_select_sub_tab)
	outer.add_child(_sub_tabs)

	# Compact live spec bar (updates immediately when tuning engine).
	var stat_strip := PanelContainer.new()
	stat_strip.name = "LiveTuningStrip"
	stat_strip.theme_type_variation = "ChipPanel"
	outer.add_child(stat_strip)
	var st_row := HBoxContainer.new()
	st_row.layout_direction = Control.LAYOUT_DIRECTION_RTL
	st_row.add_theme_constant_override("separation", UiTheme.SPACE_4)
	stat_strip.add_child(st_row)
	var sp_box := HBoxContainer.new()
	sp_box.layout_direction = Control.LAYOUT_DIRECTION_RTL
	sp_box.add_theme_constant_override("separation", 6)
	sp_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sp_box.add_child(UiIcon.make("speed", 16, UiTheme.COLOR_INFO))
	_live_speed_lbl = UiTheme.label("", "CaptionLabel")
	sp_box.add_child(_live_speed_lbl)
	st_row.add_child(sp_box)
	var eng_box := HBoxContainer.new()
	eng_box.layout_direction = Control.LAYOUT_DIRECTION_RTL
	eng_box.add_theme_constant_override("separation", 6)
	eng_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	eng_box.add_child(UiIcon.make("engine", 16, UiTheme.COLOR_WARNING))
	_live_force_lbl = UiTheme.label("", "CaptionLabel")
	eng_box.add_child(_live_force_lbl)
	st_row.add_child(eng_box)

	# Scrollable body with breathing room away from the vertical scrollbar.
	_scroll = ScrollContainer.new()
	_scroll.name = "CustomScroll"
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.follow_focus = true
	outer.add_child(_scroll)

	var scroll_pad := MarginContainer.new()
	scroll_pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll_pad.add_theme_constant_override("margin_left", 12)
	scroll_pad.add_theme_constant_override("margin_right", 2)
	scroll_pad.add_theme_constant_override("margin_top", 2)
	scroll_pad.add_theme_constant_override("margin_bottom", 4)
	_scroll.add_child(scroll_pad)

	var pages_host := VBoxContainer.new()
	pages_host.layout_direction = Control.LAYOUT_DIRECTION_RTL
	pages_host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pages_host.add_theme_constant_override("separation", UiTheme.SPACE_3)
	scroll_pad.add_child(pages_host)

	# --- Page 0: Visual customization ---
	_page_visual = VBoxContainer.new()
	_page_visual.name = "VisualCustomPage"
	_page_visual.layout_direction = Control.LAYOUT_DIRECTION_RTL
	_page_visual.add_theme_constant_override("separation", UiTheme.SPACE_3)
	pages_host.add_child(_page_visual)

	# Body paint swatches
	var paint_sec := _make_section_header("رنگ بدنه")
	_paint_name_label = paint_sec["value"] as Label
	_page_visual.add_child(paint_sec["row"] as Control)
	var paint_grid := GridContainer.new()
	paint_grid.name = "PaintSwatchGrid"
	paint_grid.columns = 6
	paint_grid.layout_direction = Control.LAYOUT_DIRECTION_RTL
	paint_grid.add_theme_constant_override("h_separation", UiTheme.SPACE_2)
	paint_grid.add_theme_constant_override("v_separation", UiTheme.SPACE_2)
	paint_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_page_visual.add_child(paint_grid)
	for i in range(VehicleCustomization.PAINT_PRESETS.size()):
		var p: Dictionary = VehicleCustomization.PAINT_PRESETS[i]
		var sw := SwatchButton.new(
			p["color"] as Color,
			bool(p.get("factory", false)),
			str(p["name_fa"]),
			"PaintSwatch%d" % i
		)
		sw.button_group = _paint_group
		var idx := i
		sw.pressed.connect(func() -> void: _set_field("paint_index", idx))
		paint_grid.add_child(sw)
		_paint_buttons.append(sw)

	# Paint finish
	_finish_seg = _add_segmented_row(
		_page_visual, "FinishSegmented", "جنس رنگ", "",
		VehicleCustomization.FINISH_PRESETS, "finish_index"
	)

	# Window tint
	_tint_seg = _add_segmented_row(
		_page_visual, "TintSegmented", "دودی شیشه‌ها", "",
		VehicleCustomization.TINT_PRESETS, "tint_index"
	)

	# Rim color swatches
	var rim_sec := _make_section_header("رنگ رینگ‌ها")
	_rim_name_label = rim_sec["value"] as Label
	_page_visual.add_child(rim_sec["row"] as Control)
	var rim_grid := GridContainer.new()
	rim_grid.name = "RimSwatchGrid"
	rim_grid.columns = 4
	rim_grid.layout_direction = Control.LAYOUT_DIRECTION_RTL
	rim_grid.add_theme_constant_override("h_separation", UiTheme.SPACE_2)
	rim_grid.add_theme_constant_override("v_separation", UiTheme.SPACE_2)
	rim_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_page_visual.add_child(rim_grid)
	for i in range(VehicleCustomization.RIM_PRESETS.size()):
		var rp: Dictionary = VehicleCustomization.RIM_PRESETS[i]
		var rsw := SwatchButton.new(
			rp["color"] as Color,
			bool(rp.get("factory", false)),
			str(rp["name_fa"]),
			"RimSwatch%d" % i
		)
		rsw.button_group = _rim_group
		var ridx := i
		rsw.pressed.connect(func() -> void: _set_field("rim_index", ridx))
		rim_grid.add_child(rsw)
		_rim_buttons.append(rsw)

	# Ride height / stance
	_height_seg = _add_segmented_row(
		_page_visual, "RideHeightSegmented", "ارتفاع خودرو",
		"تنظیم ارتفاع بدنه و فنربندی از کف‌خواب تا آفرود.",
		VehicleCustomization.RIDE_HEIGHT_PRESETS, "ride_height_index"
	)

	# --- Page 1: Performance tuning ---
	_page_tuning = VBoxContainer.new()
	_page_tuning.name = "TuningCustomPage"
	_page_tuning.layout_direction = Control.LAYOUT_DIRECTION_RTL
	_page_tuning.add_theme_constant_override("separation", UiTheme.SPACE_3)
	_page_tuning.visible = false
	pages_host.add_child(_page_tuning)

	_engine_seg = _add_segmented_row(
		_page_tuning, "EngineTuneSegmented", "تقویت موتور",
		"افزایش نیروی موتور و حداکثر سرعت در پیست (تا +۳۰٪ نیرو).",
		VehicleCustomization.ENGINE_PRESETS, "engine_level"
	)
	_brake_seg = _add_segmented_row(
		_page_tuning, "BrakeTuneSegmented", "سیستم ترمز",
		"تقویت قدرت ترمزگیری و ترمز دستی برای پیچ‌های تند.",
		VehicleCustomization.BRAKE_PRESETS, "brake_level"
	)
	_suspension_seg = _add_segmented_row(
		_page_tuning, "SuspensionTuneSegmented", "کمک‌فنر و پایداری",
		"تنظیم سفتی فنرها و میلهٔ تعادل؛ سفت‌تر = کنترل دقیق‌تر در سرعت بالا.",
		VehicleCustomization.SUSPENSION_PRESETS, "suspension_level"
	)
	_grip_seg = _add_segmented_row(
		_page_tuning, "GripTuneSegmented", "چسبندگی لاستیک",
		"افزایش اصطکاک تایرها در پیچ‌ها و شتاب‌گیری اولیه.",
		VehicleCustomization.GRIP_PRESETS, "grip_level"
	)

	# Footer: reset this car to factory defaults.
	outer.add_child(HSeparator.new())
	var footer := HBoxContainer.new()
	footer.layout_direction = Control.LAYOUT_DIRECTION_RTL
	footer.add_theme_constant_override("separation", UiTheme.SPACE_2)
	outer.add_child(footer)
	_reset_btn = UiTheme.make_button("بازنشانی به کارخانه", "CustomResetButton", false, Vector2(0, UiTheme.TOUCH_MIN - 8.0), "secondary", "reset")
	_reset_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_reset_btn.pressed.connect(func() -> void: reset_requested.emit())
	footer.add_child(_reset_btn)

	_sub_tabs.select(0)


func _make_section_header(title: String) -> Dictionary:
	var row := HBoxContainer.new()
	row.layout_direction = Control.LAYOUT_DIRECTION_RTL
	row.add_theme_constant_override("separation", UiTheme.SPACE_2)
	var t := UiTheme.label(title, "LabelStrong")
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(t)
	var v := UiTheme.label("", "CaptionLabel")
	row.add_child(v)
	return {"row": row, "value": v}


func _add_segmented_row(parent: VBoxContainer, seg_name: String, title: String, hint: String, presets: Array[Dictionary], field_key: String) -> SettingsPanel.Segmented:
	var box := VBoxContainer.new()
	box.layout_direction = Control.LAYOUT_DIRECTION_RTL
	box.add_theme_constant_override("separation", UiTheme.SPACE_1)
	box.add_child(UiTheme.label(title, "LabelStrong"))
	var seg := SettingsPanel.Segmented.new()
	seg.name = seg_name
	for p in presets:
		seg.add_item(str(p["name_fa"]))
	# Keep segmented options compact enough to fit 4-5 items cleanly inside the panel.
	for i in range(seg.item_count):
		var b := seg.get_button(i)
		b.custom_minimum_size = Vector2(0, 44.0)
	seg.item_selected.connect(func(idx: int) -> void: _set_field(field_key, idx))
	box.add_child(seg)
	if not hint.is_empty():
		box.add_child(UiTheme.label(hint, "CaptionLabel", true))
	parent.add_child(box)
	return seg


func _select_sub_tab(tab_idx: int) -> void:
	if _page_visual == null or _page_tuning == null:
		return
	var visual := tab_idx == 0
	_page_visual.visible = visual
	_page_tuning.visible = not visual
	if _scroll != null:
		_scroll.scroll_vertical = 0


func select_sub_tab(tab_idx: int) -> void:
	var clamped := clampi(tab_idx, 0, 1)
	if _sub_tabs != null:
		_sub_tabs.select(clamped)
	_select_sub_tab(clamped)


func default_focus() -> Control:
	if _sub_tabs != null and _sub_tabs.item_count > 0:
		return _sub_tabs.get_button(0)
	return self


## Loads the vehicle entry + its persisted customization into all widgets.
func bind_vehicle(vehicle_index: int, cfg: Dictionary) -> void:
	_vehicle_index = posmod(vehicle_index, VehicleCatalog.get_count())
	_config = VehicleCustomization.sanitize(cfg)
	var entry := VehicleCatalog.get_entry(_vehicle_index)
	_syncing = true
	if _title_car_label != null:
		_title_car_label.text = str(entry["name_fa"])
	# Update factory swatch color to show this specific car's factory paint.
	if not _paint_buttons.is_empty():
		var fbtn := _paint_buttons[0] as SwatchButton
		fbtn.swatch_color = entry.get("default_paint", Color.WHITE) as Color
		fbtn.queue_redraw()
	var p_idx := int(_config["paint_index"])
	for i in range(_paint_buttons.size()):
		_paint_buttons[i].set_pressed_no_signal(i == p_idx)
		_paint_buttons[i].queue_redraw()
	if _paint_name_label != null:
		_paint_name_label.text = str(VehicleCustomization.PAINT_PRESETS[p_idx]["name_fa"])
	if _finish_seg != null:
		_finish_seg.select(int(_config["finish_index"]))
	if _tint_seg != null:
		_tint_seg.select(int(_config["tint_index"]))
	var r_idx := int(_config["rim_index"])
	for i in range(_rim_buttons.size()):
		_rim_buttons[i].set_pressed_no_signal(i == r_idx)
		_rim_buttons[i].queue_redraw()
	if _rim_name_label != null:
		_rim_name_label.text = str(VehicleCustomization.RIM_PRESETS[r_idx]["name_fa"])
	if _height_seg != null:
		_height_seg.select(int(_config["ride_height_index"]))
	if _engine_seg != null:
		_engine_seg.select(int(_config["engine_level"]))
	if _brake_seg != null:
		_brake_seg.select(int(_config["brake_level"]))
	if _suspension_seg != null:
		_suspension_seg.select(int(_config["suspension_level"]))
	if _grip_seg != null:
		_grip_seg.select(int(_config["grip_level"]))
	_refresh_live_specs(entry)
	if _reset_btn != null:
		_reset_btn.disabled = not VehicleCustomization.is_modified(_config)
	_syncing = false


func _refresh_live_specs(entry: Dictionary) -> void:
	var eff := VehicleCustomization.effective_specs(entry, _config)
	var base_spd := float(entry["top_speed_kmh"])
	var base_frc := float(entry["engine_force_n"])
	var spd := float(eff["top_speed_kmh"])
	var frc := float(eff["engine_force_n"])
	var spd_delta := int(round(spd - base_spd))
	var frc_delta := int(round(frc - base_frc))
	if _live_speed_lbl != null:
		var s := "سرعت: %s کیلومتر" % UiTheme.fa_int(int(round(spd)))
		if spd_delta > 0:
			s += " (+%s)" % UiTheme.fa_int(spd_delta)
		_live_speed_lbl.text = s
	if _live_force_lbl != null:
		var f := "موتور: %s نیوتن" % UiTheme.fa_int_grouped(int(round(frc)))
		if frc_delta > 0:
			f += " (+%s)" % UiTheme.fa_int_grouped(frc_delta)
		_live_force_lbl.text = f


func _set_field(field_key: String, value: int) -> void:
	if _syncing:
		return
	if int(_config.get(field_key, -1)) == value:
		return
	_config[field_key] = value
	_config = VehicleCustomization.sanitize(_config)
	bind_vehicle(_vehicle_index, _config)
	_flash_saved_chip()
	customization_changed.emit(_config.duplicate())


func _flash_saved_chip() -> void:
	if _saved_chip == null or not is_inside_tree():
		return
	_saved_chip.modulate.a = 1.0
	var tw := create_tween()
	tw.tween_interval(1.2)
	tw.tween_property(_saved_chip, "modulate:a", 0.0, UiTheme.fade_sec(UiTheme.MOTION_MEDIUM_MS))
