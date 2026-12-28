class_name GameMenu
extends CanvasLayer
## Buttons under the title that the HUD shows at the start, in a pause and after death,
## the rules for a new game, and the volumes. Only reports what was chosen; Main acts on it.

signal continued
signal save_requested
signal load_requested
signal new_game_requested(settings: SandboxSettings)
signal quit_requested
## The rules or the volumes were opened or closed. They need the room of the title.
signal panel_toggled(is_open: bool)

enum Mode { START, PAUSED, DEAD }

const BUTTON_PC := Vector2(120, 20)
const BUTTON_TOUCH := Vector2(150, 40)
## Rules on a phone: two columns of large buttons that carry their own label.
const RULE_TOUCH := Vector2(256, 40)

var _touch := false
var _chosen := SandboxSettings.new()
var _choice_buttons: Dictionary[String, Button] = {}

@onready var _safe: Control = $Safe
@onready var _buttons: GridContainer = %Buttons
@onready var _continue: Button = %Continue
@onready var _save: Button = %Save
@onready var _load: Button = %Load
@onready var _rules: PanelContainer = %Rules
@onready var _choices: GridContainer = %Choices
@onready var _warning: Label = %Warning
@onready var _sound: SoundPanel = %SoundPanel


func _ready() -> void:
	hide()
	_continue.pressed.connect(continued.emit)
	_save.pressed.connect(save_requested.emit)
	_load.pressed.connect(load_requested.emit)
	%NewGame.pressed.connect(_show_rules.bind(true))
	%Quit.pressed.connect(quit_requested.emit)
	%Back.pressed.connect(_show_rules.bind(false))
	%Sound.pressed.connect(_show_sound.bind(true))
	_sound.closed.connect(_show_sound.bind(false))
	%Start.pressed.connect(func() -> void: new_game_requested.emit(_chosen.with_new_seed()))
	for property: String in SandboxSettings.CHOICES:
		var label := Label.new()
		label.text = "SETTING_" + property.to_upper()
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_choices.add_child(label)
		var button := Button.new()
		button.pressed.connect(_next_choice.bind(property))
		_choices.add_child(button)
		_choice_buttons[property] = button
	for button: Button in find_children("*", "Button", true, false):
		button.pressed.connect(Sounds.play_interface.bind(&"ui_click"))
	set_touch(false)
	get_viewport().size_changed.connect(_fit)
	_fit()


func open(mode: Mode) -> void:
	_continue.visible = mode != Mode.DEAD
	_save.visible = mode == Mode.PAUSED
	_save.text = "MENU_SAVE"
	_save.disabled = false
	(%Quit as Button).text = "MENU_QUIT_DEAD" if mode == Mode.DEAD else "MENU_QUIT"
	_load.visible = mode != Mode.START and SaveFile.exists()
	_chosen = SandboxSettings.active.duplicate() as SandboxSettings
	for property in _choice_buttons:
		_show_choice(property)
	show()
	_show_rules(false)


func set_touch(enabled: bool) -> void:
	_touch = enabled
	_buttons.columns = 2 if enabled else 1
	for node: Control in find_children("*", "Label", true, false) + find_children("*", "Button", true, false):
		node.add_theme_font_size_override(&"font_size", 16 if enabled else 8)
		if node is Button and not _sound.is_ancestor_of(node):
			node.custom_minimum_size = BUTTON_TOUCH if enabled else BUTTON_PC
	_sound.set_touch(enabled)
	_rules.custom_minimum_size.x = 540.0 if enabled else 380.0
	for property in _choice_buttons:
		(_choices.get_child(_choice_buttons[property].get_index() - 1) as Control).visible = not enabled
		if enabled:
			_choice_buttons[property].custom_minimum_size = RULE_TOUCH
		_show_choice(property)


## Tells the player whether saving worked.
func show_saved(worked: bool) -> void:
	_save.text = "MENU_SAVED" if worked else "MENU_SAVE_FAILED"
	_save.disabled = worked
	_load.visible = SaveFile.exists()
	_focus(_continue)


## True while the rules or the volumes cover the buttons.
func is_in_panel() -> bool:
	return visible and (_rules.visible or _sound.visible)


## Leaves the rules or the volumes. False if neither was open.
func go_back() -> bool:
	if not is_in_panel():
		return false
	_show_rules(false)
	return true


func _show_sound(open_sound: bool) -> void:
	_sound.visible = open_sound
	_buttons.visible = not open_sound
	panel_toggled.emit(open_sound)
	_focus(_sound.get_first_button() if open_sound else %Sound as Button)


func _show_rules(open_rules: bool) -> void:
	_sound.hide()
	_rules.visible = open_rules
	_buttons.visible = not open_rules
	panel_toggled.emit(open_rules)
	_warning.visible = SaveFile.exists()
	if open_rules:
		_focus(%Start as Button)
	else:
		_focus(_continue if _continue.visible else _load if _load.visible else %NewGame as Button)


func _next_choice(property: String) -> void:
	var values: Array = SandboxSettings.CHOICES[property].values()
	_chosen.set(property, values[(values.find(_chosen.get(property)) + 1) % values.size()])
	_show_choice(property)


func _show_choice(property: String) -> void:
	var levels: Dictionary = SandboxSettings.CHOICES[property]
	var level: Variant = levels.find_key(_chosen.get(property))
	var text := tr(level if level != null else "LEVEL_CUSTOM")
	_choice_buttons[property].text = "%s: %s" % [tr("SETTING_" + property.to_upper()), text] if _touch else text


## Keyboard players can use arrows and Enter. On a phone the frame would only confuse.
func _focus(button: Button) -> void:
	if not _touch:
		button.grab_focus()


func _fit() -> void:
	ScreenArea.apply(_safe)
