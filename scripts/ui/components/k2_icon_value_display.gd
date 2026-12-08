class_name K2IconValueDisplay
extends HBoxContainer

## Adapted from IconValueDisplay in godot-reusable-ui-components, commit
## 521cd41380eed11ca0852ebffd386a802e6f18b5 (MIT, Davide Cortellucci).
## K2 composes its existing RTL theme and icon nodes rather than a stock scene.

var icon_node: TextureRect
var value_node: Label
var format_string := "{value}"
var format_callable: Callable
var _value := 0.0

func _ready() -> void:
	_update_value_node()

func set_value(value: float, should_animate: bool = false) -> void:
	var previous := _value
	_value = value
	_update_value_node()
	if should_animate:
		_on_value_changed(previous, value)

func get_value() -> float:
	return _value

## Optional hook, deliberately empty when reduced motion is requested.
func _on_value_changed(_old_value: float, _new_value: float) -> void:
	pass

func _update_value_node() -> void:
	if value_node == null:
		return
	if format_callable.is_valid():
		value_node.text = str(format_callable.call(_value))
	else:
		var formatted := "%.2f" % _value if _value != round(_value) else "%d" % int(_value)
		value_node.text = format_string.format({"value": formatted})
