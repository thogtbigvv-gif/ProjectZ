class_name StatBar
extends Control
## Thin pixel bar with a delayed "recently lost" segment.

const BLINK_SECONDS := 0.72
const ALERT := Color("e3d9c4")

@export var fill := Color("8f4f47")
@export var lost := Color("c5a05a")
@export var back := Color("0d0e14c0")

var _ratio := 1.0
var _shown_loss := 1.0
var _blink_left := 0.0


func set_value(current: float, maximum: float) -> void:
	_ratio = clampf(current / maximum, 0.0, 1.0)
	_shown_loss = maxf(_shown_loss, _ratio)
	queue_redraw()


## Shows a value at once, without the "recently lost" part.
func reset(ratio: float) -> void:
	_ratio = clampf(ratio, 0.0, 1.0)
	_shown_loss = _ratio
	queue_redraw()


## Draws attention to it, e.g. because there was not enough for something.
func blink() -> void:
	_blink_left = BLINK_SECONDS


func is_blinking() -> bool:
	return _blink_left > 0.0


func _process(delta: float) -> void:
	if _blink_left > 0.0:
		_blink_left = maxf(_blink_left - delta, 0.0)
		queue_redraw()
	if _shown_loss > _ratio:
		var speed := maxf(0.35, (_shown_loss - _ratio) * 3.0)     # big hits drain faster
		_shown_loss = maxf(_shown_loss - delta * speed, _ratio)
		queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), back)
	if fmod(_blink_left, 0.24) > 0.12:
		draw_rect(Rect2(Vector2.ZERO, size), ALERT)
	var inner := Rect2(Vector2.ONE, size - Vector2(2, 2))
	draw_rect(Rect2(inner.position, Vector2(roundf(inner.size.x * _shown_loss), inner.size.y)), lost)
	draw_rect(Rect2(inner.position, Vector2(roundf(inner.size.x * _ratio), inner.size.y)), fill)
