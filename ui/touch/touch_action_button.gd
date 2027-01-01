class_name TouchActionButton
extends Control
## Round multitouch button that presses an InputMap action.

@export var action: StringName
@export var icon: Texture2D
## Translation key of what it does, written below it as long as `caption_alpha` is above 0.
@export var caption := ""
## Tap on / tap off, for actions that are tiring to hold on a phone.
@export var is_toggle := false
## Shown greyed out while the system behind it does not exist yet.
@export var disabled := false

const CAPTION_SIZE := 11
const FONT := preload("res://assets/fonts/RobotoCondensed-Medium.ttf")
## How much of the button its icon takes.
const ICON_SHARE := 0.46
const PLATE := Color("12141bb8")
const PLATE_LOW := Color("0b0c11b8")
const PRESSED := Color("d8d3c4e6")
const PRESSED_LOW := Color("b5b0a1e6")
const RIM := Color(1, 1, 1, 0.3)

var is_down := false
## Shown as pressed although no finger is on it, because what it stands for is going on.
var is_lit := false
## There is nothing it could do just now. It can be pressed all the same.
var is_pale := false

var caption_alpha := 0.0:
	set(value):
		if value != caption_alpha:
			caption_alpha = value
			queue_redraw()

var _finger := -1


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	visibility_changed.connect(cancel)
	queue_redraw()


func _input(event: InputEvent) -> void:
	var touch := event as InputEventScreenTouch
	if touch == null or not is_visible_in_tree():
		return
	if touch.pressed and _finger < 0 and _contains((make_input_local(touch) as InputEventScreenTouch).position):
		get_viewport().set_input_as_handled()
		if disabled:
			return
		_finger = touch.index
		_send(not is_down if is_toggle else true)
	elif not touch.pressed and touch.index == _finger:
		get_viewport().set_input_as_handled()
		_finger = -1
		if not is_toggle:
			_send(false)


func cancel() -> void:
	_finger = -1
	if is_down:
		_send(false)


func set_icon(new_icon: Texture2D) -> void:
	icon = new_icon
	queue_redraw()


func set_disabled(value: bool) -> void:
	disabled = value
	queue_redraw()


func set_lit(value: bool) -> void:
	if value != is_lit:
		is_lit = value
		queue_redraw()


func set_pale(value: bool) -> void:
	if value != is_pale:
		is_pale = value
		queue_redraw()


func _contains(point: Vector2) -> bool:
	return point.distance_to(size * 0.5) <= size.x * 0.5 + 4.0


func _send(down: bool) -> void:
	is_down = down
	var event := InputEventAction.new()
	event.action = action
	event.pressed = down
	event.strength = 1.0 if down else 0.0
	Input.parse_input_event(event)
	queue_redraw()


func _draw() -> void:
	var tint := Color(1, 1, 1, 0.5) if disabled or (is_pale and not is_down) else Color.WHITE
	var is_bright := is_down or is_lit
	var plate := Smooth.circle(size * 0.5, size.x * 0.5)
	Smooth.fill(get_canvas_item(), plate, (PRESSED if is_bright else PLATE) * tint, (PRESSED_LOW if is_bright else PLATE_LOW) * tint)
	Smooth.outline(get_canvas_item(), plate, 1.0, RIM * tint, RIM * tint)
	var icon_size := (size * ICON_SHARE).round()
	draw_texture_rect(icon, Rect2((size - icon_size) * 0.5, icon_size), false, (UiStyle.INK if is_bright else UiStyle.TEXT) * tint)
	if caption_alpha > 0.0:
		_draw_caption(tr(caption))


## On a strip of its own over the lower edge of the button: below it there is no room.
func _draw_caption(text: String) -> void:
	var width := FONT.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, CAPTION_SIZE).x
	var strip := Rect2((size.x - width) * 0.5 - 5.0, size.y - 9.0, width + 10.0, 14.0)
	var ground := Color(UiStyle.STRIP, UiStyle.STRIP.a * caption_alpha)
	Smooth.fill(get_canvas_item(), Smooth.round_rect(strip, strip.size.y * 0.5), ground, ground)
	draw_string(FONT, strip.position + Vector2(5, 11), text, HORIZONTAL_ALIGNMENT_LEFT, -1, CAPTION_SIZE, Color(UiStyle.TEXT, caption_alpha))
