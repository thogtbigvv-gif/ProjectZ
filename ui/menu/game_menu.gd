class_name GameMenu
extends CanvasLayer
## Title screen, pause and death: a list on the left, and beside it what one needs to know.
## Also the rules for a new game, and the settings. Only reports what was chosen; Main acts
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
	Mode.START: Color("0d0e1440"), Mode.PAUSED: Color("0d0e14b8"), Mode.DEAD: Color("1a0c0ec4")}
## At the start the name stands in the logo, and only what is below it is written.
const TITLES: Dictionary[Mode, String] = {Mode.START: "GAME_TAGLINE", Mode.PAUSED: "PAUSED_TITLE", Mode.DEAD: "DEATH_TITLE"}
const TITLE_SIZE := 32
const TAGLINE_PC := 8
const TAGLINE_TOUCH := 16
## Whoever dies is still hammering on the attack button. Nothing can be chosen for so long.
const GRACE_SECONDS := 1.0
## So many things on his mind are named at most.
const MOST_THOUGHTS := 4
const MOST_THOUGHTS_TOUCH := 2
## The card with his condition is no wider than one reads comfortably.
const CARD_PC := 420.0
const CARD_TOUCH := 560.0
## So long the question stands whether the last save is really to be loaded.
const SURE_SECONDS := 4.0
const DAWN := Color("b98a4a")

## Day and time of the saved game, for the button that loads it. Empty if nobody knows.
var saved_at: Array = []

var _touch := false
var _mode := Mode.START
var _player: Player
var _grace_left := 0.0
var _chosen := SandboxSettings.new()
var _choice_buttons: Dictionary[String, ChoiceButton] = {}
## Makes the line below the title, in whatever language it is now.
var _describe := Callable()
var _story_shown: Story
var _plan_shown: DayPlan
var _sure_left := 0.0

@onready var _safe: Control = $Safe
@onready var _shade: ColorRect = $Shade
@onready var _side: ColorRect = $Side
@onready var _dawn: Control = $Dawn
@onready var _ornament: Ornament = %Ornament
@onready var _version: Label = %Version
@onready var _page: Control = %Page
@onready var _card: Control = %Card
@onready var _column: Control = %Column
@onready var _logo: TextureRect = %Logo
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
@onready var _settings: SettingsPanel = %SettingsPanel
@onready var _help: Control = %Help
@onready var _show_help: Button = $Safe/Page/State/Card/Rows/Read/Buttons
@onready var _panels: Array[Control] = [_rules, _settings, _reader, _help]


func _ready() -> void:
	hide()
	_continue.pressed.connect(continued.emit)
	_save.pressed.connect(save_requested.emit)
	_load.pressed.connect(_on_load_pressed)
	%NewGame.pressed.connect(func() -> void: _show_panel(_rules, %Start as Button))
	%Quit.pressed.connect(quit_requested.emit)
	%Settings.pressed.connect(func() -> void: _show_panel(_settings, _settings.get_first_button()))
	_settings.closed.connect(_show_panel.bind(null, %Settings as Button))
	_show_help.pressed.connect(func() -> void: _show_panel(_help))
	for panel: Control in [_rules, _help]:
		(panel.get_node(^"Box/Head") as PanelHead).closed.connect(_show_panel.bind(null))
	($Safe/Rules/Box/Head as PanelHead).title = "MENU_NEW_GAME"
	($Safe/Help/Box/Head as PanelHead).title = "MENU_CONTROLS"
	_version.text = ProjectSettings.get_setting("application/config/version")
	_notes.pressed.connect(_show_notes)
	_story.pressed.connect(story_requested.emit)
	_reader.closed.connect(_show_panel.bind(null, _notes))
	%Start.pressed.connect(func() -> void: new_game_requested.emit(_chosen.with_new_seed()))
	for property: String in SandboxSettings.CHOICES:
		var label := Label.new()
		label.text = "SETTING_" + property.to_upper()
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_choices.add_child(label)
		var button := ChoiceButton.new()
		button.turned.connect(_change_choice.bind(property))
		_choices.add_child(button)
		_choice_buttons[property] = button
	UiStyle.add_sounds(self)
	set_touch(false)
	get_viewport().size_changed.connect(_fit)
	_column.minimum_size_changed.connect(_fit_logo)
	_fit()


func bind(player: Player) -> void:
	_player = player


## `describe` returns the line below the title.
func open(mode: Mode, describe: Callable) -> void:
	_mode = mode
	_shade.color = SHADES[mode]
	_describe = describe
	_dawn.visible = mode == Mode.START
	(_side.get_node(^"Fade") as Control).visible = mode == Mode.START
	(_side.get_node(^"Edge") as Control).visible = mode != Mode.START
	_version.visible = mode == Mode.START
	_ornament.visible = mode != Mode.PAUSED or not _touch       # six buttons need the height
	_ornament.color = DAWN if mode == Mode.START else Ornament.QUIET
	_logo.visible = mode == Mode.START
	_title.modulate = UiStyle.DANGER if mode == Mode.DEAD else UiStyle.DIM if mode == Mode.START else Color.WHITE
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER if mode == Mode.START else HORIZONTAL_ALIGNMENT_LEFT
	_continue.visible = mode != Mode.DEAD
	_save.visible = mode == Mode.PAUSED
	_save.text = "MENU_SAVE"
	_save.disabled = false
	(%Quit as Button).text = "MENU_QUIT" if mode == Mode.PAUSED else "MENU_QUIT_DEAD"
	_load.visible = mode != Mode.START and SaveFile.exists()
	_state.visible = mode == Mode.PAUSED
	_hint.visible = mode == Mode.DEAD
	_chosen = SandboxSettings.active.duplicate() as SandboxSettings
	_write()
	_lead(_get_first())
	_set_grace(GRACE_SECONDS if mode == Mode.DEAD else 0.0)
	show()
	_show_panel(null)
	_fit()


## Everything that is put together from words, once more when the language has changed.
func _write() -> void:
	_subtitle.text = _describe.call()
	_subtitle.visible = not _subtitle.text.is_empty()
	_hint.text = tr("DEATH_TOUCH" if _touch else "DEATH_KEYS")
	if _state.visible:
		_report.show_state(_player)
		_notes.visible = not _player.notes_read.is_empty()
		_notes.text = tr("MENU_NOTES") % _player.notes_read.size()
	if _story_shown != null:
		show_story(_story_shown, _plan_shown)
	for property in _choice_buttons:
		_show_choice(property)
	_ask_if_sure(false)


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and is_node_ready() and visible:
		_write()
		_fit()


## The one button that is most likely wanted looks like it.
func _lead(first: Button) -> void:
	for button: Button in _buttons.get_children():
		button.theme_type_variation = &"MainButton" if button == first else &"ListButton"


## What is on his mind, the newest first. Before open().
func show_story(story: Story, plan: DayPlan = null) -> void:
	_story_shown = story
	_plan_shown = plan
	_mind.visible = story.chapter > 0
	var lines: Array[Condition.Line] = [Condition.Line.new(tr("OBJECTIVE_ALWAYS"), Condition.Level.FINE, &"mind")]
	var open_ones := story.get_open_objectives()
	open_ones.reverse()
	for objective in open_ones.slice(0, MOST_THOUGHTS_TOUCH if _touch else MOST_THOUGHTS):
		lines.append(Condition.Line.new(tr(objective.text), Condition.Level.FINE, &"mind"))
	for entry in plan.entries if plan != null and not _touch else [] as Array[DayPlan.Entry]:
		lines.append(Condition.Line.new(entry.get_line(), Condition.Level.WARN if entry.is_urgent else Condition.Level.FINE, &"check" if entry.is_done else &"tool"))
	_thoughts.show_lines(lines)


## False for a moment after death.
func is_ready_to_choose() -> bool:
	return _grace_left <= 0.0


func set_touch(enabled: bool) -> void:
	_touch = enabled
	_column.custom_minimum_size.x = COLUMN_TOUCH if enabled else COLUMN_PC
	_column.add_theme_constant_override(&"separation", 2 if enabled else 8)     # six buttons for fingers fill the height
	_settings.set_touch(enabled)
	for panel: Control in [_rules, _help]:
		(panel.get_node(^"Box/Head") as PanelHead).set_touch(enabled)
	_show_help.visible = enabled
	_reader.set_touch(enabled)
	_controls.visible = not enabled
	_rules.custom_minimum_size.x = 540.0 if enabled else 340.0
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
	_ask_if_sure(false)
	_focus(_continue)


## True while the rules, the settings or a note cover the buttons.
func is_in_panel() -> bool:
	return visible and not _page.visible


## Leaves whatever covers the buttons. False if nothing does.
func go_back() -> bool:
	if not is_in_panel():
		return false
	_show_panel(null)
	return true


func _process(delta: float) -> void:
	if visible and _grace_left > 0.0:
		_set_grace(_grace_left - delta)
	if _sure_left > 0.0:
		_sure_left -= delta
		if _sure_left <= 0.0:
			_ask_if_sure(false)


func _set_grace(seconds: float) -> void:
	_grace_left = seconds
	_buttons.modulate.a = 1.0 if seconds <= 0.0 else 0.35
	_hint.modulate.a = 1.0 if seconds <= 0.0 else 0.0
	_buttons.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_ENABLED if seconds <= 0.0 else Control.MOUSE_BEHAVIOR_DISABLED
	_buttons.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_ENABLED if seconds <= 0.0 else Control.FOCUS_BEHAVIOR_DISABLED
	if seconds <= 0.0 and visible and _mode == Mode.DEAD:
		_focus(_get_first())


func _show_saved_at() -> void:
	_saved.visible = _load.visible and not saved_at.is_empty()
	_saved.text = tr("MENU_SAVED_AT") % _get_saved_at() if _saved.visible else ""


## Whoever is alive loses what has happened since, so the button asks once more.
func _on_load_pressed() -> void:
	if _mode == Mode.PAUSED and _sure_left <= 0.0:
		_ask_if_sure(true)
	else:
		load_requested.emit()


func _ask_if_sure(asks: bool) -> void:
	_sure_left = SURE_SECONDS if asks else 0.0
	_show_saved_at()
	_load.text = "MENU_LOAD_SURE" if asks else "MENU_LOAD"
	_load.self_modulate = UiStyle.WARN if asks else Color.WHITE
	_saved.modulate = UiStyle.WARN if asks else Color.WHITE
	if asks:
		_saved.show()
		_saved.text = tr("MENU_LOAD_LOSES") % _get_saved_at()
	if _touch and _mode == Mode.PAUSED:
		_subtitle.visible = not asks              # there is no height for one more line


func _get_saved_at() -> String:
	return (tr("HUD_TIME") % saved_at).replace("   ", " ")


func _show_notes() -> void:
	_reader.show_notes(_player.notes_read)
	Sounds.play_interface(&"paper")
	_show_panel(_reader, _reader.get_first_button())


## One of them instead of the buttons, or the buttons again.
func _show_panel(panel: Control, first: Button = null) -> void:
	for other in _panels:
		other.visible = other == panel
	_page.visible = panel == null
	_side.visible = panel == null
	_warning.visible = SaveFile.exists()
	_ask_if_sure(false)
	if first != null:
		_focus(first)
	elif panel == null:
		_focus(_get_first())


func _change_choice(by: int, property: String) -> void:
	var values: Array = SandboxSettings.CHOICES[property].values()
	_chosen.set(property, values[posmod(values.find(_chosen.get(property)) + by, values.size())])
	_show_choice(property)


func _show_choice(property: String) -> void:
	var levels: Dictionary = SandboxSettings.CHOICES[property]
	var level: Variant = levels.find_key(_chosen.get(property))
	var text := tr(level if level != null else "LEVEL_CUSTOM")
	_choice_buttons[property].show_choice("%s: %s" % [tr("SETTING_" + property.to_upper()), text] if _touch else text,
		levels.keys().find(level), levels.size())


func _get_first() -> Button:
	return _continue if _continue.visible else _load if _load.visible else %NewGame as Button


## Keyboard players can use arrows and Enter. On a phone the frame would only confuse.
func _focus(button: Button) -> void:
	if not _touch and button.is_visible_in_tree() and is_ready_to_choose():
		button.grab_focus()


func _fit() -> void:
	ScreenArea.apply(_safe)
	var column := maxf(_column.custom_minimum_size.x, _fit_title())
	var width := roundf(_safe.position.x + column + 2.0 * (%Margin as Control).get_theme_constant(&"margin_left"))
	_side.size = Vector2(width, get_viewport().get_visible_rect().size.y)
	var left := _safe.size.x - column - 6.0 * (%Margin as Control).get_theme_constant(&"margin_left")
	_card.custom_minimum_size.x = minf(left, CARD_TOUCH if _touch else CARD_PC)
	_fit_logo()


## The logo is as wide as the buttons, or as large as the height allows: a phone with a notch and a
## bar for gestures has less of it. Again whenever the rest of the column needs another height, which
## is known only after it has been laid out once.
func _fit_logo() -> void:
	if not _logo.visible:
		return
	var rest := _column.get_combined_minimum_size().y - _logo.custom_minimum_size.y
	var whole := roundf(_column.custom_minimum_size.x * _logo.texture.get_height() / _logo.texture.get_width())
	_logo.custom_minimum_size.y = clampf(floorf(_safe.size.y - rest), 0.0, whole)


## Returns how wide the title is.
func _fit_title() -> float:
	var tagline := TAGLINE_TOUCH if _touch else TAGLINE_PC
	var font_size := tagline if _mode == Mode.START else TITLE_SIZE
	_title.text = tr(TITLES[_mode])
	_title.add_theme_font_size_override(&"font_size", font_size)
	return _title.get_theme_font(&"font").get_string_size(_title.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
