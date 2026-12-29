class_name DayLine
extends Control
## The whole day as a line, from midnight to midnight: when it is light, when it is dark, and
## where one is now. So one sees at noon already how far one can still walk.

const HEIGHT_PC := 4.0
const HEIGHT_TOUCH := 6.0
## Hours that are over are paler.
const PAST := 0.4

var _dawn := 0.0
var _dusk := 24.0
var _x := -1.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)


## All in hours. Only draws again when the hand has moved by a pixel.
func show_time(hour: float, dawn: float, dusk: float) -> void:
	var height := HEIGHT_TOUCH if UiStyle.is_touch else HEIGHT_PC
	if custom_minimum_size.y != height:
		custom_minimum_size.y = height
	var x := _get_x(hour)
	if x != _x or dawn != _dawn or dusk != _dusk:
		_x = x
		_dawn = dawn
		_dusk = dusk
		queue_redraw()


## Where the hand stands, as a share of the day. For the tests.
func get_share() -> float:
	return _x / maxf(size.x, 1.0)


func _get_x(hour: float) -> float:
	return roundf(size.x * hour / 24.0)


func _draw() -> void:
	var bar := Rect2(0, 1, size.x, size.y - 2.0)
	for part: Array in [[0.0, _dawn, UiStyle.NIGHT], [_dawn, _dusk, UiStyle.BAR], [_dusk, 24.0, UiStyle.NIGHT]]:
		var from := _get_x(part[0])
		var to := _get_x(part[1])
		var gone := clampf(_x, from, to)
		draw_rect(Rect2(from, bar.position.y, gone - from, bar.size.y), Color(part[2], PAST))
		draw_rect(Rect2(gone, bar.position.y, to - gone, bar.size.y), part[2])
	var width := 3.0 if UiStyle.is_touch else 2.0
	draw_rect(Rect2(clampf(_x - 1.0, 0.0, size.x - width), 0, width, size.y), UiStyle.TEXT)
