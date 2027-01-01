class_name DayLine
extends Control
## The whole day as a line, from midnight to midnight: when it is light, when it is dark, and
## where one is now. So one sees at noon already how far one can still walk.

const HEIGHT_PC := 4.5
const HEIGHT_TOUCH := 6.0
## Hours that are over are paler.
const PAST := 0.4

var _dawn := 0.0
var _dusk := 24.0
var _x := -1.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)


## All in hours. Only draws again when the hand has moved by something one can see.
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
	return snappedf(size.x * hour / 24.0, 0.25)


func _draw() -> void:
	var bar := Rect2(0, 1, size.x, size.y - 2.0)
	var canvas := get_canvas_item()
	for part: Array in [[0.0, _dawn, UiStyle.NIGHT], [_dawn, _dusk, UiStyle.BAR], [_dusk, 24.0, UiStyle.NIGHT]]:
		var from := _get_x(part[0]) / size.x
		var to := _get_x(part[1]) / size.x
		var gone := clampf(get_share(), from, to)
		for stretch: Array in [[from, gone, Color(part[2], PAST)], [gone, to, part[2]]]:
			if stretch[1] > stretch[0]:
				Smooth.fill(canvas, Smooth.round_rect(bar, bar.size.y * 0.5, stretch[0], stretch[1]), stretch[2], stretch[2])
	var at := Vector2(clampf(_x, size.y * 0.5, size.x - size.y * 0.5), size.y * 0.5)
	Smooth.fill(canvas, Smooth.circle(at, size.y * 0.5 + 1.0), UiStyle.INK, UiStyle.INK)
	Smooth.fill(canvas, Smooth.circle(at, size.y * 0.5), UiStyle.TEXT, UiStyle.TEXT)
