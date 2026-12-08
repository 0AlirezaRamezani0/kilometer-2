class_name VehicleRailProgress
extends Control

## The thin segmented bar under the car strip: one segment per car, the selected one lit.
##
## It replaces the two corner arrows: it tells the player how many cars there are and how far
## along they are, without stealing width from the cards and without ever being clicked by
## mistake. Segments are laid out right-to-left, like the strip.

const SEG_GAP := 4.0
const SEG_H := 3.0
const TRACK := Color(1.0, 1.0, 1.0, 0.22)

var _index := 0
var _count := 0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size.y = SEG_H


func show_index(index: int, count: int) -> void:
	if index == _index and count == _count:
		return
	_index = index
	_count = count
	queue_redraw()


func _draw() -> void:
	if _count <= 0:
		return
	var seg := (size.x - SEG_GAP * float(_count - 1)) / float(_count)
	if seg <= 0.5:
		return
	var y := (size.y - SEG_H) * 0.5
	for i in range(_count):
		# Right-to-left: segment 0 is the rightmost, matching the strip.
		var x := size.x - float(i + 1) * seg - float(i) * SEG_GAP
		var c := UiTheme.COLOR_PRIMARY if i == _index else TRACK
		draw_rect(Rect2(x, y, seg, SEG_H), c, true)
