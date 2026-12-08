extends SceneTree

## V6 typography & token specimen sheet (rendered with the game's real fonts,
## TextServer shaping and UiTheme tokens — not a mock-up).
## Usage (under Xvfb):
##   godot --path . --audio-driver Dummy --script res://tools/capture_v6_typography_specimen.gd \
##     --rendering-driver opengl3 -- --out=/abs/dir

var root_ctl: Control
var out_dir := ""


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_dir = a.substr(6)
	if out_dir.is_empty():
		push_error("capture_v6_typography_specimen: pass -- --out=/abs/dir")
		quit(2)
		return
	DirAccess.make_dir_recursive_absolute(out_dir)
	call_deferred("_run")


func _run() -> void:
	SettingsManager.ensure_loaded()
	SettingsManager.ui_scale = 1.0
	SettingsManager.reduce_motion = true
	SettingsManager.apply_ui_scale()
	DisplayServer.window_set_size(Vector2i(1280, 960))
	root.size = Vector2i(1280, 960)

	var bg := ColorRect.new()
	bg.color = UiTheme.COLOR_BG
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(bg)

	root_ctl = Control.new()
	root_ctl.set_anchors_preset(Control.PRESET_FULL_RECT)
	root_ctl.theme = UiTheme.get_theme()
	root.add_child(root_ctl)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 28)
	root_ctl.add_child(margin)

	var col := VBoxContainer.new()
	col.layout_direction = Control.LAYOUT_DIRECTION_RTL
	col.add_theme_constant_override("separation", 14)
	margin.add_child(col)

	var top := HBoxContainer.new()
	top.layout_direction = Control.LAYOUT_DIRECTION_RTL
	col.add_child(top)
	var title_box := VBoxContainer.new()
	title_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_box.add_theme_constant_override("separation", 2)
	top.add_child(title_box)
	title_box.add_child(UiTheme.make_heading("نمونهٔ تایپوگرافی و نشانه‌های V6", "HeadlineLabel"))
	title_box.add_child(UiTheme.label("Kilometer 2  ·  UI Redesign 0.3.4.23  ·  Godot 4.7 TextServer shaping", "MetaLabel"))
	var ver := UiTheme.ltr_label(VersionInfo.DISPLAY, "MetaStrongLabel")
	ver.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	top.add_child(ver)

	# Row of three font-role cards + one palette/motion card.
	var cards := HBoxContainer.new()
	cards.layout_direction = Control.LAYOUT_DIRECTION_RTL
	cards.add_theme_constant_override("separation", 14)
	cards.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(cards)

	_card(cards, "نمایش و عنوان — استعداد", [
		["DisplayLabel", "کیلومتر ۲"],
		["TitleLabel", "پراید اسپرت · رنو مگان · تارا"],
		["LabelStrong", "شروع رانندگی · گاراژ و خودروها"],
		["BodyLabel", "دیفرانسیل جلو  ·  " + UiTheme.isolate_ltr("SPORT PRIDE (TUNED)")],
		["BodyMutedLabel", "تغییرات به‌صورت خودکار ذخیره می‌شوند."],
	])
	_card(cards, "متن و راهنما — ساحل", [
		["ProseStrongLabel", "اثر تنظیم نسبت به حالت کارخانه"],
		["ProseLabel", "عدد بزرگ‌تر: دوربین سریع‌تر به پشت خودرو برمی‌گردد."],
		["HintLabel", "متن، دکمه‌ها و کنترل‌های لمسی همهٔ صفحه‌ها را بزرگ یا کوچک می‌کند."],
		["ProseLabel", "نشانی " + UiTheme.isolate_ltr("IP") + " میزبان، مثل " + UiTheme.isolate_ltr("192.168.1.2")],
		["ProseLabel", "نمونهٔ خط تیرهٔ کشیده — با پشتیبان وزیرمتن."],
	])
	_card(cards, "فراداده و ارقام — شبنم / Changa", [
		["OverlineLabel", "K2  /  CUSTOM STUDIO  ·  " + VersionInfo.BUILD],
		["MetaStrongLabel", "انتخاب‌شده · ذخیره شد · ۲ نفره"],
		["MetaLabel", UiTheme.isolate_ltr("۱۶۵ km/h") + "  ·  " + UiTheme.isolate_ltr("۹۵۰ kg")],
		["MetaLabel", "ارقام فارسی: ۰۱۲۳۴۵۶۷۸۹  ·  ۲٬۶۵۰ نیوتن"],
		["NumericLabel", "034  165  2,650"],
	])

	# V6 prompt §8 required stress strings (dev-only specimen, never injected into game scenes).
	var stress_card := PanelContainer.new()
	stress_card.add_theme_stylebox_override("panel", UiTheme.row_style())
	col.add_child(stress_card)
	var sv := VBoxContainer.new()
	sv.layout_direction = Control.LAYOUT_DIRECTION_RTL
	sv.add_theme_constant_override("separation", 8)
	stress_card.add_child(sv)
	var sh := UiTheme.label("رشته‌های آزمون V6 — نیم‌فاصله، اعداد فارسی، BiDi و خط تیره (ساحل / شبنم با پشتیبان وزیرمتن)", "MetaStrongLabel")
	sh.add_theme_color_override("font_color", UiTheme.COLOR_PRIMARY)
	sv.add_child(sh)
	var sgrid := GridContainer.new()
	sgrid.layout_direction = Control.LAYOUT_DIRECTION_RTL
	sgrid.columns = 2
	sgrid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sgrid.add_theme_constant_override("h_separation", 28)
	sgrid.add_theme_constant_override("v_separation", 6)
	sv.add_child(sgrid)
	var stress_rows := [
		["LabelStrong", "شروع مسابقه"],
		["BodyLabel", "انتخاب خودرو"],
		["BodyLabel", "تنظیمات گرافیکی"],
		["BodyLabel", "بازگشت به منوی اصلی"],
		["ProseLabel", "قدرت موتور و میزان شتاب"],
		["MetaStrongLabel", "زمان دور: ۰۱:۲۴٫۵۶"],
		["ProseStrongLabel", UiTheme.isolate_ltr("Nissan GT-R") + " — مشخصات خودرو"],
		["BodyLabel", "تنظیمات کنترل و فرمان"],
		["MetaStrongLabel", "ذخیره تغییرات"],
		["BodyLabel", "آیا از خروج مطمئن هستید؟"],
	]
	for r in stress_rows:
		var l := UiTheme.label(str(r[1]), str(r[0]), false)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sgrid.add_child(l)

	var bottom := HBoxContainer.new()
	bottom.layout_direction = Control.LAYOUT_DIRECTION_RTL
	bottom.add_theme_constant_override("separation", 14)
	col.add_child(bottom)

	var pal := PanelContainer.new()
	pal.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pal.add_theme_stylebox_override("panel", UiTheme.card_style())
	bottom.add_child(pal)
	var pcol := VBoxContainer.new()
	pcol.layout_direction = Control.LAYOUT_DIRECTION_RTL
	pcol.add_theme_constant_override("separation", 10)
	pal.add_child(pcol)
	pcol.add_child(UiTheme.label("پالت V6 و کنتراست", "LabelStrong"))
	var swatches := HBoxContainer.new()
	swatches.layout_direction = Control.LAYOUT_DIRECTION_LTR
	swatches.add_theme_constant_override("separation", 6)
	pcol.add_child(swatches)
	for pair in [
		["BG", UiTheme.COLOR_BG], ["SURF", UiTheme.COLOR_SURFACE], ["LOW", UiTheme.COLOR_SURFACE_LOW],
		["CONT", UiTheme.COLOR_SURFACE_CONTAINER], ["HIGH", UiTheme.COLOR_SURFACE_HIGH],
		["PRIM", UiTheme.COLOR_PRIMARY], ["CTA", UiTheme.COLOR_PRIMARY_CONTAINER],
		["INFO", UiTheme.COLOR_INFO], ["OK", UiTheme.COLOR_SUCCESS],
		["WARN", UiTheme.COLOR_WARNING], ["ERR", UiTheme.COLOR_ERROR],
	]:
		var chip := PanelContainer.new()
		chip.custom_minimum_size = Vector2(64, 34)
		chip.add_theme_stylebox_override("panel", UiTheme.box(pair[1], UiTheme.RADIUS_SM, UiTheme.COLOR_OUTLINE_VARIANT, 1, Vector4(4, 4, 4, 4)))
		var ink: Color = UiTheme.COLOR_ON_ACCENT if pair[1].get_luminance() > 0.25 else UiTheme.COLOR_ON_SURFACE
		var lbl := UiTheme.ltr_label(str(pair[0]), "MetaStrongLabel")
		lbl.add_theme_font_size_override("font_size", 13)
		lbl.add_theme_color_override("font_color", ink)
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		chip.add_child(lbl)
		swatches.add_child(chip)
	var btns := HBoxContainer.new()
	btns.layout_direction = Control.LAYOUT_DIRECTION_RTL
	btns.add_theme_constant_override("separation", 10)
	pcol.add_child(btns)
	btns.add_child(UiTheme.make_button("شروع رانندگی", "SpecimenPrimary", true, Vector2(180, 56), "primary", "play"))
	btns.add_child(UiTheme.make_button("انصراف", "SpecimenSecondary", false, Vector2(130, 56), "secondary"))
	btns.add_child(UiTheme.make_button("بازنشانی", "SpecimenDanger", false, Vector2(130, 56), "danger", "reset"))

	var motion := PanelContainer.new()
	motion.custom_minimum_size = Vector2(360, 0)
	motion.add_theme_stylebox_override("panel", UiTheme.card_style())
	bottom.add_child(motion)
	var mcol := VBoxContainer.new()
	mcol.layout_direction = Control.LAYOUT_DIRECTION_RTL
	mcol.add_theme_constant_override("separation", 6)
	motion.add_child(mcol)
	mcol.add_child(UiTheme.label("حرکت و دسترسی", "LabelStrong"))
	mcol.add_child(UiTheme.label("ورود M01: محو ۱۸۰ms + جابه‌جایی دیداری ۲۴۰ms (offset_transform — بدون تغییر چیدمان).", "HintLabel", true))
	mcol.add_child(UiTheme.label("کاهش حرکت: جابه‌جایی = ۰ms · محو ≤ ۹۰ms · چرخش اسپینر و فلاش عکس خاموش.", "HintLabel", true))

	for _i in range(8):
		await process_frame
	RenderingServer.force_draw()
	await process_frame
	var img := root.get_texture().get_image()
	var path := out_dir.path_join("v6_typography_specimen_1280x960.png")
	var err := img.save_png(path)
	print("SPECIMEN %s err=%d (%dx%d)" % [path, err, img.get_width(), img.get_height()])
	quit(0 if err == OK else 1)


func _card(parent: Control, heading: String, rows: Array) -> void:
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.add_theme_stylebox_override("panel", UiTheme.card_style())
	parent.add_child(card)
	var v := VBoxContainer.new()
	v.layout_direction = Control.LAYOUT_DIRECTION_RTL
	v.add_theme_constant_override("separation", 12)
	card.add_child(v)
	var h := UiTheme.label(heading, "MetaStrongLabel")
	h.add_theme_color_override("font_color", UiTheme.COLOR_PRIMARY)
	v.add_child(h)
	v.add_child(HSeparator.new())
	for r in rows:
		var l := UiTheme.label(str(r[1]), str(r[0]), true)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		v.add_child(l)
