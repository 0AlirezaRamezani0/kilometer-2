class_name VehicleCarousel
extends Control

## Kilometer 2 — the garage car selector.
##
## This replaces the old `ScrollContainer` + arrow-buttons rail, which had three defects the owner
## reported on a real phone:
##
##   1. **A finger drag never scrolled.** The cards are `Button`s, and a `Button` stops pointer
##      events (`MOUSE_FILTER_STOP` by default), so `ScrollContainer` never saw the drag and the
##      game read every swipe as a click. Here the carousel owns pointer input itself — the cards
##      are pure visuals (`MOUSE_FILTER_IGNORE`) — so a drag always scrolls and a tap always picks.
##   2. **The arrows in the corners** are gone; dragging, the wheel and arrow keys move the rail
##      only. A separate tap/activation selects a card, while the slim progress bar tracks scrolling.
##   3. **Cards vanished abruptly at the edges.** The old shader faded *each card* with an alpha
##      ramp computed from its own position, so a card crossing the boundary jumped to zero. Here
##      nothing is ever made transparent: the cards slide under two gradient overlays that fade to
##      the *panel colour the carousel is drawn on*, so a card dissolves into the panel exactly the
##      way the panel is drawn — smooth at every speed.
##
## Layout is right-to-left, like the rest of the UI: card 0 sits at the right end. All positions are
## computed in one place (`_layout_cards`) from `_scroll`, so a resize can never leave the strip in
## half-scrolled state.

signal card_tapped(index: int)
## Emitted when the visual rail settles near another card; this is not a selection event.
signal card_centered(index: int)
## Wheel / arrow-key navigation requests a one-card rail scroll (-1 or +1).
signal step_requested(dir: int)
## Pointer moved onto a card (index -1 when it left the strip) — desktop hover feedback.
signal card_hovered(index: int)

const DRAG_DEADZONE := 16.0
## Exponential approach rate of the scroll position, per second (higher = snappier).
const SETTLE_RATE := 13.0
## Momentum: how far a release glides, in seconds of the last drag velocity.
const GLIDE_SEC := 0.10
const MAX_GLIDE := 320.0

@export var separation := 12.0
@export var edge_fade := 30.0
## 0 = cards keep full brightness everywhere, 1 = neighbours dim a lot.
@export var dim_falloff := 0.20

var _cards: Array[Control] = []
var _card_size := Vector2(200.0, 148.0)
var _scroll := 0.0
var _target := 0.0
var _velocity := 0.0
var _drag_active := false
var _drag_distance := 0.0
var _press_pos := Vector2.ZERO
var _last_drag_ms := 0
var _progress: Control = null
var _fade_left: ColorRect = null
var _fade_right: ColorRect = null
var _edge_color := Color(0.09, 0.10, 0.12, 1.0)
var _hover := -1
var _rtl := true
## The last rail position reported through `card_centered`.
var _last_centered := -1


func _ready() -> void:
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_ALL
	_build_edge_fades()
	set_process(true)


func _build_edge_fades() -> void:
	var shader := load("res://assets/shaders/ui_edge_fade.gdshader") as Shader
	for side in ["Left", "Right"]:
		var rect := ColorRect.new()
		rect.name = "VehicleEdgeFade%s" % side
		rect.color = Color(1, 1, 1, 1)
		rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rect.size = Vector2(edge_fade, size.y)
		var mat := ShaderMaterial.new()
		mat.shader = shader
		mat.set_shader_parameter("flip", side == "Right")
		mat.set_shader_parameter("edge_color", _edge_color)
		rect.material = mat
		add_child(rect)
		if side == "Left":
			_fade_left = rect
		else:
			_fade_right = rect


## The overlays fade to this colour; the menu sets it to the panel colour it draws under the cards.
func set_edge_color(c: Color) -> void:
	_edge_color = c
	for rect in [_fade_left, _fade_right]:
		if rect != null:
			(rect.material as ShaderMaterial).set_shader_parameter("edge_color", c)


func set_progress_bar(bar: Control) -> void:
	_progress = bar


func add_card(card: Control) -> void:
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(card)
	move_child(card, 0)
	_cards.append(card)
	_relayout()


func cards() -> Array[Control]:
	return _cards


func card_count() -> int:
	return _cards.size()


func card_at(index: int) -> Control:
	return _cards[index] if index >= 0 and index < _cards.size() else null


func card_size() -> Vector2:
	return _card_size


## Total width of the strip (all cards + the gaps between them).
func content_width() -> float:
	if _cards.is_empty():
		return 0.0
	return _cards.size() * _card_size.x + (_cards.size() - 1) * separation


## How far the strip can travel. The ends are flush — the first car starts at the start edge and
## the last one ends at the far edge — so the slab is always full of picture, never half empty.
func max_scroll() -> float:
	return maxf(0.0, content_width() - size.x)


func _step() -> float:
	return _card_size.x + separation


func is_scrollable() -> bool:
	return max_scroll() > 1.0


func set_card_size(w: float, h: float) -> void:
	_card_size = Vector2(w, h)
	_relayout()


## Scroll position that puts card `index` in the middle of the carousel. The ends are clamped, so
## the first and the last car sit against their edge instead of leaving a hole in the strip.
func scroll_for_index(index: int) -> float:
	var centred := float(index) * _step() - (size.x - _card_size.x) * 0.5
	return clampf(centred, 0.0, max_scroll())


## Card closest to the middle right now.
func current_index() -> int:
	return _index_nearest(_scroll)


func scroll_to_index(index: int, animate: bool = true) -> void:
	_target = scroll_for_index(index)
	if not animate or UiTheme.reduce_motion():
		_scroll = _target
		_apply_layout()


## Move the rail by one card without selecting that vehicle. Wheel and arrow navigation use this;
## the chosen car stays unchanged until the player explicitly activates a card.
func scroll_by_step(dir: int, animate: bool = true) -> void:
	if _cards.is_empty() or dir == 0:
		return
	# Step between settled card positions, not raw pixels: the first and last cards are
	# edge-clamped, so their distance to the next centred card is intentionally shorter.
	var from := _target if not _drag_active else _scroll
	var index := clampi(_index_nearest(from) + signi(dir), 0, _cards.size() - 1)
	_target = scroll_for_index(index)
	_velocity = 0.0
	if not animate or UiTheme.reduce_motion():
		_scroll = _target
		_apply_layout()


## Scroll position of the current drag/glide, for tests and for the video capture.
func scroll_position() -> float:
	return _scroll


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		_relayout()
		_target = clampf(_target, 0.0, max_scroll())
	elif what == NOTIFICATION_MOUSE_EXIT:
		_set_hover(-1)


func _relayout() -> void:
	for i in range(_cards.size()):
		_cards[i].custom_minimum_size = _card_size
		_cards[i].size = _card_size
	_scroll = clampf(_scroll, 0.0, max_scroll())
	_target = clampf(_target, 0.0, max_scroll())
	_apply_layout()


## Distance of the card from the start of the content.
func _card_offset(i: int) -> float:
	return float(i) * _step()


## Screen-space centre x of card `i` for the current scroll position.
func _card_center(i: int) -> float:
	return _card_left(i) + _card_size.x * 0.5


## Screen-space left edge of card `i`. Right-to-left: card 0 is the rightmost.
func _card_left(i: int) -> float:
	var base := _card_offset(i) - _scroll
	return size.x - _card_size.x - base if _rtl else base


func _apply_layout() -> void:
	var center := size.x * 0.5
	var reach := maxf(_card_size.x + separation, 1.0)
	for i in range(_cards.size()):
		var card := _cards[i]
		card.position = Vector2(_card_left(i), (size.y - _card_size.y) * 0.5)
		card.size = _card_size
		# Neighbours dim; nothing is ever made transparent, so a card can never pop out of
		# existence when it crosses the edge (the bug the owner reported).
		var d := clampf(absf(_card_center(i) - center) / reach, 0.0, 1.0)
		var k := 1.0 - d * dim_falloff
		card.modulate = Color(k, k, k, 1.0)
	if _fade_left != null:
		_fade_left.size = Vector2(edge_fade, size.y)
		_fade_left.position = Vector2.ZERO
	if _fade_right != null:
		_fade_right.size = Vector2(edge_fade, size.y)
		_fade_right.position = Vector2(size.x - edge_fade, 0.0)
	if _progress != null and _progress.has_method("show_index"):
		_progress.call("show_index", current_index(), _cards.size())


func _process(delta: float) -> void:
	if _drag_active:
		return
	var diff := _target - _scroll
	if absf(diff) < 0.4:
		_scroll = _target
		_apply_layout()
		return
	_scroll += diff * clampf(1.0 - exp(-SETTLE_RATE * delta), 0.0, 1.0)
	_apply_layout()


# --------------------------------------------------------------------------------------- input
## The engine routes pointer, wheel and keyboard events here through `_gui_input`.
func _gui_input(event: InputEvent) -> void:
	feed_event(event)


## Same entry point, callable from anywhere: the video capture and the test suite drive the
## carousel with it (a headless run cannot synthesise real OS touches).
func feed_event(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed:
			_begin_drag(touch.position)
		else:
			_end_drag()
		accept_event()
		return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				grab_focus()
				_begin_drag(mb.position)
			else:
				_end_drag()
			accept_event()
			return
		if mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			step_requested.emit(-1)
			accept_event()
			return
		if mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			step_requested.emit(1)
			accept_event()
			return
	if event is InputEventScreenDrag:
		_apply_drag((event as InputEventScreenDrag).position, (event as InputEventScreenDrag).relative.x)
		return
	if event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		if _drag_active:
			_apply_drag(mm.position, mm.relative.x)
		else:
			_set_hover(_index_at(mm.position))
		return
	if event.is_action_pressed("ui_left"):
		step_requested.emit(1 if _rtl else -1)
		accept_event()
	elif event.is_action_pressed("ui_right"):
		step_requested.emit(-1 if _rtl else 1)
		accept_event()


func _set_hover(index: int) -> void:
	if index == _hover:
		return
	_hover = index
	card_hovered.emit(index)


func _begin_drag(pos: Vector2) -> void:
	_drag_active = true
	_drag_distance = 0.0
	_press_pos = pos
	_velocity = 0.0
	_last_drag_ms = Time.get_ticks_msec()
	_target = _scroll


func _apply_drag(pos: Vector2, dx: float) -> void:
	if not _drag_active:
		return
	_drag_distance += absf(dx)
	if _drag_distance < DRAG_DEADZONE:
		# Still inside the deadzone: a small wobble is still a tap, not a scroll.
		return
	var now := Time.get_ticks_msec()
	var dt := maxf(float(now - _last_drag_ms) / 1000.0, 0.001)
	_velocity = dx / dt
	_last_drag_ms = now
	_scroll = clampf(_scroll + dx, 0.0, max_scroll())
	_target = _scroll
	_apply_layout()
	accept_event()


func _end_drag() -> void:
	if not _drag_active:
		return
	_drag_active = false
	if _drag_distance < DRAG_DEADZONE:
		var index := _index_at(_press_pos)
		if index >= 0:
			card_tapped.emit(index)
		return
	# Glide a little with the flick, then snap to whichever card ends up in the middle.
	var glide := clampf(_velocity * GLIDE_SEC, -MAX_GLIDE, MAX_GLIDE)
	var projected := clampf(_scroll + glide, 0.0, max_scroll())
	var picked := _index_nearest(projected)
	_target = scroll_for_index(picked)
	_velocity = 0.0
	if picked != _last_centered:
		card_centered.emit(picked)
	_last_centered = picked


## Index of the card under a point, or -1.
func _index_at(pos: Vector2) -> int:
	for i in range(_cards.size()):
		var left := _card_left(i)
		if pos.x >= left and pos.x <= left + _card_size.x and pos.y >= 0.0 and pos.y <= size.y:
			return i
	return -1


## Index of the card whose visual centre is nearest the rail's midpoint at scroll position `at`.
## At the clamped ends the first/last card sits flush with the edge, so the card nearest the
## midpoint can be a neighbour rather than the selected edge card.
func _index_nearest(at: float) -> int:
	if _cards.is_empty():
		return 0
	var at_scroll := clampf(at, 0.0, max_scroll())
	var center := size.x * 0.5
	var best := 0
	var best_d := INF
	for i in range(_cards.size()):
		var base := _card_offset(i) - at_scroll
		var left := size.x - _card_size.x - base if _rtl else base
		var d := absf(left + _card_size.x * 0.5 - center)
		if d < best_d:
			best_d = d
			best = i
	return best


## Sync the last settled index after an explicit car selection recentres the rail.
func notify_centered(index: int) -> void:
	_last_centered = index
