class_name StatBar
extends Control
## Thin pixel bar, with an icon beside or above it if it has one. Also shows what was just
## lost or gained, what cannot be reached at the moment, and what something would bring.

const BLINK_SECONDS := 0.72
## Smaller steps than this just happen: they are the slow changes of every minute.
const NOTICEABLE := 0.03
const GAIN_SECONDS := 1.1
## So long after the last change a full bar begins to fade, and so long that takes. What is left of it.
const REST_AFTER := 3.0
const REST_FADE := 1.0
const RESTING := 0.45
const FULL := 0.995
## While something is deadly its icon glows up slowly: seen from the corner of the eye, and not
## by its colour alone.
const PULSE_SECONDS := 1.6
const PULSE_MOST := 0.75
const LOST := Color("8d4a40")
const BACK := Color("23252ee0")
const BACK_CLOSED := Color("3a3c46")
const GAP := 2.0

@export var icon: Texture2D
## Fades as long as it is full and all is well: nothing to see here.
@export var can_rest := false
## The icon stands above the bar instead of beside it.
@export var is_stacked := false
## Size of the bar itself in UI units, for mouse and for finger. 0 = as large as the control.
@export var bar_size := Vector2.ZERO
@export var bar_size_touch := Vector2.ZERO

## What it means at the moment, and so its colour.
var level := Condition.Level.FINE:
	set(value):
		if value != level:
			level = value
			queue_redraw()
## Share that can be reached. The rest is closed off.
var limit := 1.0:
	set(value):
		if value != limit:
			limit = value
			queue_redraw()
## What the value would be after something, or -1.
var preview := -1.0:
	set(value):
		if value != preview:
			preview = value
			queue_redraw()
## A notch in the bar, as a share of it, or -1: from there on something changes.
var mark := -1.0:
	set(value):
		if value != mark:
			mark = value
			queue_redraw()
## -1 falling, 1 rising, 0 neither. An arrow beside the icon.
var trend := 0:
	set(value):
		if value != trend:
			trend = value
			queue_redraw()

var _ratio := 1.0
var _shown_loss := 1.0
var _gain_from := 1.0
var _gain_left := 0.0
var _blink_left := 0.0
var _pulse := 0.0
var _calm_seconds := 0.0


func _ready() -> void:
	_measure()


func _notification(what: int) -> void:
	if what == NOTIFICATION_THEME_CHANGED:
		_measure()


## A new value. If it differs much from the last one, the difference stays visible for a moment.
func set_value(current: float, maximum: float) -> void:
	var ratio := clampf(current / maximum, 0.0, 1.0)
	if ratio == _ratio:
		return
	if ratio - _ratio > NOTICEABLE:
		_gain_from = _ratio if _gain_left <= 0.0 else minf(_gain_from, _ratio)
		_gain_left = GAIN_SECONDS
	elif _ratio - ratio > NOTICEABLE:
		_shown_loss = maxf(_shown_loss, _ratio)
	_ratio = ratio
	_shown_loss = maxf(_shown_loss, _ratio)
	queue_redraw()


## Shows a value at once, without what was lost or gained.
func reset(ratio: float) -> void:
	_ratio = clampf(ratio, 0.0, 1.0)
	_shown_loss = _ratio
	_gain_left = 0.0
	queue_redraw()


func get_ratio() -> float:
	return _ratio


## Draws attention to it, e.g. because there was not enough for something.
func blink() -> void:
	_blink_left = BLINK_SECONDS


func is_blinking() -> bool:
	return _blink_left > 0.0


func _process(delta: float) -> void:
	if _blink_left > 0.0 or _gain_left > 0.0:
		_blink_left = maxf(_blink_left - delta, 0.0)
		_gain_left = maxf(_gain_left - delta, 0.0)
		queue_redraw()
	if icon != null and level == Condition.Level.DANGER:
		_pulse = fmod(_pulse + delta / PULSE_SECONDS, 1.0)
		queue_redraw()
	if can_rest:
		_calm_down(delta)
	if _shown_loss > _ratio:
		var speed := maxf(0.35, (_shown_loss - _ratio) * 3.0)     # big hits drain faster
		_shown_loss = maxf(_shown_loss - delta * speed, _ratio)
		queue_redraw()


func _calm_down(delta: float) -> void:
	var is_calm := _ratio >= FULL and limit >= FULL and level == Condition.Level.FINE and not is_blinking()
	_calm_seconds = _calm_seconds + delta if is_calm else 0.0
	self_modulate.a = lerpf(1.0, RESTING, clampf((_calm_seconds - REST_AFTER) / REST_FADE, 0.0, 1.0))


func _get_icon_size() -> Vector2:
	return icon.get_size() * (2.0 if UiStyle.is_touch else 1.0) if icon != null else Vector2.ZERO


func _get_bar_rect() -> Rect2:
	if bar_size == Vector2.ZERO:
		return Rect2(Vector2.ZERO, size)
	var bar := bar_size_touch if UiStyle.is_touch else bar_size
	var mark := _get_icon_size()
	if icon == null:
		return Rect2(Vector2.ZERO, bar)
	if is_stacked:
		return Rect2(Vector2(0, mark.y + GAP), bar)
	return Rect2(Vector2(mark.x + GAP * 2.0, floorf((maxf(mark.y, bar.y) - bar.y) * 0.5)), bar)


func _measure() -> void:
	if bar_size != Vector2.ZERO:
		custom_minimum_size = _get_bar_rect().end.max(_get_icon_size())
	queue_redraw()


func _draw() -> void:
	var bar := _get_bar_rect()
	var is_flashing := fmod(_blink_left, 0.24) > 0.12
	var color := UiStyle.BAR if level == Condition.Level.FINE else UiStyle.color_of(level)
	if icon != null:
		_draw_icon(bar, UiStyle.TEXT if is_flashing else UiStyle.DIM if level == Condition.Level.FINE else color)
	draw_rect(bar, UiStyle.TEXT if is_flashing else BACK)
	var inner := bar.grow(-1.0)
	_draw_part(inner, limit, 1.0, BACK_CLOSED)
	_draw_part(inner, _ratio, _shown_loss, LOST)
	_draw_part(inner, 0.0, _ratio, color)
	if _gain_left > 0.0:
		_draw_part(inner, _gain_from, _ratio, color.lerp(Color.WHITE, 0.7 * minf(_gain_left * 2.0, 1.0)))
	if preview > _ratio:
		_draw_part(inner, _ratio, preview, Color(UiStyle.TEXT, 0.45))
	elif preview >= 0.0:
		_draw_part(inner, preview, _ratio, LOST)
	if mark >= 0.0:
		draw_rect(Rect2(inner.position + Vector2(roundf(inner.size.x * mark), 0), Vector2(2.0 if UiStyle.is_touch else 1.0, inner.size.y)), UiStyle.INK)


func _draw_icon(bar: Rect2, color: Color) -> void:
	var mark := _get_icon_size()
	var at := Vector2(floorf((bar.size.x - mark.x) * 0.5), 0) if is_stacked else Vector2(0, floorf((size.y - mark.y) * 0.5))
	if level == Condition.Level.DANGER:
		color = color.lerp(UiStyle.TEXT, PULSE_MOST * (0.5 - 0.5 * cos(_pulse * TAU)))
	draw_texture_rect(icon, Rect2(at, mark), false, color)
	if trend != 0:
		var unit := mark.x / icon.get_size().x
		UiStyle.draw_arrow(self, at + Vector2(mark.x + 2.0 * unit, 2.0 * unit), unit, color, trend < 0)


## The stretch between two shares of the bar, in whole pixels.
func _draw_part(inner: Rect2, from: float, to: float, color: Color) -> void:
	var start := roundf(inner.size.x * from)
	var end := roundf(inner.size.x * to)
	if end > start:
		draw_rect(Rect2(inner.position + Vector2(start, 0), Vector2(end - start, inner.size.y)), color)
