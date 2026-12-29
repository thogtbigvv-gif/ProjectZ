class_name TouchControls
extends CanvasLayer
## On-screen controls for phones and tablets, plus pinch to zoom.

const PINCH_STEP := 1.22
## So long the buttons say what they do when the game has begun, like the strip of keys on a PC.
const CAPTION_SECONDS := 14.0
const CAPTION_FADE := 1.0
const ICON_ATTACK := preload("res://assets/prototype/ui/icon_attack.png")
const ICON_PUNCH := preload("res://assets/prototype/ui/icon_punch.png")

var _fingers: Dictionary[int, Vector2] = {}
var _pinch_reference := 0.0
var _player: Player
var _caption_left := CAPTION_SECONDS

@onready var _safe: Control = $Safe
@onready var _attack: TouchActionButton = $Safe/Attack
@onready var _buttons: Array = _safe.find_children("*", "TouchActionButton", false, false)
@onready var _run: TouchActionButton = $Safe/Run
@onready var _crouch: TouchActionButton = $Safe/Crouch
@onready var _interact: TouchActionButton = $Safe/Interact


func _ready() -> void:
	get_viewport().size_changed.connect(_fit)
	_fit()


func bind(player: Player) -> void:
	_player = player
	set_armed(player.melee.get_weapon() != null)
	set_crouching(player.is_crouching)


## The hand is lit while pressing it would put an end to something, and pale as long as there
## is nothing to use.
func _process(delta: float) -> void:
	if visible and _caption_left > -CAPTION_FADE:
		_caption_left -= delta
		for button: TouchActionButton in _buttons:
			button.caption_alpha = clampf(1.0 + _caption_left / CAPTION_FADE, 0.0, 1.0)
	if not visible or not is_instance_valid(_player):
		return
	var can_stop := _player.interaction.can_stop()
	_interact.set_lit(can_stop)
	_interact.set_pale(not can_stop and _player.interactor.focus == null)


## The large button strikes with whatever there is.
func set_armed(is_armed: bool) -> void:
	_attack.set_icon(ICON_ATTACK if is_armed else ICON_PUNCH)


## One cannot do both: whoever crouches down has stopped running.
func set_crouching(is_crouching: bool) -> void:
	_crouch.set_lit(is_crouching)
	if is_crouching:
		_run.cancel()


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
