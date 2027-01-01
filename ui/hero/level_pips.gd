class_name LevelPips
extends Control
## How many levels of something he has, out of how many. The one he is working on fills up, and a
## new one lights up for a moment.

const PC := Vector2(15, 4)
const TOUCH := Vector2(22, 5)
const GAP := 3.0
const EMPTY := Color(1, 1, 1, 0.13)
## How long a new level takes to light up, one pip after the other, and how far its light reaches.
const UNLOCK_SECONDS := 1.1
const GLOW := 7.0

var _level := 0
var _most := 1
var _progress := 0.0
## The level from which on the pips are new, and how much of their light is left.
var _new_from := 0
var _unlock_left := 0.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size_flags_vertical = Control.SIZE_SHRINK_CENTER


func show_level(level: int, most: int, progress: float) -> void:
	custom_minimum_size = Vector2(_get_pip().x * most + GAP * (most - 1), _get_pip().y)
	if level != _level or most != _most or absf(progress - _progress) > 0.004:
		queue_redraw()
	_level = level
	_most = most
	_progress = progress


## The levels above `before` have just been reached.
func celebrate(before: int) -> void:
	_new_from = before
	_unlock_left = UNLOCK_SECONDS
	queue_redraw()


func is_celebrating() -> bool:
	return _unlock_left > 0.0


func _get_pip() -> Vector2:
	return TOUCH if UiStyle.is_touch else PC


func _process(delta: float) -> void:
	if _unlock_left > 0.0:
		_unlock_left = maxf(_unlock_left - delta, 0.0)
		queue_redraw()


func _draw() -> void:
	var pip := _get_pip()
	var canvas := get_canvas_item()
	var light := _unlock_left / UNLOCK_SECONDS
	for i in _most:
		var rect := Rect2(Vector2(i * (pip.x + GAP), (size.y - pip.y) * 0.5), pip)
		var shape := Smooth.round_rect(rect, pip.y * 0.5)
		Smooth.fill(canvas, shape, EMPTY, EMPTY)
		var share := 1.0 if i < _level else _progress if i == _level else 0.0
		var is_new := light > 0.0 and i >= _new_from and i < _level
		if is_new:                            # fills quickly, and the glow goes slowly
			share = clampf((1.0 - light) * 3.0, 0.0, 1.0)
			Smooth.halo(canvas, shape, GLOW * (0.4 + 0.6 * (1.0 - light)), Color(UiStyle.GROWTH, light))
		if share > 0.0:
			var color := UiStyle.GROWTH if i < _level else Color(UiStyle.GROWTH, 0.55)
			if is_new:
				color = color.lerp(Color.WHITE, light * 0.8)
			Smooth.fill(canvas, Smooth.round_rect(rect, pip.y * 0.5, 0.0, share), color, color.darkened(0.12))
