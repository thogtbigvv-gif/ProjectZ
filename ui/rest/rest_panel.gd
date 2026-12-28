class_name RestPanel
extends CanvasLayer
## Asks what to do in a bed or on a bench, says what speaks against it, and darkens the
## picture while time flies. Any key, click or tap ends that.

const CLOSE_DISTANCE_M := 2.4
const FADE_SECONDS := 0.5
const REFRESH_SECONDS := 0.5
const DARK_ASLEEP := 0.88
const DARK_WAITING := 0.35
## Risk per hour from which the neighbourhood counts as restless, and as crowded.
const SOME_RISK := 0.03
const HIGH_RISK := 0.1

var _player: Player
var _spot: RestSpot
var _touch := false
var _refresh_left := 0.0
var _tween: Tween

@onready var _safe: Control = $Safe
@onready var _panel: PanelContainer = $Safe/Panel
@onready var _title: Label = $Safe/Panel/Box/Title
@onready var _text: Label = $Safe/Panel/Box/Text
@onready var _sleep: Button = $Safe/Panel/Box/Sleep
@onready var _wait_hour: Button = $Safe/Panel/Box/WaitHour
@onready var _wait_morning: Button = $Safe/Panel/Box/WaitMorning
@onready var _close: Button = $Safe/Panel/Box/Close
@onready var _hint: Label = $Safe/Hint
@onready var _dark: ColorRect = $Dark/Colour


func _ready() -> void:
	_panel.hide()
	_hint.hide()
	_dark.modulate.a = 0.0
	_sleep.pressed.connect(func() -> void: _player.sleep.fall_asleep(_spot))
	_wait_hour.pressed.connect(func() -> void: _player.sleep.wait(_spot, 60.0))
	_wait_morning.pressed.connect(func() -> void: _player.sleep.wait(_spot, _player.sleep.get_minutes_until_morning()))
	_close.pressed.connect(close)
	get_viewport().size_changed.connect(_fit)
	_fit()


func bind(player: Player) -> void:
	close()
	_on_ended("")
	_player = player
	player.rest_requested.connect(open)
	player.health.damaged.connect(func(_amount: float, _source: Node2D) -> void: close())
	player.sleep.started.connect(_on_started)
	player.sleep.ended.connect(_on_ended)


func set_touch(enabled: bool) -> void:
	_touch = enabled
	for control: Control in [_title, _text, _hint, _sleep, _wait_hour, _wait_morning, _close]:
		control.add_theme_font_size_override(&"font_size", 16 if enabled else 8)
		if control is Button:
			control.custom_minimum_size.y = 34.0 if enabled else 0.0
	_text.custom_minimum_size.x = 330.0 if enabled else 200.0


func is_open() -> bool:
	return _panel.visible


## The same place a second time closes it.
func open(spot: RestSpot) -> void:
	if is_open() and spot == _spot:
		close()
		return
	_spot = spot
	_refresh()
	_panel.show()


func close() -> void:
	_panel.hide()
	_spot = null


func _process(delta: float) -> void:
	if not is_open():
		return
	if not is_instance_valid(_spot) or not _spot.enabled or not is_instance_valid(_player) or Iso.distance(_player.global_position, _spot.global_position) > CLOSE_DISTANCE_M:
		close()
		return
	_refresh_left -= delta
	if _refresh_left <= 0.0:                 # somebody may turn up while one is thinking
		_refresh()


## Before the pause menu and the hands get to see it.
func _input(event: InputEvent) -> void:
	if not is_instance_valid(_player) or not _player.sleep.is_active() or not event.is_pressed() or event.is_echo():
		return
	if event is InputEventKey or event is InputEventMouseButton or event is InputEventScreenTouch or event is InputEventJoypadButton:
		get_viewport().set_input_as_handled()
		_player.sleep.wake()


func _refresh() -> void:
	_refresh_left = REFRESH_SECONDS
	var sleep := _player.sleep
	var shelter := Shelter.around(_player)
	_player.body_temperature.feel()
	_title.text = tr(_spot.name_key)
	var hours := sleep.get_hours(_spot)
	var problem := sleep.get_problem(shelter)
	var sleep_problem := sleep.get_sleep_problem(shelter) if _spot.quality > 0.0 else problem
	var lines: Array[String] = [tr("REST_STATE_" + RestComponent.Stage.find_key(_player.rest.stage))]
	if not sleep_problem.is_empty():
		lines.append(tr(sleep_problem))
	if problem.is_empty():
		var risk := shelter.get_risk()
		lines.append(tr("REST_RISK_HIGH" if risk >= HIGH_RISK else "REST_RISK_SOME" if risk >= SOME_RISK else "REST_RISK_LOW"))
		for warning in sleep.get_warnings(_spot, shelter, hours if sleep_problem.is_empty() and _spot.quality > 0.0 else 1.0):
			lines.append(tr(warning))
	_text.text = "\n".join(lines)
	_sleep.visible = _spot.quality > 0.0
	_sleep.disabled = not sleep_problem.is_empty()
	_sleep.text = tr("REST_SLEEP") % maxi(roundi(hours), 1)
	_wait_hour.disabled = not problem.is_empty()
	_wait_morning.disabled = not problem.is_empty()
	_wait_morning.visible = sleep.is_night()
	_panel.reset_size()


func _on_started(is_asleep: bool) -> void:
	close()
	_hint.text = tr("REST_WAKE_TOUCH" if _touch else "REST_WAKE_KEYS")
	_hint.show()
	_fade_to(DARK_ASLEEP if is_asleep else DARK_WAITING)


func _on_ended(_reason: String) -> void:
	_hint.hide()
	_fade_to(0.0)


func _fade_to(alpha: float) -> void:
	if _tween != null:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(_dark, "modulate:a", alpha, FADE_SECONDS)


func _fit() -> void:
	ScreenArea.apply(_safe)
