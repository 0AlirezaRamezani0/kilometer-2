class_name K2StatefulButton
extends Button

## Adapted from StatefulButton in godot-reusable-ui-components, commit
## 521cd41380eed11ca0852ebffd386a802e6f18b5 (MIT, Davide Cortellucci).
## K2 uses Button rather than BaseButton to retain native accessibility, groups,
## test compatibility and text/icon support. Visuals remain the child's job.

signal state_changed(new_state: State)
signal hovered
signal unhovered

enum State { NORMAL, HOVER, PRESSED, DISABLED }
var state: State = State.NORMAL
var _pointer_down := false

func _ready() -> void:
	mouse_entered.connect(_update_state)
	mouse_exited.connect(_update_state)
	button_down.connect(_on_button_down)
	button_up.connect(_on_button_up)
	toggled.connect(func(_pressed: bool) -> void: _update_state())
	focus_entered.connect(_update_state)
	focus_exited.connect(_update_state)
	_update_state()

func _on_button_down() -> void:
	_pointer_down = true
	_update_state()

func _on_button_up() -> void:
	_pointer_down = false
	_update_state()

## Call after set_pressed_no_signal() or changing disabled programmatically.
func refresh_state() -> void:
	_update_state()

func _compute_state() -> State:
	if disabled:
		return State.DISABLED
	if button_pressed or _pointer_down:
		return State.PRESSED
	if is_inside_tree() and is_hovered():
		return State.HOVER
	return State.NORMAL

func _update_state() -> void:
	var next := _compute_state()
	var previous := state
	state = next
	if previous != next:
		state_changed.emit(next)
		if next == State.HOVER:
			hovered.emit()
		elif next == State.NORMAL and previous == State.HOVER:
			unhovered.emit()
	# Focus is deliberately independent of hover/selection.
	queue_redraw()
