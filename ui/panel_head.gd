class_name PanelHead
extends VBoxContainer
## The upper edge of every panel: the way back, what this is, the way out, and the ornament. So
## leaving is always in the same corner.

signal closed
signal went_back

const BUTTON_PC := Vector2(20, 18)
const BUTTON_TOUCH := Vector2(40, 40)

var title: String:
	set(value):
		title = value
		_title.text = value

var _title := Label.new()
var _back := _make_button(&"back", "MENU_BACK")
var _close := _make_button(&"close", "ACTION_STEP_BACK")


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override(&"separation", 3)
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override(&"separation", 6)
	_title.theme_type_variation = &"Heading"
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	for part: Control in [_back, _title, _close]:
		row.add_child(part)
	add_child(row)
	add_child(Ornament.new())
	_back.hide()
	_back.pressed.connect(func() -> void: went_back.emit())
	_close.pressed.connect(func() -> void: closed.emit())


func _ready() -> void:
	set_touch(UiStyle.is_touch)


func set_touch(enabled: bool) -> void:
	for button: Button in [_back, _close]:
		button.custom_minimum_size = BUTTON_TOUCH if enabled else BUTTON_PC


## Whether there is a page before this one.
func show_back(is_possible: bool) -> void:
	_back.visible = is_possible


func _make_button(icon: StringName, hint_key: String) -> Button:
	var button := Button.new()
	button.name = "Back" if icon == &"back" else "Close"
	button.theme_type_variation = &"FlatButton"
	button.focus_mode = Control.FOCUS_NONE
	button.tooltip_text = hint_key
	var mark := Mark.create(icon, UiStyle.TEXT)
	mark.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	button.add_child(mark)
	return button
