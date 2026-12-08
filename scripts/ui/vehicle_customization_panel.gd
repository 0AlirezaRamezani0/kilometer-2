class_name VehicleCustomizationPanel
extends PanelContainer

## Card-based Studio: browse a horizontal category gallery, then open one
## focused editor. The car remains a live preview; data and reset are unchanged.
## The garage owns screen navigation; all category content is RTL.

signal customization_changed(cfg: Dictionary)
signal reset_requested

const VISUAL_CATEGORY_LABELS := ["رنگ", "جنس و شیشه", "رینگ", "ارتفاع"]
const TUNING_CATEGORY_LABELS := ["موتور", "ترمز", "تعلیق", "لاستیک"]
const STUDIO_ACCENT := UiTheme.COLOR_PRIMARY
# Rendered pixels, not physical millimetres. Real-device DPI/safe-area testing
# remains necessary. Small windows get larger logical controls instead of
# squeezing the Persian labels or relying on the canvas scale alone.
const MIN_RENDERED_TARGET := 44.0
const MIN_RENDERED_CHOICE_TEXT := 14.0

var _vehicle_index: int = 0
var _config: Dictionary = VehicleCustomization.default_config()
var _syncing: bool = false
var _active_top_tab: int = 0
var _active_visual_category: int = 0
var _active_tuning_category: int = 0
var _is_compact: bool = false
var _tight_vertical: bool = false
var _built: bool = false
var _laying_out: bool = false
var _wrapped_focus_refresh_pending: bool = false
var _focus_visibility_request: int = 0
# Gallery and editor are distinct states; there is no permanent category dock.
var _split_navigation: bool = true
var _is_gallery: bool = true
var _material_stacked: bool = false
var _preferred_dock_height: float = 230.0

var _outer: VBoxContainer = null
var _editor_row: HBoxContainer = null
var _compact_reset_note: Label = null
var _navigation_row: HBoxContainer = null
var _navigation_spacer: Control = null
var _category_host: ScrollContainer = null
var _category_layer: Control = null
var _gallery_heading: Label = null
var _editor_back_btn: Button = null
var _editor_heading: Label = null
var _card_title_labels: Array[Label] = []
var _card_value_labels: Array[Label] = []
var _card_icon_rows: Array[Control] = []
var _card_paddings: Array[MarginContainer] = []
var _card_art_nodes: Array[Control] = []
var _card_ctas: Array[Control] = []
var _confirmation_surface: PanelContainer = null
var _footer: Control = null
var _paint_grid: GridContainer = null
var _rim_grid: GridContainer = null
var _material_columns: BoxContainer = null
var _tuning_columns: Array[BoxContainer] = []
var _tuning_choice_columns: Array[VBoxContainer] = []
var _tuning_insight_columns: Array[VBoxContainer] = []
var _header_subtitle: Label = null
var _title_car_label: Label = null
var _saved_chip: PanelContainer = null
var _saved_label: Label = null
var _sub_tabs: SettingsPanel.Segmented = null
var _visual_category_tabs: SettingsPanel.Segmented = null
var _tuning_category_tabs: SettingsPanel.Segmented = null
var _page_visual: VBoxContainer = null
var _page_tuning: VBoxContainer = null
var _visual_views: Array[Control] = []
var _tuning_views: Array[Control] = []
var _editor_hints: Array[Control] = []
var _editor_cards: Array[PanelContainer] = []
var _editor_bodies: Array[VBoxContainer] = []
var _editor_primary_labels: Array[Label] = []
var _editor_secondary_labels: Array[Label] = []

var _paint_name_label: Label = null
var _paint_buttons: Array[Button] = []
var _paint_group := ButtonGroup.new()
var _finish_seg: SettingsPanel.Segmented = null
var _tint_seg: SettingsPanel.Segmented = null
var _rim_name_label: Label = null
var _rim_buttons: Array[Button] = []
var _rim_group := ButtonGroup.new()
var _rim_category_button: Button = null
var _height_seg: SettingsPanel.Segmented = null
var _height_detail: Label = null
var _tuning_metrics: Array = []
var _engine_seg: SettingsPanel.Segmented = null
var _brake_seg: SettingsPanel.Segmented = null
var _suspension_seg: SettingsPanel.Segmented = null
var _grip_seg: SettingsPanel.Segmented = null

var _stats_panel: PanelContainer = null
var _speed_display: K2IconValueDisplay = null
var _force_display: K2IconValueDisplay = null
var _live_speed_lbl: Label = null
var _live_force_lbl: Label = null
var _footer_normal: HBoxContainer = null
var _footer_confirm: HBoxContainer = null
var _reset_btn: Button = null
var _reset_cancel_btn: Button = null
var _reset_confirm_btn: Button = null
var _reset_question: Label = null
var _saved_tween: Tween = null


## Large, native Button-backed colour choice. K2StatefulButton is an MIT-licensed
## adaptation of the reusable component; colour, shape and focus follow K2's theme.
class SwatchButton extends K2StatefulButton:
	var swatch_color: Color = Color.WHITE
	var is_factory: bool = false
	var _color_box := StyleBoxFlat.new()
	var pixels_per_unit: float = 1.0

	func _init(col: Color, factory: bool, label_fa: String, btn_name: String) -> void:
		swatch_color = col
		is_factory = factory
		name = btn_name
		toggle_mode = true
		text = ""
		tooltip_text = label_fa
		accessibility_name = label_fa
		custom_minimum_size = Vector2(48, 58)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		focus_mode = Control.FOCUS_ALL
		for kind in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
			add_theme_stylebox_override(kind, UiTheme.empty_box())
		_color_box.set_corner_radius_all(10)

	func set_render_scale(value: float) -> void:
		if not is_equal_approx(pixels_per_unit, value):
			pixels_per_unit = value
			queue_redraw()

	func _draw() -> void:
		# Selection has a vermilion ring + check; focus has its own white ring.
		# Scale the mark and outlines UP on a physically small rendered window.
		var px := maxf(pixels_per_unit, 0.1)
		var center := size * 0.5
		var shortest := minf(size.x, size.y)
		var focus_gap := maxf(7.0, 5.5 / px)
		var focus_width := maxf(2.0, 2.0 / px)
		var select_gap := maxf(4.0, 3.0 / px)
		var radius := maxf(1.0, minf(shortest * 0.32, shortest * 0.5 - focus_gap - focus_width))
		draw_circle(center, radius + select_gap, UiTheme.COLOR_SURFACE_HIGHEST, true, -1.0, true)
		draw_circle(center, radius, swatch_color, true, -1.0, true)
		draw_arc(center, radius, 0.0, TAU, 48, Color(1, 1, 1, 0.25), maxf(1.0, 1.0 / px), true)
		if button_pressed:
			draw_arc(center, radius + select_gap, 0.0, TAU, 48, STUDIO_ACCENT, maxf(3.0, 2.2 / px), true)
			var lum := swatch_color.r * 0.299 + swatch_color.g * 0.587 + swatch_color.b * 0.114
			var mark := UiTheme.COLOR_BG if lum > 0.55 else Color.WHITE
			var icon_size := int(round(minf(shortest * 0.40, maxf(20.0, 14.0 / px))))
			var icon := UiIcon.texture("check", icon_size)
			if icon != null:
				draw_texture_rect(icon, Rect2(center - Vector2.ONE * icon_size * 0.5, Vector2.ONE * icon_size), false, mark)
		elif is_factory:
			draw_circle(center, maxf(3.0, 2.0 / px), UiTheme.COLOR_SURFACE_HIGHEST)
		if has_focus():
			draw_arc(center, radius + focus_gap, 0.0, TAU, 48, UiTheme.COLOR_FOCUS, focus_width, true)


## Large, quiet, procedural category artwork uses only the game's own colours.
## It is decorative, while the named Button and actual preset remain accessible.
class CategoryArt extends Control:
	var kind: int = 0
	var preview_color: Color = UiTheme.COLOR_PRIMARY

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		resized.connect(queue_redraw)

	func _draw() -> void:
		var center := Vector2(size.x * 0.50, size.y * 0.54)
		var r := minf(size.x * 0.37, size.y * 0.31)
		if r < 5.0:
			return
		var line := maxf(1.5, r * 0.045)
		var ghost := Color(UiTheme.COLOR_ON_SURFACE_VARIANT, 0.30)
		var faint := Color(UiTheme.COLOR_ON_SURFACE_VARIANT, 0.12)
		var warm := Color(UiTheme.COLOR_PRIMARY, 0.46)
		match kind:
			0: # Actual current paint colour, with two neutral palette samples.
				draw_circle(center + Vector2(-r * 0.40, r * 0.06), r * 0.74, faint, true, -1.0, true)
				draw_circle(center + Vector2(r * 0.33, -r * 0.05), r * 0.76, Color(preview_color, 0.56), true, -1.0, true)
				draw_arc(center + Vector2(r * 0.33, -r * 0.05), r * 0.76, 0, TAU, 48, ghost, line, true)
				draw_circle(center + Vector2(-r * 0.72, -r * 0.62), r * 0.16, warm, true, -1.0, true)
			1: # A layered glass/material chip.
				var a := center + Vector2(-r * 0.90, r * 0.45)
				var b := center + Vector2(-r * 0.38, -r * 0.55)
				var c := center + Vector2(r * 0.90, -r * 0.55)
				var d := center + Vector2(r * 0.40, r * 0.45)
				draw_colored_polygon(PackedVector2Array([a, b, c, d]), faint)
				draw_polyline(PackedVector2Array([a, b, c, d, a]), ghost, line, true)
				draw_line(center + Vector2(-r * 0.42, r * 0.28), center + Vector2(r * 0.16, -r * 0.39), warm, line, true)
			2, 5, 7: # Wheel, brake disc and tyre use different concentric detail.
				draw_circle(center, r, faint, true, -1.0, true)
				draw_arc(center, r, 0, TAU, 64, ghost, line * 1.6, true)
				draw_arc(center, r * 0.64, 0, TAU, 64, warm if kind == 5 else ghost, line, true)
				draw_circle(center, r * 0.13, ghost, true, -1.0, true)
				for i in range(6 if kind == 5 else 5):
					var a := TAU * float(i) / float(6 if kind == 5 else 5)
					var ray := Vector2(cos(a), sin(a))
					if kind == 5:
						draw_circle(center + ray * r * 0.78, r * 0.045, warm, true, -1.0, true)
					else:
						draw_line(center + ray * r * 0.22, center + ray * r * 0.61, ghost, line * 2.2, true)
				if kind == 7:
					draw_arc(center, r * 1.12, -1.15, 1.15, 32, warm, line, true)
			3: # Height / stance marker.
				draw_line(center + Vector2(-r * 0.68, r * 0.55), center + Vector2(r * 0.68, r * 0.55), ghost, line, true)
				draw_line(center + Vector2(0, -r * 0.72), center + Vector2(0, r * 0.32), warm, line * 1.5, true)
				draw_polyline(PackedVector2Array([center + Vector2(-r * 0.25, -r * 0.42), center + Vector2(0, -r * 0.72), center + Vector2(r * 0.25, -r * 0.42)]), warm, line, true)
				draw_polyline(PackedVector2Array([center + Vector2(-r * 0.25, r * 0.02), center + Vector2(0, r * 0.32), center + Vector2(r * 0.25, r * 0.02)]), warm, line, true)
			4: # Engine / performance, no invented performance value.
				var bolt := PackedVector2Array([center + Vector2(r * 0.12, -r), center + Vector2(-r * 0.66, r * 0.08), center + Vector2(-r * 0.09, r * 0.08), center + Vector2(-r * 0.22, r), center + Vector2(r * 0.70, -r * 0.16), center + Vector2(r * 0.10, -r * 0.16)])
				draw_colored_polygon(bolt, Color(UiTheme.COLOR_PRIMARY, 0.20))
				draw_polyline(PackedVector2Array([bolt[0], bolt[1], bolt[2], bolt[3], bolt[4], bolt[5], bolt[0]]), warm, line, true)
			6: # Stylised suspension spring.
				var points := PackedVector2Array([center + Vector2(0, -r), center + Vector2(0, -r * 0.75), center + Vector2(-r * 0.48, -r * 0.60), center + Vector2(r * 0.48, -r * 0.30), center + Vector2(-r * 0.48, 0), center + Vector2(r * 0.48, r * 0.30), center + Vector2(-r * 0.48, r * 0.60), center + Vector2(0, r * 0.75), center + Vector2(0, r)])
				draw_polyline(points, ghost, line * 1.4, true)
				draw_line(center + Vector2(-r * 0.6, r), center + Vector2(r * 0.6, r), warm, line, true)

func _ready() -> void:
	# The host uses physical LTR full-width anchors; the content inside is RTL.
	# Keeping the shell LTR avoids mirrored anchors changing camera reservation.
	layout_direction = Control.LAYOUT_DIRECTION_LTR
	theme = UiTheme.get_theme()
	# The stage remains visible between individual cards; unlike the old dock,
	# there is no single opaque slab behind navigation and editor content.
	add_theme_stylebox_override("panel", UiTheme.empty_box())
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	resized.connect(_on_resized)
	# A same-aspect window resize may leave the logical canvas/panel unchanged,
	# while still changing the number of rendered pixels per control.
	get_viewport().size_changed.connect(_on_resized)
	# Native follow_focus can use stale nested-container geometry immediately
	# after a resize. Recheck the focused editor choice after layout settles.
	get_viewport().gui_focus_changed.connect(_on_editor_focus_changed)
	visibility_changed.connect(_on_visibility_changed)
	# The garage starts closed. Do not allocate eight hidden editor trees and
	# their styles in the ordinary showroom; construct them once on first use.
	if is_visible_in_tree():
		_ensure_ui()

func _on_visibility_changed() -> void:
	if is_visible_in_tree():
		_ensure_ui()

func _ensure_ui() -> void:
	if _built:
		return
	_built = true
	_build_ui()
	_on_resized()


func _render_scale() -> float:
	var viewport := get_viewport()
	if viewport == null:
		return 1.0
	var logical_h := viewport.get_visible_rect().size.y
	return maxf(float(viewport.size.y) / logical_h, 0.1) if logical_h > 0.0 else 1.0


## Measure the whole button, not just its normal-state text. Persian labels,
## icons and focus/hover states must not compete for the same pixels. This is
## shared with the Studio header's back button to keep the rule consistent.
static func button_minimum_for_content(button: Button, target: float, font_size: int) -> Vector2:
	if button == null:
		return Vector2(target, target)
	var font := button.get_theme_font("font")
	var text_width := font.get_string_size(button.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x if not button.text.is_empty() else 0.0
	var text_height := font.get_height(font_size) if not button.text.is_empty() else 0.0
	var style_min := Vector2.ZERO
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		var style := button.get_theme_stylebox(state)
		if style != null:
			var state_min := style.get_minimum_size()
			style_min.x = maxf(style_min.x, state_min.x)
			style_min.y = maxf(style_min.y, state_min.y)
	var icon_width := float(button.icon.get_width()) if button.icon != null else 0.0
	var icon_height := float(button.icon.get_height()) if button.icon != null else 0.0
	var icon_limit := button.get_theme_constant("icon_max_width")
	if icon_width > 0.0 and icon_limit > 0:
		icon_width = minf(icon_width, float(icon_limit))
	var icon_gap := float(button.get_theme_constant("h_separation")) if icon_width > 0.0 and text_width > 0.0 else 0.0
	# Additional breathing room also covers Persian glyph overhang and rounding
	# when logical units are mapped onto a small physical window.
	var breathing_room := maxf(8.0, target * 0.10)
	var width := ceilf(maxf(target, text_width + icon_width + icon_gap + style_min.x + breathing_room))
	var height := ceilf(maxf(target, maxf(text_height, icon_height) + style_min.y + 4.0))
	return Vector2(width, height)


func _set_segment_minimums(seg: SettingsPanel.Segmented, target: float, font_size: int) -> float:
	if seg == null:
		return 0.0
	var total := float(maxi(0, seg.item_count - 1) * seg.get_theme_constant("separation"))
	for button in seg._buttons:
		button.add_theme_font_size_override("font_size", font_size)
		button.custom_minimum_size = button_minimum_for_content(button, target, font_size)
		total += button.custom_minimum_size.x
	return total


## Measure cards, header and the first editable row using rendered pixels.
## The same reserved height is used in gallery and editor so the car does not
## jump when a card opens. Narrow galleries scroll horizontally with focus.
func configure_for_available_space(available_width: float, canvas_height: float) -> float:
	# Reserve usable control space first; the car preview yields before buttons
	# are compressed. Scroll remains available when even this cannot fit.
	var base_height := clampf(canvas_height * 0.35, 210.0, 300.0)
	if not _built or _laying_out or available_width <= 0.0 or _category_layer == null:
		return base_height
	_laying_out = true
	var viewport := get_viewport()
	var px := _render_scale()
	var target := maxf(48.0, ceilf(MIN_RENDERED_TARGET / px) + 1.0)
	var usable_height_px := maxf(0.0, canvas_height * px)
	_is_compact = usable_height_px < 560.0 or canvas_height < 540.0
	_tight_vertical = usable_height_px < 280.0
	# On very short windows a fixed dock minimum would leave only a tiny
	# postage-stamp car preview. Keep one full-size choice reachable through
	# the existing focus-aware editor scroll instead of reserving empty space.
	if _tight_vertical:
		base_height = 0.0
	var choice_font := maxi(UiTheme.TYPE_CAPTION, ceili(MIN_RENDERED_CHOICE_TEXT / px))
	var heading_font := maxi(17, ceili(15.0 / px))
	var secondary_font := maxi(UiTheme.TYPE_CAPTION, ceili(13.0 / px))
	var icon_size := maxi(18, ceili(16.0 / px))
	# Spacing is a rendered-pixel floor, not a ratio-based compression. Even
	# when the preview becomes small, adjacent controls remain visually apart.
	var gap := maxi(10, ceili(8.0 / px))
	_outer.add_theme_constant_override("separation", gap)
	_navigation_row.add_theme_constant_override("separation", gap)
	if _footer_confirm != null:
		_footer_confirm.add_theme_constant_override("separation", gap)
	for seg in [_sub_tabs, _visual_category_tabs, _tuning_category_tabs, _finish_seg, _tint_seg, _height_seg, _engine_seg, _brake_seg, _suspension_seg, _grip_seg]:
		if seg != null:
			seg.set_spacing(gap)
	_sub_tabs.get_button(0).icon = UiIcon.texture("car", icon_size)
	_sub_tabs.get_button(1).icon = UiIcon.texture("engine", icon_size)
	_reset_btn.icon = UiIcon.texture("reset", icon_size)
	_editor_back_btn.icon = UiIcon.texture("back", icon_size)
	var mode_width := _set_segment_minimums(_sub_tabs, target, choice_font)
	_sub_tabs.custom_minimum_size.x = mode_width
	var choice_widths := {}
	for seg in [_finish_seg, _tint_seg, _height_seg, _engine_seg, _brake_seg, _suspension_seg, _grip_seg]:
		choice_widths[seg.name] = _set_segment_minimums(seg, target, choice_font)
	for button in [_reset_btn, _reset_cancel_btn, _reset_confirm_btn, _editor_back_btn]:
		button.add_theme_font_size_override("font_size", choice_font)
		button.custom_minimum_size = button_minimum_for_content(button, target, choice_font)
	_reset_question.add_theme_font_size_override("font_size", choice_font)
	_gallery_heading.add_theme_font_size_override("font_size", heading_font)
	_editor_heading.add_theme_font_size_override("font_size", heading_font)
	_compact_reset_note.add_theme_font_size_override("font_size", choice_font)
	# An optional heading disappears before it can squeeze the real controls.
	var room_for_heading := available_width * px >= 720.0
	_gallery_heading.set_meta("room", room_for_heading)
	_update_editor_heading_fit(available_width)

	for label in _editor_primary_labels:
		label.add_theme_font_size_override("font_size", heading_font)
	for label in _editor_secondary_labels:
		label.add_theme_font_size_override("font_size", secondary_font)
	for hint in _editor_hints:
		if hint != null:
			# Keep the title and full choice row visible before optional prose.
			hint.visible = not _is_compact and not (hint is Label)
	var editor_padding := maxf(8.0, ceilf(6.0 / px))
	for body in _editor_bodies:
		body.add_theme_constant_override("separation", gap)
	for card in _editor_cards:
		var style := card.get_theme_stylebox("panel") as StyleBoxFlat
		if style != null:
			style.content_margin_top = editor_padding
			style.content_margin_bottom = editor_padding

	# The card skeleton adapts before touch targets or the Persian title shrink.
	var show_icons := usable_height_px >= 500.0
	var show_values := usable_height_px >= 320.0
	var card_height_px := 130.0 if show_icons else (75.0 if show_values else 50.0)
	var card_height := maxf(target, ceilf(card_height_px / px))
	var card_font := maxi(17, ceili(MIN_RENDERED_CHOICE_TEXT / px))
	for i in range(_card_title_labels.size()):
		_card_title_labels[i].add_theme_font_size_override("font_size", card_font)
		_card_value_labels[i].add_theme_font_size_override("font_size", secondary_font)
		_card_icon_rows[i].visible = show_icons
		_card_value_labels[i].visible = show_values
		_card_art_nodes[i].visible = show_icons
		_card_ctas[i].visible = show_icons
		var margin := maxi(8, ceili(8.0 / px))
		_card_paddings[i].add_theme_constant_override("margin_left", margin)
		_card_paddings[i].add_theme_constant_override("margin_right", margin)
		_card_paddings[i].add_theme_constant_override("margin_top", 3 if _tight_vertical else margin)
		_card_paddings[i].add_theme_constant_override("margin_bottom", 3 if _tight_vertical else margin)
	var category_width := 0.0
	for seg in [_visual_category_tabs, _tuning_category_tabs]:
		var total := float(maxi(0, seg.item_count - 1) * gap)
		for button in seg._buttons:
			var title := button.find_child("CardTitle", true, false) as Label
			var measured := title.get_theme_font("font").get_string_size(title.text, HORIZONTAL_ALIGNMENT_LEFT, -1, card_font).x
			button.custom_minimum_size = Vector2(maxf(target, ceilf(measured + maxf(18.0, 16.0 / px))), card_height)
			total += button.custom_minimum_size.x
		category_width = maxf(category_width, total)
	_category_layer.custom_minimum_size = Vector2(category_width, card_height)
	var scrollbar_height := ceilf(12.0 / px) if category_width > available_width else 0.0
	_category_host.custom_minimum_size = Vector2(0, card_height + scrollbar_height)
	var footer_width := _reset_btn.get_combined_minimum_size().x
	if not _footer_confirm.visible:
		_footer.custom_minimum_size.x = footer_width
	_footer.custom_minimum_size.y = maxf(target, maxf(_reset_btn.custom_minimum_size.y, maxf(_reset_cancel_btn.custom_minimum_size.y, _reset_confirm_btn.custom_minimum_size.y)))

	if _stats_panel != null:
		_stats_panel.visible = not _is_gallery and _active_top_tab == 1 and not _is_compact and available_width >= 1050.0 and (viewport == null or viewport.size.x >= 1100)
	var stats_width := _stats_panel.get_combined_minimum_size().x + 10.0 if _stats_panel != null and _stats_panel.visible else 0.0
	# Leave space for the editor's vertical scrollbar as well as its panel
	# margins. Otherwise two columns can appear to fit at the threshold while
	# the scroll track pushes the whole card outside the available canvas.
	var scroll_gutter := maxf(16.0, ceilf(10.0 / px))
	var editor_width := maxf(target, available_width - stats_width - 32.0 - scroll_gutter)
	for swatch in _paint_buttons + _rim_buttons:
		swatch.custom_minimum_size = Vector2(target, maxf(54.0 if _is_compact else 66.0, target))
		(swatch as SwatchButton).set_render_scale(px)
	for spec in [[_paint_grid, _paint_buttons.size()], [_rim_grid, _rim_buttons.size()]]:
		var grid := spec[0] as GridContainer
		if grid != null:
			grid.add_theme_constant_override("h_separation", gap)
			grid.add_theme_constant_override("v_separation", gap)
			grid.columns = clampi(floori((editor_width + float(gap)) / (target + float(gap))), 1, int(spec[1]))
	if _material_columns != null:
		_material_columns.add_theme_constant_override("separation", maxi(18, ceili(12.0 / px)))
		# A wrapping group's minimum width is only one button. Use the measured
		# FULL row width for the two-column decision so panels do not crowd.
		var finish_width := float(choice_widths[_finish_seg.name])
		var tint_width := float(choice_widths[_tint_seg.name])
		_material_stacked = editor_width < finish_width + tint_width + float(_material_columns.get_theme_constant("separation"))
		_material_columns.vertical = _material_stacked
	var tuning_segs := [_engine_seg, _brake_seg, _suspension_seg, _grip_seg]
	for i in range(_tuning_columns.size()):
		var columns := _tuning_columns[i]
		var choices := _tuning_choice_columns[i]
		var insight := _tuning_insight_columns[i]
		columns.add_theme_constant_override("separation", maxi(18, ceili(12.0 / px)))
		var row_width := maxf(choices.get_combined_minimum_size().x, float(choice_widths[tuning_segs[i].name]))
		columns.vertical = editor_width < row_width + insight.get_combined_minimum_size().x + float(columns.get_theme_constant("separation"))
	var heading_height := _editor_primary_labels[0].get_combined_minimum_size().y if not _editor_primary_labels.is_empty() else float(heading_font) * 1.5
	var editor_minimum := (editor_padding * 2.0 + target) if _tight_vertical else (editor_padding * 2.0 + heading_height + target + float(gap))
	var nav_height := maxf(_sub_tabs.get_combined_minimum_size().y, maxf(_editor_back_btn.get_combined_minimum_size().y, _footer.custom_minimum_size.y))
	var required := nav_height + float(_outer.get_theme_constant("separation")) + maxf(card_height + scrollbar_height, editor_minimum)
	_preferred_dock_height = maxf(base_height, required)
	_apply_view_state()
	_wire_focus_routes()
	_laying_out = false
	return _preferred_dock_height


func _on_resized() -> void:
	if not _built or not is_inside_tree():
		return
	var vp := get_viewport()
	var usable_height := vp.get_visible_rect().size.y if vp != null else 720.0
	if vp != null:
		var safe := UiTheme.safe_insets(vp)
		usable_height = maxf(0.0, usable_height - safe.y - safe.w)
	configure_for_available_space(size.x, usable_height)
	if vp != null and not _is_gallery and _editor_row != null:
		var focused := vp.gui_get_focus_owner()
		if focused != null and _editor_row.is_ancestor_of(focused):
			_ensure_choice_visible_after_layout(focused)


func _build_ui() -> void:
	_outer = VBoxContainer.new()
	_outer.name = "CustomizationWorkbench"
	_outer.layout_direction = Control.LAYOUT_DIRECTION_RTL
	_outer.add_theme_constant_override("separation", 10)
	_outer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_outer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_outer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_outer)

	_navigation_row = HBoxContainer.new()
	_navigation_row.name = "CustomizationHeader"
	_navigation_row.layout_direction = Control.LAYOUT_DIRECTION_RTL
	_navigation_row.add_theme_constant_override("separation", 10)
	_navigation_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_outer.add_child(_navigation_row)
	_sub_tabs = _make_segmented("CustomizationSubTabs", ["ظاهر", "تیونینگ"], "mode")
	_sub_tabs.size_flags_horizontal = Control.SIZE_FILL
	_sub_tabs.get_button(0).icon = UiIcon.texture("car", 18)
	_sub_tabs.get_button(1).icon = UiIcon.texture("engine", 18)
	_sub_tabs.get_button(0).accessibility_name = "دسته‌های ظاهر خودرو"
	_sub_tabs.get_button(1).accessibility_name = "دسته‌های تیونینگ فنی"
	_sub_tabs.item_selected.connect(_select_sub_tab)
	_navigation_row.add_child(_sub_tabs)
	_gallery_heading = UiTheme.label("یک بخش را انتخاب کن", "LabelStrong")
	_gallery_heading.name = "GalleryHeading"
	_gallery_heading.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_gallery_heading.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_navigation_row.add_child(_gallery_heading)
	_editor_back_btn = UiTheme.make_button("همهٔ بخش‌ها", "StudioCardsBackButton", false, Vector2(135, 50), "secondary", "back")
	_editor_back_btn.accessibility_name = "بازگشت به کارت‌های شخصی‌سازی"
	_editor_back_btn.pressed.connect(func() -> void: show_category_gallery(true))
	_navigation_row.add_child(_editor_back_btn)
	_editor_heading = UiTheme.label("", "LabelStrong")
	_editor_heading.name = "StudioEditorHeading"
	_editor_heading.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_editor_heading.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_navigation_row.add_child(_editor_heading)
	_navigation_spacer = Control.new()
	_navigation_spacer.name = "StudioNavSpacer"
	_navigation_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_navigation_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_navigation_row.add_child(_navigation_spacer)
	_build_footer(_navigation_row)

	# Four large category cards at a time. This is a scrollable horizontal row,
	# not the old permanently visible segmented category bar.
	_category_host = ScrollContainer.new()
	_category_host.name = "StudioCategoryRail"
	_category_host.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	_category_host.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_category_host.follow_focus = true
	_category_host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_category_host.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_outer.add_child(_category_host)
	_category_layer = Control.new()
	_category_layer.name = "CategoryCardsLayer"
	_category_layer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_category_layer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_category_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_category_host.add_child(_category_layer)
	_visual_category_tabs = _make_segmented("AppearanceCategoryTabs", VISUAL_CATEGORY_LABELS, "category")
	_visual_category_tabs.set_anchors_preset(Control.PRESET_FULL_RECT)
	_visual_category_tabs.item_selected.connect(_select_visual_category)
	_category_layer.add_child(_visual_category_tabs)
	_rim_category_button = _visual_category_tabs.get_button(2)
	_tuning_category_tabs = _make_segmented("TuningCategoryTabs", TUNING_CATEGORY_LABELS, "category")
	_tuning_category_tabs.set_anchors_preset(Control.PRESET_FULL_RECT)
	_tuning_category_tabs.item_selected.connect(_select_tuning_category)
	_category_layer.add_child(_tuning_category_tabs)
	_decorate_category_cards(_visual_category_tabs, 0, ["رنگ بدنه", "جنس و شیشه", "رنگ رینگ", "ارتفاع خودرو"], ["car", "tune", "wheel", "throttle"])
	_decorate_category_cards(_tuning_category_tabs, 1, ["موتور", "ترمز", "تعلیق", "لاستیک"], ["engine", "brake", "tools", "wheel"])

	_editor_row = HBoxContainer.new()
	_editor_row.name = "StudioEditorRow"
	_editor_row.layout_direction = Control.LAYOUT_DIRECTION_RTL
	_editor_row.add_theme_constant_override("separation", 10)
	_editor_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_editor_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_outer.add_child(_editor_row)
	_compact_reset_note = UiTheme.label("بازنشانی فقط روی همین خودرو اعمال می‌شود.", "CaptionLabel")
	_compact_reset_note.name = "CompactResetNote"
	_compact_reset_note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_compact_reset_note.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_compact_reset_note.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_compact_reset_note.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_outer.add_child(_compact_reset_note)
	var content_host := Control.new()
	content_host.name = "CustomizationContentHost"
	content_host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content_host.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content_host.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_editor_row.add_child(content_host)
	_build_visual_page(content_host)
	_build_tuning_page(content_host)
	_build_stats(_editor_row)
	_sub_tabs.select(0)
	_select_sub_tab(0)
	_select_visual_category(0)
	_select_tuning_category(0)
	_apply_view_state()
	_wire_focus_routes()


## The cards show the real current preset, not invented attributes. The whole
## tile remains one Button, with an explicit accessibility name and focus ring.
func _decorate_category_cards(seg: SettingsPanel.Segmented, group: int, titles: Array, icons: Array) -> void:
	for i in range(seg.item_count):
		var button := seg.get_button(i)
		button.text = ""
		button.tooltip_text = "ویرایش " + str(titles[i])
		button.accessibility_name = "ویرایش " + str(titles[i])
		button.clip_contents = true
		var artwork := CategoryArt.new()
		artwork.name = "CategoryArtwork"
		artwork.kind = group * 4 + i
		# Parent buttons are RTL, which mirrors these anchors: reserve the
		# physical left-hand third for art and the right for Persian text.
		artwork.anchor_left = 0.62
		artwork.anchor_right = 0.98
		artwork.anchor_top = 0.0
		artwork.anchor_bottom = 1.0
		button.add_child(artwork)
		_card_art_nodes.append(artwork)
		var pad := MarginContainer.new()
		pad.name = "CardPadding"
		pad.set_anchors_preset(Control.PRESET_FULL_RECT)
		pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
		button.add_child(pad)
		_card_paddings.append(pad)
		var col := VBoxContainer.new()
		col.layout_direction = Control.LAYOUT_DIRECTION_RTL
		col.add_theme_constant_override("separation", 5)
		col.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pad.add_child(col)
		var top := HBoxContainer.new()
		top.layout_direction = Control.LAYOUT_DIRECTION_RTL
		top.mouse_filter = Control.MOUSE_FILTER_IGNORE
		col.add_child(top)
		_card_icon_rows.append(top)
		var icon := UiIcon.make(str(icons[i]), 23, UiTheme.COLOR_PRIMARY)
		top.add_child(icon)
		var spacer := Control.new()
		spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		top.add_child(spacer)
		var number := UiTheme.ltr_label("%02d" % (i + 1), "CaptionLabel")
		number.add_theme_color_override("font_color", UiTheme.COLOR_ON_SURFACE_VARIANT)
		number.mouse_filter = Control.MOUSE_FILTER_IGNORE
		top.add_child(number)
		var title := UiTheme.label(str(titles[i]), "LabelStrong")
		title.name = "CardTitle"
		title.clip_text = true
		title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		title.mouse_filter = Control.MOUSE_FILTER_IGNORE
		col.add_child(title)
		_card_title_labels.append(title)
		var value := UiTheme.label("", "CaptionLabel")
		value.name = "CardValue"
		value.clip_text = true
		value.add_theme_color_override("font_color", UiTheme.COLOR_ON_SURFACE_VARIANT)
		value.mouse_filter = Control.MOUSE_FILTER_IGNORE
		col.add_child(value)
		_card_value_labels.append(value)
		var breathing := Control.new()
		breathing.size_flags_vertical = Control.SIZE_EXPAND_FILL
		breathing.mouse_filter = Control.MOUSE_FILTER_IGNORE
		col.add_child(breathing)
		var cta := UiTheme.label("ویرایش  ←", "MetaStrongLabel")
		cta.add_theme_color_override("font_color", UiTheme.COLOR_PRIMARY)
		cta.add_theme_font_size_override("font_size", UiTheme.TYPE_CAPTION)
		cta.mouse_filter = Control.MOUSE_FILTER_IGNORE
		col.add_child(cta)
		_card_ctas.append(cta)
		var index := i
		button.pressed.connect(func() -> void:
			if _is_gallery and not _footer_confirm.visible:
				open_editor(group, index))


func _refresh_gallery_values() -> void:
	if _card_value_labels.size() != 8:
		return
	var values := [
		str(VehicleCustomization.PAINT_PRESETS[int(_config["paint_index"])]["name_fa"]),
		str(VehicleCustomization.FINISH_PRESETS[int(_config["finish_index"])]["name_fa"]) + " · " + str(VehicleCustomization.TINT_PRESETS[int(_config["tint_index"])]["name_fa"]),
		str(VehicleCustomization.RIM_PRESETS[int(_config["rim_index"])]["name_fa"]),
		str(VehicleCustomization.RIDE_HEIGHT_PRESETS[int(_config["ride_height_index"])]["name_fa"]),
		str(VehicleCustomization.ENGINE_PRESETS[int(_config["engine_level"])]["name_fa"]),
		str(VehicleCustomization.BRAKE_PRESETS[int(_config["brake_level"])]["name_fa"]),
		str(VehicleCustomization.SUSPENSION_PRESETS[int(_config["suspension_level"])]["name_fa"]),
		str(VehicleCustomization.GRIP_PRESETS[int(_config["grip_level"])]["name_fa"]),
	]
	(_card_art_nodes[0] as CategoryArt).preview_color = VehicleCustomization.resolve_paint_color(_vehicle_index, _config)
	_card_art_nodes[0].queue_redraw()
	for i in range(values.size()):
		_card_value_labels[i].text = values[i]
		var seg := _visual_category_tabs if i < 4 else _tuning_category_tabs
		var button := seg.get_button(i % 4)
		var title := _card_title_labels[i].text
		button.accessibility_name = "ویرایش %s؛ مقدار فعلی: %s" % [title, values[i]]
		button.tooltip_text = button.accessibility_name
	_refresh_editor_heading()


func _refresh_editor_heading() -> void:
	if _editor_heading == null or _card_value_labels.size() != 8:
		return
	var idx := _active_top_tab * 4 + (_active_visual_category if _active_top_tab == 0 else _active_tuning_category)
	_editor_heading.text = _card_title_labels[idx].text + "  ·  " + _card_value_labels[idx].text
	if _built and size.x > 0.0:
		_update_editor_heading_fit(size.x)


## Show the current section/value even on a short window whenever the measured
## text fits between Back and Reset; hide it before it can squeeze either target.
func _update_editor_heading_fit(available_width: float) -> void:
	if _editor_heading == null or _editor_back_btn == null or _reset_btn == null or _navigation_row == null:
		return
	var font := _editor_heading.get_theme_font("font")
	var font_size := _editor_heading.get_theme_font_size("font_size")
	var text_width := font.get_string_size(_editor_heading.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var gap := float(_navigation_row.get_theme_constant("separation"))
	var required := text_width + _editor_back_btn.get_combined_minimum_size().x + _reset_btn.get_combined_minimum_size().x + gap * 3.0 + 8.0
	var fits := not _editor_heading.text.is_empty() and available_width >= required
	_editor_heading.set_meta("room", fits)
	if _footer_confirm != null:
		_editor_heading.visible = fits and not _is_gallery and not _footer_confirm.visible


## Explicit directional focus handles RTL, split navigation, stacked material
## columns and multi-row swatches. Geometry guesses alone cannot do this reliably.
func _horizontal_route(buttons: Array, right_edge: Control = null, left_edge: Control = null) -> void:
	for i in range(buttons.size()):
		var b := buttons[i] as Control
		var right := buttons[i - 1] as Control if i > 0 else (right_edge if right_edge != null else b)
		var left := buttons[i + 1] as Control if i + 1 < buttons.size() else (left_edge if left_edge != null else b)
		b.focus_neighbor_right = b.get_path_to(right)
		b.focus_neighbor_left = b.get_path_to(left)


func _swatch_routes(buttons: Array[Button], columns: int, category: Button) -> void:
	var cols := maxi(columns, 1)
	for i in range(buttons.size()):
		var b := buttons[i]
		var right := buttons[i - 1] if i % cols > 0 else b
		var left := buttons[i + 1] if i % cols < cols - 1 and i + 1 < buttons.size() else b
		var up: Control = buttons[i - cols] if i >= cols else category
		var down: Control = buttons[i + cols] if i + cols < buttons.size() else b
		b.focus_neighbor_right = b.get_path_to(right)
		b.focus_neighbor_left = b.get_path_to(left)
		b.focus_neighbor_top = b.get_path_to(up)
		b.focus_neighbor_bottom = b.get_path_to(down)


func _wire_focus_routes() -> void:
	if _sub_tabs == null or _visual_category_tabs == null or _finish_seg == null or _editor_back_btn == null or not is_inside_tree():
		return
	var appearance: Array = [_paint_buttons, _finish_seg._buttons, _rim_buttons, _height_seg._buttons]
	var tuning: Array = [_engine_seg._buttons, _brake_seg._buttons, _suspension_seg._buttons, _grip_seg._buttons]
	for spec in [[_visual_category_tabs, appearance, 0], [_tuning_category_tabs, tuning, 1]]:
		var categories := spec[0] as SettingsPanel.Segmented
		var editors: Array = spec[1]
		var mode := _sub_tabs.get_button(int(spec[2]))
		_horizontal_route(categories._buttons)
		for i in range(editors.size()):
			var nav := categories.get_button(i)
			var choices: Array = editors[i]
			nav.focus_neighbor_top = nav.get_path_to(mode)
			nav.focus_neighbor_bottom = nav.get_path_to(nav)
			for choice in choices:
				var b := choice as Control
				b.focus_neighbor_top = b.get_path_to(_editor_back_btn)
				b.focus_neighbor_bottom = b.get_path_to(b)
			if int(spec[2]) == 1 or i == 3:
				_horizontal_route(choices)
	# First-row swatches go up to the visible editor-back button, not a hidden card.
	_swatch_routes(_paint_buttons, _paint_grid.columns, _editor_back_btn)
	_swatch_routes(_rim_buttons, _rim_grid.columns, _editor_back_btn)
	var finish: Array = _finish_seg._buttons
	var tint: Array = _tint_seg._buttons
	_horizontal_route(finish, null, tint[0] as Control if not _material_stacked else null)
	_horizontal_route(tint, finish.back() as Control if not _material_stacked else null, null)
	for i in range(finish.size()):
		var b := finish[i] as Control
		var below: Control = tint[roundi(float(i) * float(tint.size() - 1) / float(maxi(1, finish.size() - 1)))] if _material_stacked else b
		b.focus_neighbor_bottom = b.get_path_to(below)
	for i in range(tint.size()):
		var b := tint[i] as Control
		var above: Control = finish[roundi(float(i) * float(finish.size() - 1) / float(maxi(1, tint.size() - 1)))] if _material_stacked else _editor_back_btn
		b.focus_neighbor_top = b.get_path_to(above)
		b.focus_neighbor_bottom = b.get_path_to(b)
	_horizontal_route(_sub_tabs._buttons, null, _reset_btn)
	_horizontal_route([_reset_cancel_btn, _reset_confirm_btn])
	_editor_back_btn.focus_neighbor_left = _editor_back_btn.get_path_to(_reset_btn if not _reset_btn.disabled else _editor_back_btn)
	_reset_btn.focus_neighbor_right = _reset_btn.get_path_to(_sub_tabs.get_button(1) if _is_gallery else _editor_back_btn)
	_reset_btn.focus_neighbor_left = _reset_btn.get_path_to(_reset_btn)
	_update_mode_focus_routes()
	_refresh_wrapped_focus_after_layout()


## The native flow container determines row positions on the next frame.
## Rewire only wrapped option groups using their actual geometry: left/right
## stay on the same row; up/down visit the nearest option on adjacent rows.
## The existing editor-back and stacked finish↔tint fallbacks remain intact.
func _refresh_wrapped_focus_after_layout() -> void:
	if _wrapped_focus_refresh_pending or not is_inside_tree():
		return
	_wrapped_focus_refresh_pending = true
	await get_tree().process_frame
	_wrapped_focus_refresh_pending = false
	if not is_inside_tree() or _is_gallery:
		return
	for seg in [_finish_seg, _tint_seg, _height_seg, _engine_seg, _brake_seg, _suspension_seg, _grip_seg]:
		if seg == null or not seg.is_visible_in_tree() or seg.item_count < 2:
			continue
		var first_y: float = seg.get_button(0).get_global_rect().get_center().y
		var wrapped := false
		for button in seg._buttons:
			if absf(button.get_global_rect().get_center().y - first_y) > 1.0:
				wrapped = true
				break
		if not wrapped:
			continue
		for button in seg._buttons:
			var origin: Vector2 = button.get_global_rect().get_center()
			var left: Control = button
			var right: Control = button
			var above: Control = null
			var below: Control = null
			var left_score := INF
			var right_score := INF
			var above_score := INF
			var below_score := INF
			for candidate in seg._buttons:
				if candidate == button:
					continue
				var delta: Vector2 = candidate.get_global_rect().get_center() - origin
				if absf(delta.y) < 1.0:
					if delta.x < -1.0 and absf(delta.x) < left_score:
						left = candidate
						left_score = absf(delta.x)
					elif delta.x > 1.0 and delta.x < right_score:
						right = candidate
						right_score = delta.x
				else:
					# Prioritize the closest row, then its nearest horizontal center.
					var score := absf(delta.y) * 10000.0 + absf(delta.x)
					if delta.y < -1.0 and score < above_score:
						above = candidate
						above_score = score
					elif delta.y > 1.0 and score < below_score:
						below = candidate
						below_score = score
			button.focus_neighbor_left = button.get_path_to(left)
			button.focus_neighbor_right = button.get_path_to(right)
			if above != null:
				button.focus_neighbor_top = button.get_path_to(above)
			if below != null:
				button.focus_neighbor_bottom = button.get_path_to(below)


func _update_mode_focus_routes() -> void:
	if _sub_tabs == null or _visual_category_tabs == null or _tuning_category_tabs == null or _editor_back_btn == null or not is_inside_tree():
		return
	var visual_mode := _sub_tabs.get_button(0)
	var tuning_mode := _sub_tabs.get_button(1)
	visual_mode.focus_neighbor_bottom = visual_mode.get_path_to(_visual_category_tabs.get_button(_active_visual_category))
	tuning_mode.focus_neighbor_bottom = tuning_mode.get_path_to(_tuning_category_tabs.get_button(_active_tuning_category))
	var choice := _current_editor_focus()
	if choice != null:
		_editor_back_btn.focus_neighbor_bottom = _editor_back_btn.get_path_to(choice)
	_reset_btn.focus_neighbor_bottom = _reset_btn.get_path_to((_visual_category_tabs if _active_top_tab == 0 else _tuning_category_tabs).get_button(0) if _is_gallery else _editor_back_btn)


func _make_segmented(seg_name: String, labels: Array, kind: String = "choice") -> SettingsPanel.Segmented:
	var seg := SettingsPanel.Segmented.new()
	seg.name = seg_name
	seg.add_theme_constant_override("separation", 6)
	for label_text in labels:
		seg.add_item(str(label_text))
	for i in range(seg.item_count):
		var b := seg.get_button(i)
		b.custom_minimum_size = Vector2(0, 50)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.clip_text = true
		var context := {
			"CustomizationSubTabs": "بخش شخصی‌سازی", "AppearanceCategoryTabs": "ظاهر",
			"TuningCategoryTabs": "تیونینگ", "FinishSegmented": "جنس رنگ",
			"TintSegmented": "تیرگی شیشه", "RideHeightSegmented": "ارتفاع",
			"EngineTuneSegmented": "موتور", "BrakeTuneSegmented": "ترمز",
			"SuspensionTuneSegmented": "تعلیق", "GripTuneSegmented": "لاستیک",
		}
		b.accessibility_name = "%s: %s" % [str(context.get(seg_name, "انتخاب")), str(labels[i])]
		b.add_theme_font_size_override("font_size", 14 if seg.item_count >= 4 else 15)
		_style_segment(b, kind)
	# Option rows wrap by their actual measured widths when space is tight;
	# category cards and mode navigation keep their original horizontal rail.
	if kind == "choice":
		seg.enable_wrapping(10)
	return seg


func _style_segment(b: Button, kind: String) -> void:
	if kind == "category":
		var pad := Vector4(7, 6, 7, 6)
		var normal := UiTheme.with_shadow(UiTheme.box(Color(UiTheme.COLOR_SURFACE_LOW, 0.96), 10, UiTheme.COLOR_OUTLINE, 1, pad), 8, 0.28, 3.0)
		var hover := UiTheme.box(UiTheme.COLOR_SURFACE_HIGHEST, 10, UiTheme.COLOR_OUTLINE, 1, pad)
		var selected := UiTheme.box(UiTheme.COLOR_SURFACE_HIGH, 10, STUDIO_ACCENT, 2, pad)
		b.add_theme_stylebox_override("normal", normal)
		b.add_theme_stylebox_override("hover", hover)
		b.add_theme_stylebox_override("pressed", selected)
		b.add_theme_stylebox_override("hover_pressed", selected)
		b.add_theme_stylebox_override("disabled", UiTheme.box(UiTheme.COLOR_SURFACE_LOW, 10, UiTheme.COLOR_OUTLINE_VARIANT, 1, pad))
		b.add_theme_stylebox_override("focus", UiTheme.focus_ring(11))
		return
	var pad := Vector4(7, 5, 7, 5)
	var normal := UiTheme.box(UiTheme.COLOR_SURFACE_HIGH if kind == "mode" else UiTheme.COLOR_SURFACE_CONTAINER, 5, UiTheme.COLOR_OUTLINE_VARIANT, 1, pad)
	var hover := UiTheme.box(UiTheme.COLOR_SURFACE_HIGHEST, 5, UiTheme.COLOR_OUTLINE, 1, pad)
	var selected_fill := UiTheme.COLOR_PRIMARY_CONTAINER if kind == "mode" else UiTheme.COLOR_SURFACE_HIGH.blend(UiTheme.COLOR_PRIMARY_TINT)
	var selected := UiTheme.box(selected_fill, 5, STUDIO_ACCENT, 2, pad)
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", hover)
	b.add_theme_stylebox_override("pressed", selected)
	b.add_theme_stylebox_override("hover_pressed", selected)
	b.add_theme_stylebox_override("disabled", UiTheme.box(UiTheme.COLOR_SURFACE_LOW, 5, UiTheme.COLOR_OUTLINE_VARIANT, 1, pad))
	b.add_theme_stylebox_override("focus", UiTheme.focus_ring(6))
	b.add_theme_color_override("font_color", UiTheme.COLOR_ON_SURFACE_VARIANT)
	b.add_theme_color_override("font_hover_color", UiTheme.COLOR_ON_SURFACE)
	b.add_theme_color_override("font_pressed_color", UiTheme.COLOR_ON_SURFACE)
	b.add_theme_color_override("font_hover_pressed_color", UiTheme.COLOR_ON_SURFACE)
	b.add_theme_color_override("icon_pressed_color", UiTheme.COLOR_ON_SURFACE)


func _make_editor_card(card_name: String) -> Dictionary:
	var card := PanelContainer.new()
	card.name = card_name
	card.set_anchors_preset(Control.PRESET_FULL_RECT)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	card.add_theme_stylebox_override("panel", UiTheme.with_shadow(UiTheme.box(Color(UiTheme.COLOR_SURFACE_LOW, 0.97), 10, UiTheme.COLOR_OUTLINE, 1, Vector4(16, 10, 16, 10)), 10, 0.30, 4.0))
	var scroll := ScrollContainer.new()
	scroll.name = card_name + "Scroll"
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	scroll.follow_focus = true
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	card.add_child(scroll)
	_editor_cards.append(card)
	var body := VBoxContainer.new()
	body.name = card_name + "Body"
	body.layout_direction = Control.LAYOUT_DIRECTION_RTL
	body.add_theme_constant_override("separation", 8)
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.add_child(body)
	_editor_bodies.append(body)
	return {"card": card, "body": body}


func _make_title_row(title_text: String) -> Dictionary:
	var row := HBoxContainer.new()
	row.layout_direction = Control.LAYOUT_DIRECTION_RTL
	row.add_theme_constant_override("separation", 8)
	var label := UiTheme.label(title_text, "LabelStrong")
	label.add_theme_font_size_override("font_size", 17)
	_editor_primary_labels.append(label)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(label)
	var value := UiTheme.label("", "MetaStrongLabel")
	value.add_theme_color_override("font_color", UiTheme.COLOR_PRIMARY)
	value.add_theme_font_size_override("font_size", UiTheme.TYPE_CAPTION)
	_editor_secondary_labels.append(value)
	row.add_child(value)
	return {"row": row, "value": value}


func _add_hint(body: VBoxContainer, text: String) -> void:
	var hint := UiTheme.label(text, "HintLabel", true)
	hint.add_theme_font_size_override("font_size", UiTheme.TYPE_CAPTION)
	body.add_child(hint)
	_editor_secondary_labels.append(hint)
	_editor_hints.append(hint)


func _build_visual_page(host: Control) -> void:
	_page_visual = VBoxContainer.new()
	_page_visual.name = "VisualCustomPage"
	_page_visual.layout_direction = Control.LAYOUT_DIRECTION_RTL
	_page_visual.add_theme_constant_override("separation", 10)
	_page_visual.set_anchors_preset(Control.PRESET_FULL_RECT)
	host.add_child(_page_visual)
	var body_host := Control.new()
	body_host.name = "AppearanceEditorHost"
	body_host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body_host.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_page_visual.add_child(body_host)

	var paint := _make_editor_card("AppearancePaintCard")
	body_host.add_child(paint["card"] as Control)
	_visual_views.append(paint["card"] as Control)
	var paint_body := paint["body"] as VBoxContainer
	var paint_header := _make_title_row("رنگ بدنه")
	_paint_name_label = paint_header["value"] as Label
	paint_body.add_child(paint_header["row"] as Control)
	_add_hint(paint_body, "رنگ دلخواهت را انتخاب کن؛ نتیجه همان لحظه روی خودرو دیده می‌شود.")
	var paint_grid := GridContainer.new()
	_paint_grid = paint_grid
	paint_grid.name = "PaintSwatchGrid"
	paint_grid.columns = 12
	paint_grid.layout_direction = Control.LAYOUT_DIRECTION_RTL
	paint_grid.add_theme_constant_override("h_separation", 5)
	paint_grid.add_theme_constant_override("v_separation", 5)
	paint_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	paint_body.add_child(paint_grid)
	for i in range(VehicleCustomization.PAINT_PRESETS.size()):
		var preset: Dictionary = VehicleCustomization.PAINT_PRESETS[i]
		var swatch := SwatchButton.new(preset["color"] as Color, bool(preset.get("factory", false)), str(preset["name_fa"]), "PaintSwatch%d" % i)
		swatch.button_group = _paint_group
		var idx := i
		swatch.pressed.connect(func() -> void: _set_field("paint_index", idx))
		paint_grid.add_child(swatch)
		_paint_buttons.append(swatch)
	_add_bottom_note(paint_body, "رنگ کارخانه با نقطه مشخص شده است.")

	var material := _make_editor_card("AppearanceFinishCard")
	body_host.add_child(material["card"] as Control)
	_visual_views.append(material["card"] as Control)
	var material_body := material["body"] as VBoxContainer
	var material_columns := BoxContainer.new()
	_material_columns = material_columns
	material_columns.name = "MaterialColumns"
	material_columns.layout_direction = Control.LAYOUT_DIRECTION_RTL
	material_columns.add_theme_constant_override("separation", 18)
	material_body.add_child(material_columns)
	var finish_column := VBoxContainer.new()
	finish_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	finish_column.add_theme_constant_override("separation", 6)
	material_columns.add_child(finish_column)
	var finish_title := UiTheme.label("جنس رنگ بدنه", "LabelStrong")
	_editor_primary_labels.append(finish_title)
	finish_column.add_child(finish_title)
	_finish_seg = _make_segmented("FinishSegmented", _preset_names(VehicleCustomization.FINISH_PRESETS))
	_finish_seg.item_selected.connect(func(idx: int) -> void: _set_field("finish_index", idx))
	finish_column.add_child(_finish_seg)
	var tint_column := VBoxContainer.new()
	tint_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tint_column.add_theme_constant_override("separation", 6)
	material_columns.add_child(tint_column)
	var tint_title := UiTheme.label("تیرگی شیشه", "LabelStrong")
	_editor_primary_labels.append(tint_title)
	tint_column.add_child(tint_title)
	_tint_seg = _make_segmented("TintSegmented", _preset_names(VehicleCustomization.TINT_PRESETS))
	_tint_seg.item_selected.connect(func(idx: int) -> void: _set_field("tint_index", idx))
	tint_column.add_child(_tint_seg)
	_add_bottom_note(material_body, "شیشهٔ چراغ‌ها تغییر نمی‌کند.")

	var rim_card := _make_editor_card("AppearanceRimCard")
	body_host.add_child(rim_card["card"] as Control)
	_visual_views.append(rim_card["card"] as Control)
	var rim_body := rim_card["body"] as VBoxContainer
	var rim_header := _make_title_row("رنگ رینگ‌ها")
	_rim_name_label = rim_header["value"] as Label
	rim_body.add_child(rim_header["row"] as Control)
	_add_hint(rim_body, "رنگ رینگ را جدا از لاستیک انتخاب کن.")
	var rim_grid := GridContainer.new()
	_rim_grid = rim_grid
	rim_grid.name = "RimSwatchGrid"
	rim_grid.columns = 8
	rim_grid.layout_direction = Control.LAYOUT_DIRECTION_RTL
	rim_grid.add_theme_constant_override("h_separation", 6)
	rim_grid.add_theme_constant_override("v_separation", 5)
	rim_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rim_body.add_child(rim_grid)
	for i in range(VehicleCustomization.RIM_PRESETS.size()):
		var preset: Dictionary = VehicleCustomization.RIM_PRESETS[i]
		var swatch := SwatchButton.new(preset["color"] as Color, bool(preset.get("factory", false)), str(preset["name_fa"]), "RimSwatch%d" % i)
		swatch.button_group = _rim_group
		var idx := i
		swatch.pressed.connect(func() -> void: _set_field("rim_index", idx))
		rim_grid.add_child(swatch)
		_rim_buttons.append(swatch)
	_add_bottom_note(rim_body, "حالت استاندارد با نقطه مشخص شده است.")

	var height := _make_editor_card("AppearanceHeightCard")
	body_host.add_child(height["card"] as Control)
	_visual_views.append(height["card"] as Control)
	var height_body := height["body"] as VBoxContainer
	var height_title := UiTheme.label("ارتفاع سیستم تعلیق", "LabelStrong")
	_editor_primary_labels.append(height_title)
	height_body.add_child(height_title)
	_add_hint(height_body, "ارتفاع خودرو را برای ظاهر و رانندگی دلخواه انتخاب کن.")
	_height_seg = _make_segmented("RideHeightSegmented", _preset_names(VehicleCustomization.RIDE_HEIGHT_PRESETS))
	_height_seg.item_selected.connect(func(idx: int) -> void: _set_field("ride_height_index", idx))
	height_body.add_child(_height_seg)
	var height_insight := PanelContainer.new()
	height_insight.add_theme_stylebox_override("panel", UiTheme.box(UiTheme.COLOR_SURFACE_CONTAINER, 10, UiTheme.COLOR_OUTLINE_VARIANT, 1, Vector4(12, 9, 12, 9)))
	height_body.add_child(height_insight)
	_height_detail = UiTheme.label("", "CaptionLabel")
	_height_detail.name = "RideHeightDetail"
	_height_detail.add_theme_font_size_override("font_size", 14)
	_editor_secondary_labels.append(_height_detail)
	height_insight.add_child(_height_detail)
	_add_bottom_note(height_body, "تغییر ارتفاع روی پیش‌نمایش خودرو دیده می‌شود.")


func _add_bottom_note(body: VBoxContainer, text: String) -> void:
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.add_child(spacer)
	var row := HBoxContainer.new()
	row.layout_direction = Control.LAYOUT_DIRECTION_RTL
	row.add_theme_constant_override("separation", 6)
	row.add_child(UiIcon.make("info", 14, UiTheme.COLOR_INFO))
	var note := UiTheme.label(text, "HintLabel", true)
	note.add_theme_font_size_override("font_size", UiTheme.TYPE_CAPTION)
	note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(note)
	_editor_secondary_labels.append(note)
	body.add_child(row)
	_editor_hints.append(row)


func _build_tuning_page(host: Control) -> void:
	_page_tuning = VBoxContainer.new()
	_page_tuning.name = "TuningCustomPage"
	_page_tuning.layout_direction = Control.LAYOUT_DIRECTION_RTL
	_page_tuning.add_theme_constant_override("separation", 10)
	_page_tuning.set_anchors_preset(Control.PRESET_FULL_RECT)
	host.add_child(_page_tuning)
	var body_host := Control.new()
	body_host.name = "TuningEditorHost"
	body_host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body_host.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_page_tuning.add_child(body_host)
	var specs := [
		["EngineTuneSegmented", "تقویت موتور", "نیرو و حداکثر سرعت خودرو را تنظیم کن.", VehicleCustomization.ENGINE_PRESETS, "engine_level", "مقادیر عملکرد نسبت به حالت کارخانه نشان داده می‌شوند."],
		["BrakeTuneSegmented", "سیستم ترمز", "قدرت ترمز را متناسب با سبک رانندگی انتخاب کن.", VehicleCustomization.BRAKE_PRESETS, "brake_level", "تغییر روی ترمز سرویس و ترمز دستی اعمال می‌شود."],
		["SuspensionTuneSegmented", "تعلیق و پایداری", "میان نرمی و پاسخ‌گویی در پیچ‌ها تعادل برقرار کن.", VehicleCustomization.SUSPENSION_PRESETS, "suspension_level", "انتخاب تعلیق روی رفتار خودرو اثر می‌گذارد."],
		["GripTuneSegmented", "چسبندگی لاستیک", "چسبندگی مناسب برای پیچ و شتاب‌گیری را انتخاب کن.", VehicleCustomization.GRIP_PRESETS, "grip_level", "این تنظیم روی فیزیک رانندگی اثر می‌گذارد."],
	]
	for i in range(specs.size()):
		var spec: Array = specs[i]
		var card_data := _make_editor_card("TuningCard%d" % i)
		body_host.add_child(card_data["card"] as Control)
		_tuning_views.append(card_data["card"] as Control)
		var body := card_data["body"] as VBoxContainer
		var columns := BoxContainer.new()
		_tuning_columns.append(columns)
		columns.name = "TuningColumns%d" % i
		columns.layout_direction = Control.LAYOUT_DIRECTION_RTL
		columns.add_theme_constant_override("separation", 18)
		body.add_child(columns)
		var choices := VBoxContainer.new()
		_tuning_choice_columns.append(choices)
		choices.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		choices.add_theme_constant_override("separation", 6)
		columns.add_child(choices)
		var choice_title := UiTheme.label(str(spec[1]), "LabelStrong")
		_editor_primary_labels.append(choice_title)
		choices.add_child(choice_title)
		var seg := _make_segmented(str(spec[0]), _preset_names(spec[3] as Array[Dictionary]))
		var field_key := str(spec[4])
		seg.item_selected.connect(func(idx: int) -> void: _set_field(field_key, idx))
		choices.add_child(seg)
		var insight_col := VBoxContainer.new()
		_tuning_insight_columns.append(insight_col)
		insight_col.custom_minimum_size.x = 280
		insight_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		columns.add_child(insight_col)
		_tuning_metrics.append(_make_tuning_insight(insight_col, i))
		_add_bottom_note(body, str(spec[5]))
		match i:
			0: _engine_seg = seg
			1: _brake_seg = seg
			2: _suspension_seg = seg
			3: _grip_seg = seg


## Honest, data-driven ratios: each bar is scaled to the highest available tier,
## while its label reports the current multiplier relative to the stock baseline.
func _make_tuning_insight(body: VBoxContainer, category: int) -> Array:
	var definitions := [
		[["نیروی موتور", "force_mult", 1.30], ["حداکثر سرعت", "speed_mult", 1.18]],
		[["قدرت ترمز", "brake_mult", 1.35]],
		[["سفتی فنر", "stiff_mult", 1.40], ["میرایی", "damp_mult", 1.28]],
		[["چسبندگی", "grip_mult", 1.22]],
	]
	var panel := PanelContainer.new()
	panel.name = "TuningInsight%d" % category
	panel.add_theme_stylebox_override("panel", UiTheme.box(UiTheme.COLOR_SURFACE_CONTAINER, UiTheme.RADIUS_MD, UiTheme.COLOR_OUTLINE_VARIANT, 1, Vector4(12, 8, 12, 9)))
	body.add_child(panel)
	var col := VBoxContainer.new()
	col.layout_direction = Control.LAYOUT_DIRECTION_RTL
	col.add_theme_constant_override("separation", 5)
	panel.add_child(col)
	var title := UiTheme.label("اثر تنظیم نسبت به حالت کارخانه", "MetaLabel")
	title.add_theme_font_size_override("font_size", UiTheme.TYPE_CAPTION)
	_editor_secondary_labels.append(title)
	col.add_child(title)
	var metrics_row := HBoxContainer.new()
	metrics_row.layout_direction = Control.LAYOUT_DIRECTION_RTL
	metrics_row.add_theme_constant_override("separation", 16)
	col.add_child(metrics_row)
	var result: Array = []
	for definition in definitions[category]:
		var metric_col := VBoxContainer.new()
		metric_col.layout_direction = Control.LAYOUT_DIRECTION_RTL
		metric_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		metric_col.add_theme_constant_override("separation", 4)
		metrics_row.add_child(metric_col)
		var metric_row := HBoxContainer.new()
		metric_row.layout_direction = Control.LAYOUT_DIRECTION_RTL
		metric_col.add_child(metric_row)
		var caption := UiTheme.label(str(definition[0]), "CaptionLabel")
		caption.add_theme_font_size_override("font_size", UiTheme.TYPE_CAPTION)
		_editor_secondary_labels.append(caption)
		caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		metric_row.add_child(caption)
		var value := UiTheme.label("", "LabelStrong")
		value.add_theme_font_size_override("font_size", UiTheme.TYPE_CAPTION)
		_editor_secondary_labels.append(value)
		metric_row.add_child(value)
		var bar := ProgressBar.new()
		bar.name = "MetricBar_" + str(definition[1])
		bar.min_value = 0.0
		bar.max_value = float(definition[2])
		bar.show_percentage = false
		bar.custom_minimum_size = Vector2(0, 6)
		bar.add_theme_stylebox_override("background", UiTheme.box(UiTheme.COLOR_SURFACE_BRIGHT, 999, Color.TRANSPARENT, 0, Vector4.ZERO))
		bar.add_theme_stylebox_override("fill", UiTheme.box(STUDIO_ACCENT, 999, Color.TRANSPARENT, 0, Vector4.ZERO))
		metric_col.add_child(bar)
		result.append({"field": str(definition[1]), "label": value, "bar": bar})
	return result

func _refresh_tuning_insights() -> void:
	var lists: Array = [VehicleCustomization.ENGINE_PRESETS, VehicleCustomization.BRAKE_PRESETS, VehicleCustomization.SUSPENSION_PRESETS, VehicleCustomization.GRIP_PRESETS]
	var fields := ["engine_level", "brake_level", "suspension_level", "grip_level"]
	for category in range(mini(_tuning_metrics.size(), lists.size())):
		var preset: Dictionary = lists[category][int(_config[fields[category]])]
		for metric in _tuning_metrics[category]:
			var amount := float(preset[str(metric["field"])])
			(metric["label"] as Label).text = UiTheme.fa_int(int(round(amount * 100.0))) + "٪"
			(metric["bar"] as ProgressBar).value = amount


func _build_stats(parent: HBoxContainer) -> void:
	_stats_panel = PanelContainer.new()
	_stats_panel.name = "LiveTuningStrip"
	_stats_panel.custom_minimum_size.x = 260
	_stats_panel.add_theme_stylebox_override("panel", UiTheme.box(UiTheme.COLOR_SURFACE_CONTAINER, 10, UiTheme.COLOR_OUTLINE_VARIANT, 1, Vector4(10, 4, 10, 4)))
	parent.add_child(_stats_panel)
	var column := VBoxContainer.new()
	column.layout_direction = Control.LAYOUT_DIRECTION_RTL
	column.add_theme_constant_override("separation", 2)
	_stats_panel.add_child(column)
	var heading := HBoxContainer.new()
	heading.layout_direction = Control.LAYOUT_DIRECTION_RTL
	column.add_child(heading)
	_title_car_label = UiTheme.label("", "LabelStrong")
	_title_car_label.name = "CustomizationVehicleName"
	_title_car_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading.add_child(_title_car_label)
	_header_subtitle = _title_car_label
	_saved_chip = PanelContainer.new()
	_saved_chip.add_theme_stylebox_override("panel", UiTheme.box(Color(UiTheme.COLOR_SUCCESS, 0.14), 4, Color(UiTheme.COLOR_SUCCESS, 0.55), 1, Vector4(6, 3, 6, 3)))
	_saved_label = UiTheme.label("ذخیره خودکار", "CaptionLabel")
	_saved_label.add_theme_font_size_override("font_size", UiTheme.TYPE_CAPTION)
	_saved_label.add_theme_color_override("font_color", UiTheme.COLOR_SUCCESS)
	_saved_chip.add_child(_saved_label)
	heading.add_child(_saved_chip)
	var row := VBoxContainer.new()
	row.layout_direction = Control.LAYOUT_DIRECTION_RTL
	row.add_theme_constant_override("separation", 2)
	column.add_child(row)
	_speed_display = _make_stat_cell(row, "سرعت", "speed", STUDIO_ACCENT, "LiveSpeedValue")
	_force_display = _make_stat_cell(row, "نیروی موتور", "engine", STUDIO_ACCENT, "LiveForceValue")
	_live_speed_lbl = _speed_display.value_node
	_live_force_lbl = _force_display.value_node


func _make_stat_cell(row: Container, caption: String, icon_kind: String, tint: Color, value_name: String) -> K2IconValueDisplay:
	var cell := PanelContainer.new()
	cell.name = value_name + "Cell"
	cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cell.add_theme_stylebox_override("panel", UiTheme.box(UiTheme.COLOR_SURFACE_HIGH, 8, UiTheme.COLOR_OUTLINE_VARIANT, 1, Vector4(8, 3, 8, 3)))
	row.add_child(cell)
	var display := K2IconValueDisplay.new()
	display.name = value_name + "Display"
	display.layout_direction = Control.LAYOUT_DIRECTION_RTL
	display.add_theme_constant_override("separation", 8)
	cell.add_child(display)
	var icon := TextureRect.new()
	icon.texture = UiIcon.texture(icon_kind, 20)
	icon.custom_minimum_size = Vector2(22, 22)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.modulate = tint
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	display.add_child(icon)
	display.icon_node = icon
	var text_col := VBoxContainer.new()
	text_col.add_theme_constant_override("separation", 0)
	text_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	display.add_child(text_col)
	var label := UiTheme.label(caption, "CaptionLabel")
	label.add_theme_font_size_override("font_size", UiTheme.TYPE_CAPTION)
	text_col.add_child(label)
	var value := UiTheme.label("", "LabelStrong")
	value.name = value_name
	value.add_theme_font_size_override("font_size", 15)
	# Latin units follow Persian digits in an LTR numeric run, aligned to RTL start.
	value.layout_direction = Control.LAYOUT_DIRECTION_LTR
	value.text_direction = Control.TEXT_DIRECTION_LTR
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	value.clip_text = true
	text_col.add_child(value)
	display.value_node = value
	return display


func _build_footer(parent: HBoxContainer) -> void:
	var footer := Control.new()
	_footer = footer
	footer.name = "CustomizationFooter"
	footer.custom_minimum_size = Vector2(130, 50)
	parent.add_child(footer)
	_footer_normal = HBoxContainer.new()
	_footer_normal.layout_direction = Control.LAYOUT_DIRECTION_RTL
	_footer_normal.set_anchors_preset(Control.PRESET_FULL_RECT)
	_footer_normal.add_theme_constant_override("separation", 10)
	footer.add_child(_footer_normal)
	_reset_btn = UiTheme.make_button("بازنشانی", "CustomResetButton", false, Vector2(125, 46), "secondary", "reset")
	_reset_btn.tooltip_text = "بازگرداندن همهٔ تنظیمات این خودرو به حالت کارخانه"
	_reset_btn.accessibility_name = _reset_btn.tooltip_text
	_reset_btn.pressed.connect(_request_reset)
	_footer_normal.add_child(_reset_btn)

	_confirmation_surface = PanelContainer.new()
	_confirmation_surface.name = "ResetConfirmSurface"
	_confirmation_surface.set_anchors_preset(Control.PRESET_FULL_RECT)
	_confirmation_surface.add_theme_stylebox_override("panel", UiTheme.box(Color(UiTheme.COLOR_SURFACE_LOW, 0.97), UiTheme.RADIUS_SM, UiTheme.COLOR_OUTLINE, 1, Vector4(12, 0, 12, 0)))
	_confirmation_surface.visible = false
	footer.add_child(_confirmation_surface)
	_footer_confirm = HBoxContainer.new()
	_footer_confirm.name = "ResetConfirmation"
	_footer_confirm.layout_direction = Control.LAYOUT_DIRECTION_RTL
	_footer_confirm.add_theme_constant_override("separation", 6)
	_footer_confirm.visible = false
	_confirmation_surface.add_child(_footer_confirm)
	var question := UiTheme.label("بازنشانی همین خودرو؟", "LabelStrong")
	_reset_question = question
	question.add_theme_font_size_override("font_size", 14)
	question.size_flags_horizontal = Control.SIZE_FILL
	_footer_confirm.add_child(question)
	_reset_cancel_btn = UiTheme.make_button("انصراف", "CustomResetCancel", false, Vector2(90, 46), "secondary")
	_reset_cancel_btn.accessibility_name = "انصراف از بازنشانی"
	_reset_cancel_btn.pressed.connect(_cancel_reset)
	_footer_confirm.add_child(_reset_cancel_btn)
	_reset_confirm_btn = UiTheme.make_button("بله، بازنشانی", "CustomResetConfirm", false, Vector2(125, 46), "danger")
	_reset_confirm_btn.accessibility_name = "تأیید بازنشانی همهٔ تنظیمات این خودرو"
	_reset_confirm_btn.pressed.connect(_confirm_reset)
	_footer_confirm.add_child(_reset_confirm_btn)


func _apply_view_state() -> void:
	if _footer_confirm == null or _category_host == null or _editor_row == null:
		return
	var confirming := _footer_confirm.visible
	_sub_tabs.visible = _is_gallery and not confirming
	_gallery_heading.visible = _is_gallery and not confirming and bool(_gallery_heading.get_meta("room", true))
	_editor_back_btn.visible = not _is_gallery and not confirming
	_editor_heading.visible = not _is_gallery and not confirming and bool(_editor_heading.get_meta("room", true))
	_category_host.visible = _is_gallery and not confirming
	_visual_category_tabs.visible = _active_top_tab == 0
	_tuning_category_tabs.visible = _active_top_tab == 1
	_editor_row.visible = not _is_gallery and not confirming
	_compact_reset_note.visible = confirming
	_navigation_spacer.visible = not confirming
	if _page_visual != null:
		_page_visual.visible = _active_top_tab == 0
	if _page_tuning != null:
		_page_tuning.visible = _active_top_tab == 1


func _update_compact_confirmation() -> void:
	_apply_view_state()


func _show_confirmation(show: bool) -> void:
	_footer_normal.visible = not show
	_footer_confirm.visible = show
	_confirmation_surface.visible = show
	# Confirmation owns the complete header and temporarily hides the editor or
	# gallery. Cancel preserves the current section and scroll positions.
	_footer.size_flags_horizontal = Control.SIZE_EXPAND_FILL if show else Control.SIZE_FILL
	_footer.custom_minimum_size.x = 0.0 if show else maxf(130.0, _reset_btn.get_combined_minimum_size().x)
	_apply_view_state()


func _request_reset() -> void:
	if _reset_btn.disabled:
		return
	_show_confirmation(true)
	_reset_cancel_btn.grab_focus()

func _cancel_reset() -> void:
	_show_confirmation(false)
	if _reset_btn != null and not _reset_btn.disabled:
		_reset_btn.grab_focus()

func _confirm_reset() -> void:
	_show_confirmation(false)
	reset_requested.emit()
	_flash_saved_chip()
	default_focus().grab_focus()

## Switching away discards a pending reset without stealing the next tab's focus.
func dismiss_confirmation() -> void:
	if _footer_normal != null and _footer_confirm != null:
		_show_confirmation(false)

## The host handles Escape/B: confirmation closes first, then garage closes.
func handle_cancel() -> bool:
	if _footer_confirm != null and _footer_confirm.visible:
		_cancel_reset()
		return true
	if not _is_gallery:
		show_category_gallery(true)
		return true
	return false

func _preset_names(presets: Array[Dictionary]) -> Array:
	var out: Array = []
	for preset in presets:
		out.append(str(preset["name_fa"]))
	return out

func _select_sub_tab(tab_idx: int) -> void:
	_active_top_tab = clampi(tab_idx, 0, 1)
	_apply_view_state()
	_update_mode_focus_routes()


func select_sub_tab(tab_idx: int) -> void:
	var idx := clampi(tab_idx, 0, 1)
	if _sub_tabs != null:
		_sub_tabs.select(idx)
	_is_gallery = true
	_select_sub_tab(idx)
	_on_resized()


func _select_visual_category(category_idx: int) -> void:
	_active_visual_category = clampi(category_idx, 0, maxi(_visual_views.size() - 1, 0))
	if _visual_category_tabs != null:
		_visual_category_tabs.select(_active_visual_category)
	for i in range(_visual_views.size()):
		_visual_views[i].visible = i == _active_visual_category
	_update_mode_focus_routes()


func _select_tuning_category(category_idx: int) -> void:
	_active_tuning_category = clampi(category_idx, 0, maxi(_tuning_views.size() - 1, 0))
	if _tuning_category_tabs != null:
		_tuning_category_tabs.select(_active_tuning_category)
	for i in range(_tuning_views.size()):
		_tuning_views[i].visible = i == _active_tuning_category
	_update_mode_focus_routes()


func _current_editor_focus() -> Control:
	if _active_top_tab == 0:
		match _active_visual_category:
			0: return _paint_buttons[int(_config["paint_index"])] if not _paint_buttons.is_empty() else null
			1: return _finish_seg.get_button(int(_config["finish_index"])) if _finish_seg != null else null
			2: return _rim_buttons[int(_config["rim_index"])] if not _rim_buttons.is_empty() else null
			3: return _height_seg.get_button(int(_config["ride_height_index"])) if _height_seg != null else null
	else:
		match _active_tuning_category:
			0: return _engine_seg.get_button(int(_config["engine_level"])) if _engine_seg != null else null
			1: return _brake_seg.get_button(int(_config["brake_level"])) if _brake_seg != null else null
			2: return _suspension_seg.get_button(int(_config["suspension_level"])) if _suspension_seg != null else null
			3: return _grip_seg.get_button(int(_config["grip_level"])) if _grip_seg != null else null
	return null


func open_editor(group: int, category: int) -> void:
	if not _built or (_footer_confirm != null and _footer_confirm.visible):
		return
	var tab := clampi(group, 0, 1)
	var idx := clampi(category, 0, 3)
	var categories := _visual_category_tabs if tab == 0 else _tuning_category_tabs
	if categories.get_button(idx).disabled:
		return
	_sub_tabs.select(tab)
	_select_sub_tab(tab)
	if tab == 0:
		_select_visual_category(idx)
	else:
		_select_tuning_category(idx)
	_is_gallery = false
	_refresh_editor_heading()
	_apply_view_state()
	_on_resized()
	var choice := _current_editor_focus()
	if choice != null and is_inside_tree():
		choice.grab_focus()
		_ensure_choice_visible_after_layout(choice)


## Keep keyboard/gamepad focus in the visible portion of the current editor,
## including when moving to another row after a window or UI-scale change.
func _on_editor_focus_changed(choice: Control) -> void:
	if _built and not _is_gallery and _editor_row != null and is_instance_valid(choice) and _editor_row.is_ancestor_of(choice):
		_ensure_choice_visible_after_layout(choice)


## The editor was just shown or focus changed: nested flow/scroll geometry may
## still move. After the engine's follow_focus pass, compare actual global
## rectangles and correct any remaining vertical clipping. Do not move focus or
## scroll if the player has already moved elsewhere in the meantime.
func _ensure_choice_visible_after_layout(choice: Control) -> void:
	var tree := get_tree()
	if tree == null:
		return
	_focus_visibility_request += 1
	var request := _focus_visibility_request
	await tree.process_frame
	if request != _focus_visibility_request or not is_inside_tree() or _is_gallery or not is_instance_valid(choice) or tree.root.gui_get_focus_owner() != choice:
		return
	var ancestor := choice.get_parent()
	var scroll: ScrollContainer = null
	while ancestor != null:
		if ancestor is ScrollContainer:
			scroll = ancestor as ScrollContainer
			break
		ancestor = ancestor.get_parent()
	if scroll == null:
		return
	_correct_choice_scroll(choice, scroll)
	# One further verification handles a late flow-container sort without
	# delaying initial visibility. A newer focus/resize request supersedes this.
	await tree.process_frame
	if request == _focus_visibility_request and is_inside_tree() and not _is_gallery and is_instance_valid(choice) and is_instance_valid(scroll) and tree.root.gui_get_focus_owner() == choice:
		_correct_choice_scroll(choice, scroll)


func _correct_choice_scroll(choice: Control, scroll: ScrollContainer) -> void:
	var bounds := choice.get_global_rect()
	var visible := scroll.get_global_rect()
	# When the viewport is taller than the target, retain a little breathing
	# room; if it is exactly target-sized, complete visibility has priority.
	if bounds.size.y > visible.size.y + 0.5:
		scroll.ensure_control_visible(choice)
		return
	var pad := minf(ceilf(2.0 / _render_scale()), maxf(0.0, (visible.size.y - bounds.size.y) * 0.5))
	var top_delta := bounds.position.y - visible.position.y - pad
	var bottom_delta := bounds.end.y - visible.end.y + pad
	if top_delta < -0.5:
		scroll.scroll_vertical += floori(top_delta)
	elif bottom_delta > 0.5:
		scroll.scroll_vertical += ceili(bottom_delta)


func show_category_gallery(move_focus: bool = true) -> void:
	if not _built:
		return
	if _footer_confirm.visible:
		_show_confirmation(false)
	_is_gallery = true
	_apply_view_state()
	_on_resized()
	if move_focus and is_inside_tree():
		var seg := _visual_category_tabs if _active_top_tab == 0 else _tuning_category_tabs
		var idx := _active_visual_category if _active_top_tab == 0 else _active_tuning_category
		seg.get_button(idx).grab_focus()


func default_focus() -> Control:
	if _is_gallery and _sub_tabs != null and _sub_tabs.item_count > 0:
		return _sub_tabs.get_button(_active_top_tab)
	if _editor_back_btn != null:
		return _editor_back_btn
	return self


## Loads the vehicle entry + its persisted customization into all widgets.
func bind_vehicle(vehicle_index: int, cfg: Dictionary) -> void:
	var count := maxi(VehicleCatalog.get_count(), 1)
	_vehicle_index = posmod(vehicle_index, count)
	_config = VehicleCustomization.sanitize(cfg)
	# The host also binds while browsing cars with the workbench closed.
	# Remember the config without constructing its hidden controls.
	if not _built and not is_visible_in_tree():
		return
	_ensure_ui()
	var entry := VehicleCatalog.get_entry(_vehicle_index)
	_syncing = true
	if _title_car_label != null:
		_title_car_label.text = str(entry["name_fa"])
	if not _paint_buttons.is_empty():
		var factory_button := _paint_buttons[0] as SwatchButton
		factory_button.swatch_color = entry.get("default_paint", Color.WHITE) as Color
		factory_button.queue_redraw()
	var paint_idx := int(_config["paint_index"])
	for i in range(_paint_buttons.size()):
		_paint_buttons[i].set_pressed_no_signal(i == paint_idx)
		(_paint_buttons[i] as K2StatefulButton).refresh_state()
	if _paint_name_label != null:
		_paint_name_label.text = str(VehicleCustomization.PAINT_PRESETS[paint_idx]["name_fa"])
	if _finish_seg != null:
		_finish_seg.select(int(_config["finish_index"]))
	if _tint_seg != null:
		_tint_seg.select(int(_config["tint_index"]))
	var rim_idx := int(_config["rim_index"])
	for i in range(_rim_buttons.size()):
		_rim_buttons[i].set_pressed_no_signal(i == rim_idx)
		(_rim_buttons[i] as K2StatefulButton).refresh_state()
	if _rim_name_label != null:
		_rim_name_label.text = str(VehicleCustomization.RIM_PRESETS[rim_idx]["name_fa"])
	var rims_available := VehicleCustomization.has_tunable_rims(str(entry["id"]))
	if _rim_category_button != null:
		_rim_category_button.disabled = not rims_available
	if not rims_available and _active_visual_category == 2:
		_select_visual_category(0)
	if _height_seg != null:
		_height_seg.select(int(_config["ride_height_index"]))
	if _height_detail != null:
		var offset_mm := int(round(float(VehicleCustomization.RIDE_HEIGHT_PRESETS[int(_config["ride_height_index"])]["body_y_m"]) * 1000.0))
		var height_text := "استاندارد" if offset_mm == 0 else ("%s میلی‌متر %s" % [UiTheme.fa_int(absi(offset_mm)), "پایین‌تر" if offset_mm < 0 else "بالاتر"])
		_height_detail.text = "ارتفاع بدنه نسبت به استاندارد: " + height_text
	if _engine_seg != null:
		_engine_seg.select(int(_config["engine_level"]))
	if _brake_seg != null:
		_brake_seg.select(int(_config["brake_level"]))
	if _suspension_seg != null:
		_suspension_seg.select(int(_config["suspension_level"]))
	if _grip_seg != null:
		_grip_seg.select(int(_config["grip_level"]))
	_refresh_live_specs(entry)
	_refresh_tuning_insights()
	_refresh_gallery_values()
	if _reset_btn != null:
		_reset_btn.disabled = not VehicleCustomization.is_modified(_config)
	_syncing = false

func _refresh_live_specs(entry: Dictionary) -> void:
	var effective := VehicleCustomization.effective_specs(entry, _config)
	var base_speed := float(entry["top_speed_kmh"])
	var base_force := float(entry["engine_force_n"])
	if _speed_display != null:
		_speed_display.format_callable = func(v: float) -> String:
			var delta := int(round(v - base_speed))
			return "%s%s" % [UiTheme.isolate_ltr("%s km/h" % UiTheme.fa_int(int(round(v)))), " (+%s)" % UiTheme.fa_int(delta) if delta > 0 else ""]
		_speed_display.set_value(float(effective["top_speed_kmh"]))
	if _force_display != null:
		_force_display.format_callable = func(v: float) -> String:
			var delta := int(round(v - base_force))
			return "%s%s" % [UiTheme.isolate_ltr("%s N" % UiTheme.fa_int_grouped(int(round(v)))), " (+%s)" % UiTheme.fa_int_grouped(delta) if delta > 0 else ""]
		_force_display.set_value(float(effective["engine_force_n"]))

func _set_field(field_key: String, value: int) -> void:
	if _syncing or int(_config.get(field_key, -1)) == value:
		return
	_config[field_key] = value
	_config = VehicleCustomization.sanitize(_config)
	bind_vehicle(_vehicle_index, _config)
	customization_changed.emit(_config.duplicate())
	_flash_saved_chip()

func _flash_saved_chip() -> void:
	if _saved_label == null or not is_inside_tree():
		return
	if _saved_tween != null and _saved_tween.is_valid():
		_saved_tween.kill()
	_saved_label.text = "اعمال شد"
	_saved_tween = create_tween()
	_saved_tween.tween_interval(1.5)
	_saved_tween.tween_callback(func() -> void: _saved_label.text = "ذخیره خودکار")
