class_name StatBar
extends Control
## A smooth bar with its icon beside it, or a ring around the icon. Also shows what was just lost
## or gained, what cannot be reached at the moment, and what something would bring.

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
const LOST := Color("a8503f")
const BACK := Color("050609b0")
const BACK_LINE := Color(1, 1, 1, 0.13)
const BACK_CLOSED := Color(1, 1, 1, 0.1)
const PREVIEW := Color("e2e0d680")
const GAP := 5.0
const RING_PC := 2.0
const RING_TOUCH := 2.6
## How far the glow around something deadly reaches.
const GLOW := 3.0
const VISIBLE := 0.002
const NUMBER_PC := 14.0
const NUMBER_TOUCH := 19.0

@export var icon: Texture2D
## Fades as long as it is full and all is well: nothing to see here.
@export var can_rest := false
## A ring around the icon instead of a bar beside it, for what is looked at less often. Its
## diameter is the height of `bar_size`.
@export var is_ring := false
## Its colour as long as all is well. What is not well has the same colour everywhere.
@export var calm_color := UiStyle.BAR
## The value as a number at the right, out of a hundred.
@export var shows_number := false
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
## What was drawn last. Smaller changes than one can see are not drawn again.
var _drawn := -1.0


func _init() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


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
	if absf(_ratio - _drawn) >= VISIBLE or _ratio in [0.0, 1.0]:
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
	if level == Condition.Level.DANGER and bar_size != Vector2.ZERO:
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


func _get_icon_size() -> float:
	return UiStyle.get_icon_size() if icon != null else 0.0


func _get_bar_rect() -> Rect2:
	if bar_size == Vector2.ZERO:
		return Rect2(Vector2.ZERO, size)
	var bar := bar_size_touch if UiStyle.is_touch else bar_size
	if is_ring:
		return Rect2(0, 0, bar.y, bar.y)
	var mark := _get_icon_size()
	return Rect2(Vector2(mark + GAP if icon != null else 0.0, (maxf(mark, bar.y) - bar.y) * 0.5), bar)


func _measure() -> void:
	if bar_size != Vector2.ZERO:
		var bar := _get_bar_rect()
		custom_minimum_size = bar.end.max(Vector2(0, _get_icon_size()))
		if shows_number:
			custom_minimum_size += Vector2((NUMBER_TOUCH if UiStyle.is_touch else NUMBER_PC) + 3.0, 0.0)
	queue_redraw()


func _draw() -> void:
	_drawn = _ratio
	var is_flashing := fmod(_blink_left, 0.24) > 0.12
	var color := calm_color if level == Condition.Level.FINE else UiStyle.color_of(level)
	var glow := 0.5 - 0.5 * cos(_pulse * TAU) if level == Condition.Level.DANGER else 0.0
	var sign_color := UiStyle.TEXT if is_flashing else UiStyle.DIM if level == Condition.Level.FINE else color.lerp(UiStyle.TEXT, PULSE_MOST * glow)
	# What comes back does not jump: it fills up within a moment.
	var gained := 1.0 - pow(_gain_left / GAIN_SECONDS, 3.0)
	var shown := lerpf(_gain_from, _ratio, gained) if _gain_left > 0.0 else _ratio
	if _gain_left > 0.0:
		color = color.lerp(Color.WHITE, 0.45 * _gain_left / GAIN_SECONDS)
	if is_ring:
		_draw_ring(shown, color, sign_color, is_flashing, glow)
	else:
		_draw_bar(shown, color, sign_color, is_flashing, glow)


func _draw_bar(shown: float, color: Color, sign_color: Color, is_flashing: bool, glow: float) -> void:
	var bar := _get_bar_rect()
	var canvas := get_canvas_item()
	var track := Smooth.round_rect(bar, bar.size.y * 0.5)
	if icon != null:
		draw_texture_rect(icon, Rect2(0, (size.y - _get_icon_size()) * 0.5, _get_icon_size(), _get_icon_size()), false, sign_color)
		_draw_trend(Vector2(_get_icon_size(), size.y * 0.5), sign_color)
	Smooth.halo(canvas, track, GLOW, Color(color, 0.55 * glow))
	Smooth.fill(canvas, track, BACK, BACK)
	_draw_part(bar, limit, 1.0, BACK_CLOSED)
	_draw_part(bar, 0.0, _shown_loss if _shown_loss > _ratio else 0.0, LOST)
	if preview > _ratio:
		_draw_part(bar, 0.0, preview, PREVIEW)
	_draw_part(bar, 0.0, shown, color)
	if preview >= 0.0 and preview < _ratio:
		_draw_part(bar, preview, _ratio, LOST)
	Smooth.outline(canvas, track, 1.0 if is_flashing else 0.5, UiStyle.TEXT if is_flashing else BACK_LINE, UiStyle.TEXT if is_flashing else BACK_LINE)
	if mark >= 0.0:
		draw_rect(Rect2(bar.position + Vector2(bar.size.x * mark - 0.5, 0), Vector2(1.0, bar.size.y)), UiStyle.INK)
	if shows_number:
		var font := get_theme_font(&"font", &"Strong")
		var text_size := get_theme_font_size(&"font_size", &"Small")
		var middle := (size.y + font.get_ascent(text_size) - font.get_descent(text_size)) * 0.5
		draw_string(font, Vector2(bar.end.x + 3.0, middle), str(ceili(_ratio * 100.0)), HORIZONTAL_ALIGNMENT_RIGHT, size.x - bar.end.x - 3.0, text_size, UiStyle.TEXT if level == Condition.Level.FINE else color)


func _draw_ring(shown: float, color: Color, sign_color: Color, is_flashing: bool, glow: float) -> void:
	var radius := _get_bar_rect().size.x * 0.5
	var centre := Vector2(radius, radius)
	var canvas := get_canvas_item()
	var width := RING_TOUCH if UiStyle.is_touch else RING_PC
	var disc := Smooth.circle(centre, radius)
	Smooth.halo(canvas, disc, GLOW, Color(color, 0.6 * glow))
	Smooth.fill(canvas, disc, BACK, BACK)
	Smooth.ring(canvas, centre, radius, width, UiStyle.TEXT if is_flashing else BACK_LINE)
	if _shown_loss > _ratio:
		Smooth.ring(canvas, centre, radius, width, LOST, _ratio, _shown_loss)
	Smooth.ring(canvas, centre, radius, width, color, 0.0, shown)
	if preview > _ratio:
		Smooth.ring(canvas, centre, radius, width, PREVIEW, _ratio, preview)
	elif preview >= 0.0:
		Smooth.ring(canvas, centre, radius, width, LOST, preview, _ratio)
	if icon != null:
		var mark_size := Vector2.ONE * _get_icon_size()
		draw_texture_rect(icon, Rect2(centre - mark_size * 0.5, mark_size), false, sign_color)
	if trend != 0:
		var at := centre + Vector2(radius, radius) * 0.74
		var spot := Smooth.circle(at, radius * 0.34)
		Smooth.fill(canvas, spot, UiStyle.INK, UiStyle.INK)
		_draw_trend(at, color)


func _draw_trend(at: Vector2, color: Color) -> void:
	if trend != 0:
		UiStyle.draw_arrow(self, at, 7.0 if UiStyle.is_touch else 5.0, color, trend < 0)


## The stretch between two shares of the bar: lit from above, round where the bar is round.
func _draw_part(bar: Rect2, from: float, to: float, color: Color) -> void:
	if to > from and bar.size.x * (to - from) > 0.1:
		Smooth.fill(get_canvas_item(), Smooth.round_rect(bar, bar.size.y * 0.5, from, to), color.lightened(0.12), color.darkened(0.16))
