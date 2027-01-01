class_name ChoiceButton
extends Button
## One out of a few values. A click takes the next one, a click at its left end the one before.
## The pips below say how many there are and which of them it is.

signal turned(by: int)

const EDGE := 8.0
## The part at the left that goes back.
const BACK_SHARE := 0.25
const PIP_PC := Vector2(8, 1.5)
const PIP_TOUCH := Vector2(14, 2)
## Half as wide and half as high as the arrows at its ends.
const ARROW := Vector2(2.0, 3.2)

var _number := 0
var _index := 0
var _goes_back := false


func _init() -> void:
	pressed.connect(func() -> void: turned.emit(-1 if _goes_back else 1))
	for state_changed: Signal in [mouse_entered, mouse_exited]:
		state_changed.connect(queue_redraw)


## `index` is -1 for a value that is none of them.
func show_choice(new_text: String, index: int, number: int) -> void:
	text = new_text
	_index = index
	_number = number
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click != null and click.pressed:
		_goes_back = not UiStyle.is_touch and click.position.x < size.x * BACK_SHARE
	elif event is InputEventKey and event.is_pressed():
		_goes_back = false
		for pair: Array in [[&"ui_left", -1], [&"ui_right", 1]]:
			if event.is_action_pressed(pair[0]):
				accept_event()
				Sounds.play_interface(&"ui_click")
				turned.emit(pair[1])


func _draw() -> void:
	var pip := PIP_TOUCH if UiStyle.is_touch else PIP_PC
	var gap := 3.0
	var on := get_canvas_item()
	var start := roundf((size.x - _number * (pip.x + gap) + gap) * 0.5)
	for i in _number:
		var pip_color := UiStyle.TEXT if i == _index else UiStyle.LINE.lightened(0.15)
		Smooth.fill(on, Smooth.round_rect(Rect2(Vector2(start + i * (pip.x + gap), size.y - pip.y - 3.0), pip), pip.y * 0.5), pip_color, pip_color)
	if UiStyle.is_touch:
		return                                   # a finger has no use for so small a target
	var color := UiStyle.TEXT if is_hovered() else UiStyle.DIM
	var middle := size.y * 0.5
	for side: float in [-1.0, 1.0]:
		var tip := Vector2(EDGE if side < 0.0 else size.x - EDGE, middle)
		var corners := PackedVector2Array([tip, tip - Vector2(ARROW.x * 2.0 * side, -ARROW.y), tip - Vector2(ARROW.x * 2.0 * side, ARROW.y)])
		if side < 0.0:
			corners.reverse()
		Smooth.fill(on, corners, color, color)
