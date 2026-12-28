class_name SoundPanel
extends PanelContainer
## One row per volume: less, how much, more. Buttons instead of sliders, because a slider
## is hard to hit with a thumb and cannot be told apart from scrolling.

signal closed

const STEPS := 10
const BUTTON_PC := Vector2(22, 18)
const BUTTON_TOUCH := Vector2(48, 40)
const BAR_PC := Vector2(82, 7)
const BAR_TOUCH := Vector2(122, 12)
## What is played to let the player judge the new volume.
const SAMPLES: Dictionary[StringName, StringName] = {&"Master": &"ui_click", &"Effects": &"door_wood_close", &"Ambience": &"far_dog", &"Interface": &"ui_click"}

var _bars: Dictionary[StringName, StatBar] = {}

@onready var _volumes: GridContainer = $Box/Volumes
@onready var _done: Button = $Box/Done


func _ready() -> void:
	_done.pressed.connect(closed.emit)
	visibility_changed.connect(_refresh)
	for bus in DeviceSettings.DEFAULT_VOLUMES:
		var label := Label.new()
		label.text = "VOLUME_" + String(bus).to_upper()
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_volumes.add_child(label)
		_volumes.add_child(_make_button("-", bus, -1))
		var bar := StatBar.new()
		bar.name = bus
		bar.fill = Color("8199a3")
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_volumes.add_child(bar)
		_bars[bus] = bar
		_volumes.add_child(_make_button("+", bus, 1))
	_refresh()


func set_touch(enabled: bool) -> void:
	for button: Button in _volumes.find_children("*", "Button", true, false):
		button.custom_minimum_size = BUTTON_TOUCH if enabled else BUTTON_PC
	for bar: StatBar in _bars.values():
		bar.custom_minimum_size = BAR_TOUCH if enabled else BAR_PC
	_done.custom_minimum_size = Vector2(120, BUTTON_TOUCH.y if enabled else 20.0)


func get_first_button() -> Button:
	return _volumes.get_child(1) as Button


func _make_button(text: String, bus: StringName, direction: int) -> Button:
	var button := Button.new()
	button.text = text
	button.name = "%s%s" % [bus, "Less" if direction < 0 else "More"]
	button.pressed.connect(_change.bind(bus, direction))
	return button


func _change(bus: StringName, direction: int) -> void:
	DeviceSettings.set_volume(bus, roundf(DeviceSettings.get_volume(bus) * STEPS + direction) / STEPS)
	_refresh()
	Sounds.play_interface(SAMPLES[bus])


func _refresh() -> void:
	for bus in _bars:
		_bars[bus].reset(DeviceSettings.get_volume(bus))
