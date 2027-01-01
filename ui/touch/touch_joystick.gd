class_name TouchJoystick
extends Control
## Floating joystick. It centres itself wherever the thumb lands inside this
## control's rectangle and drives the same move_* actions as the keyboard.
##
## Godot 4.7+ has a native VirtualJoystick, but it can only pass on the raw screen
## direction, while movement needs a direction on the ground (see _move_to).

const ACTIONS: Array[StringName] = [&"move_left", &"move_right", &"move_up", &"move_down"]

const KNOB_RADIUS := 23.0
const RIM_WIDTH := 16.0
const GROUND := Color("0d0e1470")

@export var radius := 40.0
@export_range(0, 0.9) var dead_zone := 0.18

## Current output, in screen orientation, length 0..1.
var output := Vector2.ZERO

var _finger := -1
var _centre := Vector2.ZERO

var _knob := Vector2.ZERO


func _ready() -> void:
	resized.connect(_rest)
	visibility_changed.connect(release)
	_rest()


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if event is InputEventScreenTouch:
		var touch := make_input_local(event) as InputEventScreenTouch
		if touch.pressed and _finger < 0 and Rect2(Vector2.ZERO, size).has_point(touch.position):
			_finger = touch.index
			_centre = touch.position.clamp(Vector2.ONE * radius, size - Vector2.ONE * radius)
			_move_to(touch.position)
			get_viewport().set_input_as_handled()
		elif not touch.pressed and touch.index == _finger:
			release()
			get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag and (event as InputEventScreenDrag).index == _finger:
		_move_to((make_input_local(event) as InputEventScreenDrag).position)
		get_viewport().set_input_as_handled()


func release() -> void:
	_finger = -1
	output = Vector2.ZERO
	for action in ACTIONS:
		if Input.is_action_pressed(action):
			Input.action_release(action)
	if is_node_ready():
		_rest()


func _move_to(point: Vector2) -> void:
	var raw := ((point - _centre) / radius).limit_length()
	_place(_centre + raw * radius, 1.0)
	var length := raw.length()
	output = Vector2.ZERO if length < dead_zone else raw / length * inverse_lerp(dead_zone, 1.0, length)
	# The thumb points at the screen; gameplay wants a direction on the ground.
	var ground := Vector2(output.x, output.y * 2.0).normalized() * output.length()
	_drive(&"move_left", -ground.x)
	_drive(&"move_right", ground.x)
	_drive(&"move_up", -ground.y)
	_drive(&"move_down", ground.y)


func _drive(action: StringName, strength: float) -> void:
	if strength > 0.0:
		Input.action_press(action, strength)
	elif Input.is_action_pressed(action):
		Input.action_release(action)


func _rest() -> void:
	_centre = Vector2(radius + 22.0, size.y - radius - 18.0)
	_place(_centre, 0.55)


func _place(knob_centre: Vector2, alpha: float) -> void:
	_knob = knob_centre
	modulate.a = alpha
	queue_redraw()


## A field to move in, and under the thumb what moves.
func _draw() -> void:
	var canvas := get_canvas_item()
	var field := Smooth.circle(_centre, radius + RIM_WIDTH)
	Smooth.fill(canvas, field, GROUND, GROUND)
	Smooth.outline(canvas, field, 1.0, Color(UiStyle.TEXT, 0.35), Color(UiStyle.TEXT, 0.35))
	var knob := Smooth.circle(_knob, KNOB_RADIUS)
	Smooth.fill(canvas, knob, Color(UiStyle.TEXT, 0.42), Color(UiStyle.TEXT, 0.24))
	Smooth.outline(canvas, knob, 1.0, Color(UiStyle.TEXT, 0.8), Color(UiStyle.TEXT, 0.5))
