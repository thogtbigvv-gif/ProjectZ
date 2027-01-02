class_name Condition
extends RefCounted
## What shape the survivor is in, why, and what that leads to: in levels for bars and in words
## for the rest of the interface. Only reads. The rules themselves are in the components.

## In order of urgency.
enum Level { FINE, COLD, WARN, DANGER }

## Food or water below this is about to run out.
const ALMOST_GONE := 10.0
const HURT_BELOW := 60.0
## Share of what is missing from which the wind or an empty stomach is named as the reason.
const MAIN_CAUSE := 0.4
const FIRE_NEAR_M := 8.0
## The Mark of every trouble: the same as at the gauge that shows it.
const ICONS: Dictionary[String, StringName] = {"WOUNDED": &"health", "BREATHLESS": &"stamina", "THIRSTY": &"water", "PARCHED": &"water",
	"HUNGRY": &"food", "STARVING": &"food", "CHILLED": &"warmth", "COLD": &"warmth", "FREEZING": &"warmth", "DYING": &"warmth",
	"TIRED": &"rest", "WORN_OUT": &"rest", "LOADED": &"bag"}
## What passes by itself, or was chosen. Named after everything that wears the body down.
const PASSING: Array[String] = ["BREATHLESS", "LOADED"]


## One statement, translated.
class Line:
	var text: String
	var level: Level
	## A Mark in front of it, and a few characters at the right. Both may be empty.
	var icon: StringName
	var aside := ""
	## It tells what one gains, not how things are.
	var is_gain := false

	func _init(new_text: String, new_level := Level.FINE, new_icon := &"", new_aside := "") -> void:
		text = new_text
		level = new_level
		icon = new_icon
		aside = new_aside


# --- levels -----------------------------------------------------------------------------------

static func of_health(player: Player) -> Level:
	return Level.DANGER if player.is_limping() else Level.WARN if player.health.current < HURT_BELOW else Level.FINE


static func of_stamina(player: Player) -> Level:
	return Level.WARN if player.stamina.is_exhausted else Level.FINE


## `value` is how much food or water the body has left.
static func of_need(player: Player, value: float) -> Level:
	return Level.DANGER if value <= ALMOST_GONE else Level.WARN if value < player.needs.weak_below else Level.FINE


static func of_warmth(player: Player) -> Level:
	match player.body_temperature.stage:
		BodyTemperatureComponent.Stage.WARM:
			return Level.FINE
		BodyTemperatureComponent.Stage.CHILLED, BodyTemperatureComponent.Stage.COLD:
			return Level.COLD
	return Level.DANGER


## How worn a thing is. The same limits everywhere.
static func of_item(stack: ItemStack) -> Level:
	var condition := stack.get_condition()
	return Level.DANGER if condition < MeleeComponent.WORN_AT else Level.WARN if condition < 0.5 else Level.FINE


static func of_rest(player: Player) -> Level:
	return [Level.FINE, Level.WARN, Level.DANGER][player.rest.stage]


## Nobody is told about a zombie they could not hear.
static func get_threat(player: Player) -> Shelter.Threat:
	return Shelter.get_threat(player, SoundBank.get_event(&"zombie_growl").range_m)


# --- words ------------------------------------------------------------------------------------

## A word or two for everything that is wrong, the worst first.
static func get_alerts(player: Player) -> Array[Line]:
	var lines: Array[Line] = []
	match get_threat(player):
		Shelter.Threat.HUNTED:
			lines.append(Line.new(_tr("STATE_HUNTED"), Level.DANGER, &"eye"))
		Shelter.Threat.SEARCHED:
			lines.append(Line.new(_tr("STATE_SEARCHED"), Level.WARN, &"eye"))
	var passing: Array[Line] = []
	var troubles := _get_troubles(player)
	for key in troubles:
		(passing if key in PASSING else lines).append(Line.new(_tr("STATE_" + key), troubles[key], ICONS[key]))
	return _worst_first(lines) + passing


## Whole sentences: what is wrong and what it does, how cold it is here and why, how long the
## supplies and the daylight last.
static func get_report(player: Player) -> Array[Line]:
	var lines: Array[Line] = []
	var troubles := _get_troubles(player)
	for key in troubles:
		lines.append(Line.new("%s: %s" % [_tr("STATE_" + key), _tr("EFFECT_" + key)], troubles[key], ICONS[key]))
	lines = _worst_first(lines)
	if lines.is_empty():
		lines.append(Line.new(_tr("REPORT_WELL"), Level.FINE, &"check"))
	return lines + _get_situation(player)


## The same in as few lines as possible: all troubles by name in the first.
static func get_summary(player: Player) -> Array[Line]:
	var alerts := get_alerts(player)
	var first := Line.new(_tr("REPORT_WELL"), Level.FINE, &"check")
	if not alerts.is_empty():
		first = Line.new(", ".join(PackedStringArray(alerts.map(func(line: Line) -> String: return line.text))), alerts[0].level, alerts[0].icon)
	return [first] as Array[Line] + _get_situation(player)


static func _get_situation(player: Player) -> Array[Line]:
	var lines: Array[Line] = []
	if SandboxSettings.active.cold > 0.0:
		lines.append(get_warmth_line(player))
	var supplies := get_supplies_line(player)
	if supplies != null:
		lines.append(supplies)
	var light := get_daylight_line(player)
	if light != null:
		light.text = "%s   %s" % [_tr("REPORT_TIME") % GameClock.find(player).get_time_text(), light.text]
		lines.append(light)
	return lines


## How cold it is where the survivor stands, and whether their clothes are enough for it.
static func get_warmth_line(player: Player) -> Line:
	var body := player.body_temperature
	var here := _tr("REPORT_AIR") % roundi(body.air)
	if body.deficit <= 0.0:
		return Line.new("%s %s" % [here, _tr("REPORT_WARM_ENOUGH")], Level.FINE, &"warmth")
	return Line.new("%s %s" % [here, _tr(get_cause_of_cold(player)) % maxi(ceili(body.deficit), 1)], Level.COLD, &"warmth")


## What the survivor is losing warmth to, as a translation key.
static func get_cause_of_cold(player: Player) -> String:
	var body := player.body_temperature
	var needed := body.deficit * MAIN_CAUSE / SandboxSettings.active.cold
	if Air.wind_at(player) * body.wind_chill >= needed:
		return "REPORT_COLD_WIND"
	if body.hungry_chills * (1.0 - clampf(player.needs.satiety / player.needs.weak_below, 0.0, 1.0)) >= needed:
		return "REPORT_COLD_HUNGER"
	return "REPORT_COLD_CLOTHES"


## How long the food and drink will last, or null if hunger is switched off: what is in the bag,
## or at home everything there is, for both of them.
static func get_supplies_line(player: Player) -> Line:
	if player.needs.rate <= 0.0 or GameClock.find(player) == null:
		return null
	var home := Home.find(player)
	var is_home := home != null and home.is_inside(player.global_position)
	var hours := get_supply_hours(player, Stores.around(player) if is_home else null)
	if is_home:
		hours.x = Readiness.get_food_left(player, Stores.around(player)) * 24.0
	var level := Level.WARN if minf(hours.x, hours.y) < (24.0 if is_home else 12.0) else Level.FINE
	return Line.new(_tr("REPORT_SUPPLIES_HOME" if is_home else "REPORT_SUPPLIES") % [get_duration_text(hours.x), get_duration_text(hours.y)], level, &"food")


## Hours that the food (x) and the drink (y) in `stores`, or in the bag, will last him alone, as
## hungry as the cold makes one now.
static func get_supply_hours(player: Player, stores: Stores = null) -> Vector2:
	var sum := Vector2.ZERO
	for grid in stores.grids if stores != null else [player.inventory.grid] as Array[InventoryGrid]:
		for stack in grid.stacks:
			var food := stack.item.find(ConsumableProperties) as ConsumableProperties
			if food != null:
				sum += Vector2(food.satiety, food.hydration) * stack.count
	var needs := player.needs
	var minutes := sum.max(Vector2.ZERO) / NeedsComponent.MAXIMUM * Vector2(needs.satiety_minutes / (needs.hunger_factor * needs.appetite), needs.hydration_minutes) / needs.rate
	return minutes * GameClock.find(player).get_speed()        # real minutes x game minutes per second = game hours


## How a new day begins for the two of them: the cold outside, food and wood. For Notices.
static func get_morning_line(player: Player, home: Home) -> Line:
	var stores := home.get_stores()
	stores.grids.append(player.inventory.grid)
	var food := Readiness.get_food_left(player, stores) * 24.0
	var wood := home.get_stove().get_fuel_hours(stores)
	var text := _tr("NOTICE_MORNING") % [GameClock.find(player).day, roundi(Weather.find(player).outdoor_temperature), get_duration_text(food), get_duration_text(wood)]
	return Line.new(text, Level.WARN if minf(food, wood) < 24.0 else Level.FINE)


## When it gets dark or light, or null where there is no day.
static func get_daylight_line(player: Player) -> Line:
	var daylight := player.get_tree().get_first_node_in_group(&"daylight") as Daylight
	if daylight == null:
		return null
	var hours := daylight.get_hours_left()
	var is_late := daylight.is_day() and hours < Daylight.SOON_DARK_HOURS
	return Line.new(_tr("REPORT_DARK_IN" if daylight.is_day() else "REPORT_LIGHT_IN") % get_time_text(hours), Level.WARN if is_late else Level.FINE, &"sun" if daylight.is_day() else &"moon")


## The fire that warms this place, or null.
static func get_fire_line(player: Player) -> Line:
	var fire := HeatSource.find_burning(player, FIRE_NEAR_M)
	return Line.new(_tr("REPORT_FIRE") % get_time_text(fire.get_minutes_left() / 60.0)) if fire != null else null


## Translation key of what killed the survivor. `source` is who dealt the last blow, or null.
static func get_cause_of_death(player: Player, source: Node2D) -> String:
	if source != null:
		return "DEATH_BY_ZOMBIE"
	if player.body_temperature.stage == BodyTemperatureComponent.Stage.DYING:
		return "DEATH_BY_COLD"
	if player.needs.hydration <= 0.0:
		return "DEATH_BY_THIRST"
	return "DEATH_BY_HUNGER" if player.needs.satiety <= 0.0 else "DEATH_BY_WOUNDS"


static func get_time_text(hours: float) -> String:
	var minutes := maxi(roundi(hours * 60.0), 0)
	return "%d:%02d" % [minutes / 60, minutes % 60]


## "5 h" or "2.5 days".
static func get_duration_text(hours: float) -> String:
	return _tr("DURATION_HOURS") % roundi(hours) if hours < 24.0 else _tr("DURATION_DAYS") % (hours / 24.0)


# --- helpers ----------------------------------------------------------------------------------

## Everything that is wrong with the body: the end of its translation keys, and how bad it is.
static func _get_troubles(player: Player) -> Dictionary[String, Level]:
	var troubles: Dictionary[String, Level] = {}
	if of_health(player) == Level.DANGER:
		troubles["WOUNDED"] = Level.DANGER
	if player.stamina.is_exhausted:
		troubles["BREATHLESS"] = Level.WARN
	for need: Array in [["THIRSTY", "PARCHED", player.needs.hydration], ["HUNGRY", "STARVING", player.needs.satiety]]:
		var level := of_need(player, need[2])
		if level != Level.FINE:
			troubles[need[1] if need[2] <= 0.0 else need[0]] = level
	if player.body_temperature.stage != BodyTemperatureComponent.Stage.WARM:
		troubles[BodyTemperatureComponent.Stage.find_key(player.body_temperature.stage)] = of_warmth(player)
	if player.rest.stage != RestComponent.Stage.RESTED:
		troubles[RestComponent.Stage.find_key(player.rest.stage)] = of_rest(player)
	if player.inventory.get_load_ratio() > player.config.light_load:
		troubles["LOADED"] = Level.WARN
	return troubles


static func _worst_first(lines: Array[Line]) -> Array[Line]:
	var sorted: Array[Line] = []
	for level: Level in [Level.DANGER, Level.WARN, Level.COLD, Level.FINE]:
		sorted.append_array(lines.filter(func(line: Line) -> bool: return line.level == level))
	return sorted


static func _tr(key: String) -> String:
	return TranslationServer.translate(key)
