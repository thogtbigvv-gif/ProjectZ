class_name TouchControls
extends CanvasLayer
## On-screen controls for phones and tablets, plus pinch to zoom.

const PINCH_STEP := 1.22
const ICON_ATTACK := preload("res://assets/prototype/ui/icon_attack.png")
const ICON_SHOVE := preload("res://assets/prototype/ui/icon_shove.png")

var _fingers: Dictionary[int, Vector2] = {}
var _pinch_reference := 0.0

@onready var _safe: Control = $Safe
@onready var _attack: TouchActionButton = $Safe/Attack
@onready var _shove: TouchActionButton = $Safe/Shove


func _ready() -> void:
	get_viewport().size_changed.connect(_fit)
	_fit()


## With empty hands the large button shoves; with a weapon it strikes and shoving gets
## a button of its own.
func set_armed(is_armed: bool) -> void:
	_attack.set_icon(ICON_ATTACK if is_armed else ICON_SHOVE)
	_shove.visible = is_armed


## Fingers that no button or joystick claimed arrive here.
func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed:
			_fingers[touch.index] = touch.position
		else:
			_fingers.erase(touch.index)
		_pinch_reference = _spread()
	elif event is InputEventScreenDrag:
		var drag := event as InputEventScreenDrag
		if _fingers.has(drag.index):
			_fingers[drag.index] = drag.position
			_update_pinch()


func _update_pinch() -> void:
	var spread := _spread()
	if spread <= 0.0 or _pinch_reference <= 0.0:
		return
	if spread > _pinch_reference * PINCH_STEP:
		_pinch_reference = spread
		_tap(&"zoom_in")
	elif spread < _pinch_reference / PINCH_STEP:
		_pinch_reference = spread
		_tap(&"zoom_out")


func _spread() -> float:
	if _fingers.size() != 2:
		return 0.0
	var points := _fingers.values()
	return (points[0] as Vector2).distance_to(points[1])


func _tap(action: StringName) -> void:
	for down: bool in [true, false]:
		var event := InputEventAction.new()
		event.action = action
		event.pressed = down
		Input.parse_input_event(event)


func _fit() -> void:
	ScreenArea.apply(_safe)
