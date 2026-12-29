class_name SettingsPanel
extends PanelContainer
## What belongs to this device: the language, the window, and one row per volume: less, how much,
## more. Buttons instead of sliders, because a slider is hard to hit with a thumb and cannot be
## told apart from scrolling.

signal closed

const STEPS := 10
const BUTTON_PC := 22.0
const BUTTON_TOUCH := 48.0
const BAR_PC := Vector2(102, 7)
const BAR_TOUCH := Vector2(122, 12)
## As wide as the row of buttons and the bar below it.
const CHOICE_PC := 178.0
const CHOICE_TOUCH := 256.0
const LANGUAGES: Dictionary[String, String] = {"": "LANGUAGE_AUTO", "en": "LANGUAGE_EN", "mn": "LANGUAGE_MN"}
## What is played to let the player judge the new volume.
const SAMPLES: Dictionary[StringName, StringName] = {&"Master": &"ui_click", &"Effects": &"door_wood_close", &"Ambience": &"far_dog", &"Interface": &"ui_click"}

var _bars: Dictionary[StringName, StatBar] = {}
var _language: ChoiceButton
var _window: ChoiceButton
var _touch := false

@onready var _head: PanelHead = $Box/Head
@onready var _choices: GridContainer = $Box/Choices
@onready var _volumes: GridContainer = $Box/Volumes


func _ready() -> void:
	_head.title = "MENU_SETTINGS"
	_head.closed.connect(closed.emit)
	visibility_changed.connect(_refresh)
	_language = _add_choice("SETTING_LANGUAGE", "Language", _change_language)
	_window = _add_choice("SETTING_FULL_SCREEN", "FullScreen", _change_window)
	for bus in DeviceSettings.DEFAULT_VOLUMES:
		_volumes.add_child(_make_label("VOLUME_" + String(bus).to_upper()))
		_volumes.add_child(_make_button("-", bus, -1))
		var bar := StatBar.new()
		bar.name = bus
		bar.bar_size = BAR_PC
		bar.bar_size_touch = BAR_TOUCH
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_volumes.add_child(bar)
		_bars[bus] = bar
		_volumes.add_child(_make_button("+", bus, 1))
	_refresh()


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and is_node_ready():
		_refresh()


func set_touch(enabled: bool) -> void:
	_touch = enabled
	_head.set_touch(enabled)
	for button: Button in _volumes.find_children("*", "Button", true, false):
		button.custom_minimum_size.x = BUTTON_TOUCH if enabled else BUTTON_PC
	for button: ChoiceButton in [_language, _window]:
		button.custom_minimum_size.x = CHOICE_TOUCH if enabled else CHOICE_PC
	_refresh()


func get_first_button() -> Button:
	return _language


func _add_choice(key: String, choice_name: String, change: Callable) -> ChoiceButton:
	_choices.add_child(_make_label(key))
	var button := ChoiceButton.new()
	button.name = choice_name
	button.turned.connect(change)
	_choices.add_child(button)
	return button


func _make_label(key: String) -> Label:
	var label := Label.new()
	label.text = key
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return label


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


func _change_language(by: int) -> void:
	var languages := LANGUAGES.keys()
	DeviceSettings.set_language(languages[posmod(languages.find(DeviceSettings.language) + by, languages.size())])
	_refresh()


func _change_window(_by: int) -> void:
	DeviceSettings.set_full_screen(not DeviceSettings.is_full_screen)
	_refresh()


func _refresh() -> void:
	for bus in _bars:
		_bars[bus].reset(DeviceSettings.get_volume(bus))
	_language.show_choice(tr(LANGUAGES[DeviceSettings.language]), LANGUAGES.keys().find(DeviceSettings.language), LANGUAGES.size())
	var is_full := DeviceSettings.is_full_screen
	_window.show_choice(tr("LEVEL_ON" if is_full else "LEVEL_OFF"), int(is_full), 2)
	for part: Control in [_window, _choices.get_child(_window.get_index() - 1)]:
		part.visible = not _touch            # a phone has no windows
