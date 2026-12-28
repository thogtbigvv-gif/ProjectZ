class_name GameMenu
extends CanvasLayer
## Title screen, pause and death: a list on the left, and beside it what one needs to know.
## Also the rules for a new game, and the volumes. Only reports what was chosen; Main acts
## on it.

signal continued
signal save_requested
signal load_requested
signal new_game_requested(settings: SandboxSettings)
signal quit_requested
signal story_requested

enum Mode { START, PAUSED, DEAD }

const COLUMN_PC := 150.0
const COLUMN_TOUCH := 190.0
## Rules on a phone: two columns of large buttons that carry their own label.
const RULE_TOUCH := 256.0
const RULE_PC := 120.0
## Behind the menu: how much of the world is left.
const SHADES: Dictionary[Mode, Color] = {
	Mode.START: Color("0d0e14a8"), Mode.PAUSED: Color("0d0e14b8"), Mode.DEAD: Color("1a0c0ec4")}
const TITLES: Dictionary[Mode, String] = {Mode.START: "GAME_TITLE", Mode.PAUSED: "PAUSED_TITLE", Mode.DEAD: "DEATH_TITLE"}
## Sizes at which the font has whole pixels.
const TITLE_SIZES: Array[int] = [64, 56, 48, 40, 32]
## Whoever dies is still hammering on the attack button. Nothing can be chosen for so long.
const GRACE_SECONDS := 1.0
## So many things on his mind are named at most.
const MOST_THOUGHTS := 4
const MOST_THOUGHTS_TOUCH := 2

## What is in the saved game, for the button that loads it. Empty if nobody knows.
var saved_at := ""

var _touch := false
var _mode := Mode.START
var _player: Player
var _grace_left := 0.0
var _chosen := SandboxSettings.new()
var _choice_buttons: Dictionary[String, Button] = {}

@onready var _safe: Control = $Safe
@onready var _shade: ColorRect = $Shade
@onready var _side: ColorRect = $Side
@onready var _page: Control = %Page
@onready var _column: Control = %Column
@onready var _title: Label = %Title
@onready var _subtitle: Label = %Subtitle
@onready var _hint: Label = %Hint
@onready var _saved: Label = %Saved
@onready var _notes: Button = %Notes
@onready var _reader: NoteReader = %Reader
@onready var _state: Control = %State
@onready var _report: ConditionReport = %Report
@onready var _controls: Control = %Controls
@onready var _mind: Control = %Mind
@onready var _thoughts: ConditionReport = %Thoughts
@onready var _story: Button = %Story
@onready var _buttons: Control = %Buttons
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
	_notes.pressed.connect(_show_notes.bind(true))
	_story.pressed.connect(story_requested.emit)
	_reader.closed.connect(_show_notes.bind(false))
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
	UiStyle.add_sounds(self)
	set_touch(false)
	get_viewport().size_changed.connect(_fit)
	_fit()


func bind(player: Player) -> void:
	_player = player


func open(mode: Mode, subtitle := "") -> void:
	_mode = mode
	_shade.color = SHADES[mode]
	_title.text = tr(TITLES[mode])
	_title.modulate = UiStyle.DANGER if mode == Mode.DEAD else Color.WHITE
	_subtitle.text = subtitle
	_subtitle.visible = not subtitle.is_empty()
	_continue.visible = mode != Mode.DEAD
	_save.visible = mode == Mode.PAUSED
	_save.text = "MENU_SAVE"
	_save.disabled = false
	(%Quit as Button).text = "MENU_QUIT_DEAD" if mode == Mode.DEAD else "MENU_QUIT"
	_load.visible = mode != Mode.START and SaveFile.exists()
	_state.visible = mode == Mode.PAUSED
	if _state.visible:
		_report.show_state(_player)
		_notes.visible = not _player.notes_read.is_empty()
		_notes.text = tr("MENU_NOTES") % _player.notes_read.size()
	_hint.text = "" if mode != Mode.DEAD else tr("DEATH_TOUCH" if _touch else "DEATH_KEYS")
	_hint.visible = mode == Mode.DEAD
	_show_saved_at()
	_chosen = SandboxSettings.active.duplicate() as SandboxSettings
	for property in _choice_buttons:
		_show_choice(property)
	_set_grace(GRACE_SECONDS if mode == Mode.DEAD else 0.0)
	show()
	_show_rules(false)
	_fit()


## What is on his mind, the newest first. Before open().
func show_story(story: Story) -> void:
	_mind.visible = story.chapter > 0
	var lines: Array[Condition.Line] = [Condition.Line.new(tr("OBJECTIVE_ALWAYS"))]
	var open_ones := story.get_open_objectives()
	open_ones.reverse()
	for objective in open_ones.slice(0, MOST_THOUGHTS_TOUCH if _touch else MOST_THOUGHTS):
		lines.append(Condition.Line.new(tr(objective.text)))
	_thoughts.show_lines(lines)


## False for a moment after death.
func is_ready_to_choose() -> bool:
	return _grace_left <= 0.0


func set_touch(enabled: bool) -> void:
	_touch = enabled
	_column.custom_minimum_size.x = COLUMN_TOUCH if enabled else COLUMN_PC
	_column.add_theme_constant_override(&"separation", 3 if enabled else 8)     # six buttons for fingers fill the height
	_sound.set_touch(enabled)
	_reader.set_touch(enabled)
	_controls.visible = not enabled
	_rules.custom_minimum_size.x = 540.0 if enabled else 380.0
	for property in _choice_buttons:
		(_choices.get_child(_choice_buttons[property].get_index() - 1) as Control).visible = not enabled
		_choice_buttons[property].custom_minimum_size.x = RULE_TOUCH if enabled else RULE_PC
		_show_choice(property)
	_fit()


## Tells the player whether saving worked.
func show_saved(worked: bool) -> void:
	_save.text = "MENU_SAVED" if worked else "MENU_SAVE_FAILED"
	_save.disabled = worked
	_load.visible = SaveFile.exists()
	_show_saved_at()
	_focus(_continue)


## True while the rules, the volumes or a note cover the buttons.
func is_in_panel() -> bool:
	return visible and not _page.visible


## Leaves whatever covers the buttons. False if nothing does.
func go_back() -> bool:
	if not is_in_panel():
		return false
	_show_rules(false)
	return true


func _process(delta: float) -> void:
	if visible and _grace_left > 0.0:
		_set_grace(_grace_left - delta)


func _set_grace(seconds: float) -> void:
	_grace_left = seconds
	_buttons.modulate.a = 1.0 if seconds <= 0.0 else 0.35
	_hint.modulate.a = 1.0 if seconds <= 0.0 else 0.0
	_buttons.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_ENABLED if seconds <= 0.0 else Control.MOUSE_BEHAVIOR_DISABLED
	_buttons.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_ENABLED if seconds <= 0.0 else Control.FOCUS_BEHAVIOR_DISABLED
	if seconds <= 0.0 and visible and _mode == Mode.DEAD:
		_focus_first()


func _show_saved_at() -> void:
	_saved.visible = _load.visible and not saved_at.is_empty()
	_saved.text = tr("MENU_SAVED_AT") % saved_at


func _show_sound(open_sound: bool) -> void:
	_sound.visible = open_sound
	_page.visible = not open_sound
	_side.visible = not open_sound
	_focus(_sound.get_first_button() if open_sound else %Sound as Button)


func _show_notes(open_notes: bool) -> void:
	_reader.visible = open_notes
	_page.visible = not open_notes
	_side.visible = not open_notes
	if open_notes:
		_reader.show_notes(_player.notes_read)
		Sounds.play_interface(&"paper")
		_focus(_reader.get_first_button())
	else:
		_focus(_notes)


func _show_rules(open_rules: bool) -> void:
	_sound.hide()
	_reader.hide()
	_rules.visible = open_rules
	_page.visible = not open_rules
	_side.visible = not open_rules
	_warning.visible = SaveFile.exists()
	if open_rules:
		_focus(%Start as Button)
	else:
		_focus_first()


func _next_choice(property: String) -> void:
	var values: Array = SandboxSettings.CHOICES[property].values()
	_chosen.set(property, values[(values.find(_chosen.get(property)) + 1) % values.size()])
	_show_choice(property)


func _show_choice(property: String) -> void:
	var levels: Dictionary = SandboxSettings.CHOICES[property]
	var level: Variant = levels.find_key(_chosen.get(property))
	var text := tr(level if level != null else "LEVEL_CUSTOM")
	_choice_buttons[property].text = "%s: %s" % [tr("SETTING_" + property.to_upper()), text] if _touch else text


func _focus_first() -> void:
	_focus(_continue if _continue.visible else _load if _load.visible else %NewGame as Button)


## Keyboard players can use arrows and Enter. On a phone the frame would only confuse.
func _focus(button: Button) -> void:
	if not _touch and button.is_visible_in_tree() and is_ready_to_choose():
		button.grab_focus()


func _fit() -> void:
	ScreenArea.apply(_safe)
	var column := maxf(_column.custom_minimum_size.x, _fit_title())
	var width := roundf(_safe.position.x + column + 2.0 * (%Margin as Control).get_theme_constant(&"margin_left"))
	_side.size = Vector2(width, get_viewport().get_visible_rect().size.y)


## The name of the game stands in letters as large as the column allows, one word to a line.
## Returns how wide the title is.
func _fit_title() -> float:
	var lines := tr(TITLES[_mode]).split(" ") if _mode == Mode.START else PackedStringArray([tr(TITLES[_mode])])
	_title.text = "\n".join(lines)
	var longest := 0.0
	for size: int in TITLE_SIZES if _mode == Mode.START else [TITLE_SIZES[-1]]:
		_title.add_theme_font_size_override(&"font_size", size)
		longest = 0.0
		for line in lines:
			longest = maxf(longest, _title.get_theme_font(&"font").get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x)
		if longest <= _column.custom_minimum_size.x:
			break
	return longest
