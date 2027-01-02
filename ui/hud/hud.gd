class_name Hud
extends CanvasLayer
## How the survivor is doing, the time, and what can be used.
## Reads components through signals and never changes game state. Quiet as long as all is
## well: see UiStyle.

const HINT_SECONDS := 14.0
## Body temperatures between which ice creeps over the picture.
const FROST_FROM := 35.5
const FROST_TO := 32.0
## Health between which red creeps in from its edges, and how strong it gets.
const HURT_FROM := 45.0
const HURT_TO := 8.0
const HURT_MOST := 0.7
const HIT_SECONDS := 0.7
## How much of that hunger and cold show, which hurt from inside.
const PANG := 0.35
## So many troubles are named at most. The last row says how many more there are.
## So many minutes of the game until the six parts of Readiness are counted again.
const READY_MINUTES := 5.0
const MOST_ALERTS := 4
const ALERT_SECONDS := 0.25
## A hunter closer than this means a fight.
const FIGHT_M := 3.0
## Daylight below this is worth a word.
const LIGHT_HOURS := 3.0

## Shown at the top. Set once by Main.
var clock: GameClock
var story: Story
var day_plan: DayPlan
## May be null.
var sister: Sister
## Functions that tell which part of the screen something else needs just now.
var covers: Array[Callable] = []

var _player: Player
var _shows_keys := false
var _hit := 0.0
var _ready_share := 0.0
var _ready_moment := -1
var _alert_left := 0.0

@onready var _safe: Control = $Safe
@onready var _bars: PanelContainer = %Bars
@onready var _health: StatBar = %Health
@onready var _stamina: StatBar = %Stamina
@onready var _needs: NeedGauges = %Needs
@onready var _frost: TextureRect = $Frost
@onready var _hurt: TextureRect = $Hurt
@onready var _weapon: Control = %Weapon
@onready var _weapon_name: Label = %WeaponName
@onready var _weapon_bar: StatBar = %WeaponBar
@onready var _alerts: Control = %Alerts
@onready var _alert_rows: Control = %Alerts/Rows
@onready var _time: PanelContainer = %Time
@onready var _now: Control = $Safe/Time/Rows/Now
@onready var _clock: Label = %Clock
@onready var _air: Label = %Air
@onready var _light: Label = %Light
@onready var _mind: Label = %Mind
@onready var _mind_row: Control = %MindRow
@onready var _plan: Label = %Plan
@onready var _plan_row: Control = %PlanRow
@onready var _winter: Label = %Winter
@onready var _winter_mark: Mark = %WinterMark
@onready var _winter_row: Control = %WinterRow
@onready var _day: DayLine = %Day
@onready var _prompt: InteractionPrompt = %Prompt
@onready var _hint: Control = %Hint


func _ready() -> void:
	for plate: PanelContainer in [_bars, _time]:
		plate.add_theme_stylebox_override(&"panel", plate.get_theme_stylebox(&"panel").duplicate() as StyleBox)
	for _i in MOST_ALERTS:
		_alert_rows.add_child(ReportLine.new())
	get_viewport().size_changed.connect(_fit)
	_fit()


func bind(player: Player) -> void:
	_player = player
	_hit = 0.0
	_health.reset(player.health.current / player.health.maximum)
	_stamina.reset(player.stamina.current / player.stamina.maximum)
	_needs.reset(player)
	player.health.changed.connect(_health.set_value)
	player.health.damaged.connect(func(_amount: float, source: Node2D) -> void: _hit = maxf(_hit, 1.0 if source != null else PANG))
	player.stamina.changed.connect(_stamina.set_value)
	player.stamina.refused.connect(_stamina.blink)
	player.inventory.equipment_changed.connect(func(slot: ItemDefinition.Slot) -> void:
		if slot == ItemDefinition.Slot.HAND:
			_show_weapon(player.inventory.get_equipped(slot)))
	_show_weapon(player.inventory.get_equipped(ItemDefinition.Slot.HAND))
	_prompt.bind(player.interaction)
	player.interactor.focus_changed.connect(_prompt.set_target)


func set_touch(enabled: bool) -> void:
	_prompt.set_touch(enabled)
	_shows_keys = not enabled
	_hint.visible = _shows_keys
	if not enabled:
		var tween := create_tween()
		tween.tween_interval(HINT_SECONDS)
		tween.tween_property(_hint, "modulate:a", 0.0, 1.0)


func _show_weapon(stack: ItemStack) -> void:
	_weapon.visible = stack != null
	if stack == null:
		return
	_weapon_name.text = tr(stack.item.name_key)
	_weapon_bar.level = Condition.of_item(stack)
	_weapon_bar.reset(stack.get_condition())


## Leaves only the edges of the picture, for a screen that shows the rest itself.
func set_covered(is_covered: bool) -> void:
	_safe.visible = not is_covered


## While the hands are busy with something else, nothing in the world is offered.
func hold_prompt(is_held_back: bool) -> void:
	_prompt.is_held_back = is_held_back
	_hint.visible = _shows_keys and not is_held_back      # what one cannot use now is only in the way
	_prompt.refresh()


func _process(delta: float) -> void:
	_hit = maxf(_hit - delta / HIT_SECONDS, 0.0)
	_alert_left -= delta
	refresh()


## Also needed once when a game is loaded into the pause menu, where nothing is processed.
func refresh() -> void:
	if not is_instance_valid(_player):
		return
	_show_time()
	_show_levels()
	_show_edges()
	_prompt.refresh()
	if _alert_left <= 0.0:
		_alert_left = ALERT_SECONDS
		_prompt.is_fighting = Shelter.get_threat(_player, FIGHT_M) == Shelter.Threat.HUNTED
		_show_alerts()
		_show_mind()
		_show_winter()
	for block: Control in [_health, _stamina, _needs, _weapon, _alerts, _now, _day, _light, _winter_row, _mind_row, _plan_row]:        # transparent, so that the rest stays in its place
		block.modulate.a = 0.0 if _is_covered(block) else 1.0
	_cut(_bars, [_health, _stamina, _needs])
	_cut(_time, [_now, _day, _light, _winter_row, _mind_row, _plan_row])


## A plate is only as high as what it still shows, and gone without anything to show.
func _cut(plate: PanelContainer, rows: Array[Control]) -> void:
	var box := plate.get_theme_stylebox(&"panel") as SoftBox
	var whole := plate.get_global_rect()
	var above := INF
	var below := INF
	for row in rows:
		if row.visible and row.modulate.a > 0.0:
			above = minf(above, row.get_global_rect().position.y - whole.position.y - box.content_margin_top)
			below = minf(below, whole.end.y - box.content_margin_bottom - row.get_global_rect().end.y)
	plate.self_modulate.a = 1.0 if above != INF else 0.0
	var cut := Vector2(above, below).max(Vector2.ZERO) if above != INF else Vector2.ZERO
	if cut.distance_to(box.cut) > 0.5:
		box.cut = cut


## The last thing that came to his mind, and the next one of what he wants to do today, as long as
## nothing else is more important.
func _show_mind() -> void:
	var open := story.get_open_objectives() if story != null else [] as Array[StoryBook.Objective]
	_mind_row.visible = not open.is_empty() and not _prompt.is_fighting
	if _mind_row.visible:
		_mind.text = tr(open[-1].text)
	var next := day_plan.get_next() if day_plan != null else null
	_plan_row.visible = next != null and not _prompt.is_fighting
	if _plan_row.visible:
		_plan.text = next.get_line()


## How many days there are, and how far he has got.
func _show_winter() -> void:
	var season := Season.find(self)
	_winter_row.visible = season != null and not season.is_paused and season.phase != Season.Phase.THAW and not _prompt.is_fighting
	if not _winter_row.visible:
		return
	var moment := floori(clock.minutes / READY_MINUTES)
	if moment != _ready_moment:                  # it takes counting every cupboard
		_ready_moment = moment
		_ready_share = Readiness.get_total(Readiness.get_parts(self))
	var share := roundi(_ready_share * 100.0)
	_winter.text = "%s · %s" % [Readiness.get_countdown(season), tr("WINTER_LASTS" if season.is_shut_in() else "WINTER_READY") % share] \
			if season.phase != Season.Phase.FREEZE else Readiness.get_countdown(season)
	var level := Condition.Level.FINE if _ready_share >= Readiness.GOOD_FROM else Condition.Level.WARN if _ready_share >= Readiness.FAIR_FROM else Condition.Level.DANGER
	_winter.modulate = UiStyle.COLD if season.phase == Season.Phase.FREEZE else UiStyle.DIM if level == Condition.Level.FINE else UiStyle.color_of(level)
	_winter_mark.color = UiStyle.COLD


func _show_time() -> void:
	_clock.text = tr("HUD_TIME") % [clock.day, clock.get_time_text()]
	_air.text = tr("HUD_AIR") % roundi(_player.body_temperature.air)
	_air.modulate = UiStyle.COLD if _player.body_temperature.deficit > 0.0 else UiStyle.DIM
	var daylight := get_tree().get_first_node_in_group(&"daylight") as Daylight
	_day.visible = daylight != null
	if _day.visible:
		_day.show_time(clock.hour, daylight.dawn, daylight.dusk)
	_light.visible = daylight != null and (not daylight.is_day() or daylight.get_hours_left() < LIGHT_HOURS)
	if _light.visible:
		var line := Condition.get_daylight_line(_player)
		_light.text = line.text
		_light.modulate = UiStyle.color_of(line.level) if line.level != Condition.Level.FINE else UiStyle.DIM


func _show_levels() -> void:
	_health.level = Condition.of_health(_player)
	_stamina.level = Condition.of_stamina(_player)
	_stamina.limit = _player.stamina.limit
	_needs.show_state(_player)


## Ice for the cold, red for wounds. A blow shows for a moment, and never covers the middle.
func _show_edges() -> void:
	_frost.modulate.a = clampf(inverse_lerp(FROST_FROM, FROST_TO, _player.body_temperature.value), 0.0, 1.0)
	_frost.visible = _frost.modulate.a > 0.0
	var wounded := clampf(inverse_lerp(HURT_FROM, HURT_TO, _player.health.current), 0.0, 1.0) * HURT_MOST
	_hurt.modulate.a = maxf(wounded, _hit)
	_hurt.visible = _hurt.modulate.a > 0.0


func _show_alerts() -> void:
	var lines := Condition.get_alerts(_player)
	var about_her := SisterReport.get_alert(sister) if is_instance_valid(sister) else null
	if about_her != null:                    # second to nothing but a hunter
		lines.insert(1 if not lines.is_empty() and lines[0].level == Condition.Level.DANGER else 0, about_her)
	_alerts.visible = not lines.is_empty() and _player.is_alive()
	for i in MOST_ALERTS:
		var row := _alert_rows.get_child(i) as ReportLine
		row.visible = i < lines.size()
		if row.visible:
			if i == MOST_ALERTS - 1 and lines.size() > MOST_ALERTS:
				lines[i].aside = "+%d" % (lines.size() - MOST_ALERTS)
			row.show_line(lines[i], ReportLine.ONE_ROW)


## On a phone a panel may need the place where words stand. Half a word helps nobody.
func _is_covered(block: Control) -> bool:
	return covers.any(func(get_area: Callable) -> bool: return (get_area.call() as Rect2).intersects(block.get_global_rect()))


func _fit() -> void:
	ScreenArea.apply(_safe)
