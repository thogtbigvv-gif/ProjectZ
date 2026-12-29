class_name WorldPanel
extends CanvasLayer
## A panel about something in the world: a bed, a stove, a person. The world does not wait
## meanwhile. Walking away, being hit, using the thing again or "back" closes it.

signal toggled(is_open: bool)

const CLOSE_DISTANCE_M := 2.4
const REFRESH_SECONDS := 0.5

var _player: Player
## What it is about.
var _thing: Node2D
var _touch := false
var _refresh_left := 0.0

@onready var _safe: Control = $Safe
@onready var _panel: PanelContainer = $Safe/Panel
## May be null: nobody leaves a conversation by a cross.
@onready var _head := get_node_or_null(^"%Head") as PanelHead


func _ready() -> void:
	_panel.hide()
	if _head != null:
		_head.closed.connect(close)
	UiStyle.add_sounds(self)
	get_viewport().size_changed.connect(_fit)
	_fit()


func bind(player: Player) -> void:
	close()
	_player = player
	player.health.damaged.connect(func(_amount: float, source: Node2D) -> void:
		if source != null:                   # hunger and cold hurt too, and food and fire are what helps
			close())


func set_touch(enabled: bool) -> void:
	_touch = enabled
	if _head != null:
		_head.set_touch(enabled)
	_shrink()


func is_open() -> bool:
	return _panel.visible


## Where it is on the screen; nowhere while it is closed.
func get_area() -> Rect2:
	return _panel.get_global_rect() if is_open() else Rect2()


func close() -> void:
	var was_open := is_open()
	_panel.hide()
	_thing = null
	if was_open:
		toggled.emit(false)


## The same thing a second time closes it.
func _open_at(thing: Node2D) -> void:
	if is_open() and thing == _thing:
		close()
		return
	_thing = thing
	_refresh_left = REFRESH_SECONDS
	_refresh()
	if _thing == null:                       # there was nothing to show after all
		return
	_panel.show()
	_shrink()
	UiStyle.rise(self, _safe)
	toggled.emit(true)


func _process(delta: float) -> void:
	if not is_open():
		return
	if not is_instance_valid(_thing) or not is_instance_valid(_player) or Iso.distance(_player.global_position, _thing.global_position) > CLOSE_DISTANCE_M:
		close()
		return
	_refresh_left -= delta
	if _refresh_left <= 0.0 and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):    # things go on while one is thinking, but not under the finger
		_refresh_left = REFRESH_SECONDS
		_refresh()


## Shows how things are now.
func _refresh() -> void:
	pass


func _shrink() -> void:
	ScreenArea.shrink(_panel, -4.0 if _touch else 0.0)


func _fit() -> void:
	ScreenArea.apply(_safe)
