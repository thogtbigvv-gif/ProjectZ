class_name PlayerInput
extends Node
## Turns InputMap actions into intent. Keyboard, mouse and the touch controls all
## feed the same actions, so gameplay code never asks which platform it runs on.

signal attack_requested(aim: Vector2)
signal shove_requested(aim: Vector2)
signal interact_requested
signal dodge_requested
## Crouching is switched on and off by the same key, on every platform.
signal crouch_requested
## The moment the wish to run begins. Whether it lasts is what wants_run() says.
signal run_requested

## Desired movement as a ground-space vector, length 0..1.
func get_move() -> Vector2:
	return Input.get_vector(&"move_left", &"move_right", &"move_up", &"move_down")


func wants_run() -> bool:
	return Input.is_action_pressed(&"run")


func _unhandled_input(event: InputEvent) -> void:
	# Godot also sends touches as fake mouse clicks (GUI controls rely on it). Those
	# must not count as "left click": every tap on a phone would throw a shove.
	if event is InputEventMouse and event.device == InputEvent.DEVICE_ID_EMULATION:
		return
	if event.is_action_pressed(&"attack") and not event.is_echo():
		attack_requested.emit(_aim(event))
	elif event.is_action_pressed(&"shove") and not event.is_echo():
		shove_requested.emit(_aim(event))
	elif event.is_action_pressed(&"interact") and not event.is_echo():
		interact_requested.emit()
	elif event.is_action_pressed(&"dodge") and not event.is_echo():
		dodge_requested.emit()
	elif event.is_action_pressed(&"crouch") and not event.is_echo():
		crouch_requested.emit()
	elif event.is_action_pressed(&"run") and not event.is_echo():
		run_requested.emit()


## Ground direction towards the mouse, or zero for "wherever I am facing".
func _aim(event: InputEvent) -> Vector2:
	var body := get_parent() as Node2D
	if event is InputEventMouseButton and body != null:
		return Iso.direction(body.global_position, body.get_global_mouse_position())
	return Vector2.ZERO
