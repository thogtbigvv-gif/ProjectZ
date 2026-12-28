class_name Hud
extends CanvasLayer
## Bars, interaction prompt, start-up hint and the pause / death message.
## Reads components through signals and never changes game state.

const HINT_SECONDS := 9.0
const WARMING := Color("c37c4a")
const COOLING := Color("c0cbd3")
## Body temperatures between which ice creeps over the picture.
const FROST_FROM := 35.5
const FROST_TO := 32.0

## Shown at the top. Set once by Main.
var clock: GameClock

var _touch := false
var _body: BodyTemperatureComponent
var _prompt_target: Interactable
var _prompt_text := ""

@onready var _safe: Control = $Safe
@onready var _health: StatBar = $Safe/Bars/Health
@onready var _stamina: StatBar = $Safe/Bars/Stamina
@onready var _satiety: StatBar = $Safe/Bars/Satiety
@onready var _hydration: StatBar = $Safe/Bars/Hydration
@onready var _warmth: StatBar = $Safe/Bars/Warmth
@onready var _rest: StatBar = $Safe/Bars/Rest
@onready var _frost: TextureRect = $Frost
@onready var _weapon: Control = $Safe/Weapon
@onready var _weapon_name: Label = $Safe/Weapon/Rows/Name
@onready var _weapon_bar: StatBar = $Safe/Weapon/Rows/Condition
@onready var _time: Label = $Safe/Time/Label
@onready var _prompt: PanelContainer = $Safe/Prompt
@onready var _prompt_label: Label = $Safe/Prompt/Label
@onready var _hint: PanelContainer = $Safe/Hint
@onready var _hurt: ColorRect = $Hurt
@onready var _message: Control = $Message
@onready var _title: Label = $Message/Box/Title
@onready var _subtitle: Label = $Message/Box/Subtitle


func _ready() -> void:
	_prompt.hide()
	_message.hide()
	get_viewport().size_changed.connect(_fit)
	_fit()


func bind(player: Player) -> void:
	_health.reset(player.health.current / player.health.maximum)
	_stamina.reset(player.stamina.current / player.stamina.maximum)
	_satiety.reset(player.needs.satiety / NeedsComponent.MAXIMUM)
	_hydration.reset(player.needs.hydration / NeedsComponent.MAXIMUM)
	_on_focus_changed(null)
	player.health.changed.connect(_health.set_value)
	player.health.damaged.connect(func(_amount: float, _source: Node2D) -> void: _flash())
	player.stamina.changed.connect(_stamina.set_value)
	player.stamina.refused.connect(_stamina.blink)
	player.needs.changed.connect(func(satiety: float, hydration: float) -> void:
		_satiety.reset(satiety / NeedsComponent.MAXIMUM)
		_hydration.reset(hydration / NeedsComponent.MAXIMUM))
	_rest.reset(player.rest.value / RestComponent.MAXIMUM)
	player.rest.changed.connect(func(value: float) -> void: _rest.reset(value / RestComponent.MAXIMUM))
	player.sleep.started.connect(func(_is_asleep: bool) -> void: _prompt.hide())
	player.sleep.ended.connect(func(_reason: String) -> void: _prompt.visible = _prompt_target != null)
	_body = player.body_temperature
	player.inventory.equipment_changed.connect(func(slot: ItemDefinition.Slot) -> void:
		if slot == ItemDefinition.Slot.HAND:
			_show_weapon(player.inventory.get_equipped(slot)))
	_show_weapon(player.inventory.get_equipped(ItemDefinition.Slot.HAND))
	player.interactor.focus_changed.connect(_on_focus_changed)


func set_touch(enabled: bool) -> void:
	_touch = enabled
	for label: Label in [_weapon_name, _prompt_label, _subtitle, _time]:
		label.add_theme_font_size_override(&"font_size", 16 if enabled else 8)
	_hint.visible = not enabled
	if not enabled:
		($Safe/Hint/Label as Label).text = tr("HINT_CONTROLS")
		var tween := create_tween()
		tween.tween_interval(HINT_SECONDS)
		tween.tween_property(_hint, "modulate:a", 0.0, 1.0)


func _show_weapon(stack: ItemStack) -> void:
	_weapon.visible = stack != null
	if stack == null:
		return
	_weapon_name.text = tr(stack.item.name_key)
	_weapon_bar.fill = ItemPainter.condition_color(stack.get_condition())
	_weapon_bar.reset(stack.get_condition())


func show_message(title_key: String, subtitle_key: String) -> void:
	_title.text = tr(title_key)
	_subtitle.text = tr(subtitle_key)
	_message.show()


## Leaves only the dark background, for a menu that needs the room.
func set_message_text_visible(is_shown: bool) -> void:
	_title.visible = is_shown
	_subtitle.visible = is_shown


func hide_message() -> void:
	_message.hide()


func is_message_visible() -> bool:
	return _message.visible


func _on_focus_changed(target: Interactable) -> void:
	_prompt_target = target
	_prompt.visible = target != null
	_prompt_text = ""


func _process(_delta: float) -> void:
	refresh()


## Also needed once when a game is loaded into the pause menu, where nothing is processed.
func refresh() -> void:
	_time.text = tr("HUD_TIME") % [clock.day, clock.get_time_text(), roundi(_body.air)] if is_instance_valid(_body) else ""
	_update_prompt()
	_update_warmth()


## The bar turns blue as soon as the body loses warmth, long before it does any harm.
func _update_warmth() -> void:
	if not is_instance_valid(_body):
		return
	_warmth.fill = COOLING if _body.deficit > 0.0 else WARMING
	_warmth.reset(_body.get_ratio())
	_frost.modulate.a = clampf(inverse_lerp(FROST_FROM, FROST_TO, _body.value), 0.0, 1.0)
	_frost.visible = _frost.modulate.a > 0.0


## A door's own text changes when it is used, so watch it while it is on show.
func _update_prompt() -> void:
	if not is_instance_valid(_prompt_target) or _prompt_target.get_prompt() == _prompt_text:
		return
	_prompt_text = _prompt_target.get_prompt()
	_prompt_label.text = _prompt_text if _touch else "[%s]  %s" % [_key_name(&"interact"), _prompt_text]


## The key as printed on this player's keyboard layout.
func _key_name(action: StringName) -> String:
	for event in InputMap.action_get_events(action):
		if event is InputEventKey:
			var physical := (event as InputEventKey).physical_keycode
			if DisplayServer.get_name() == "headless":
				return OS.get_keycode_string(physical)
			return OS.get_keycode_string(DisplayServer.keyboard_get_label_from_physical(physical))
	return "?"


func _flash() -> void:
	_hurt.color.a = 0.34
	create_tween().tween_property(_hurt, "color:a", 0.0, 0.45)


func _fit() -> void:
	ScreenArea.apply(_safe)
