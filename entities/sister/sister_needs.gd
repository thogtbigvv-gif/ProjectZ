class_name SisterNeeds
extends Node
## What a child needs: food, warmth, sleep, joy, and not to be afraid. All of it from 0 to
## 100, all of it depending on what her brother does. Runs on the clock, so it also goes on
## while he sleeps; hunger and cold follow real time like his own (see NeedsComponent), so
## that short days do not double the food one has to find.

signal changed
## Something got worse or better: "hungry", "cold", "afraid", "sad", "tired", "ill", "weak".
signal trouble_changed(trouble: StringName, level: Condition.Level)
signal died

enum { FOOD, WARMTH, HEALTH, JOY, FEAR, ENERGY }

const MAXIMUM := 100.0
## A child eats half of what her brother needs.
const SATIETY_MINUTES := 85.0
## So many hours without him are an adventure, after so many more nothing is fun any more.
const FUN_ALONE_HOURS := 2.0
const NO_FUN_HOURS := 6.0
const LEAST_FUN := 0.15
## He may be gone for so long. After that it takes more than coming back to make up for it.
const LONG_HOURS := 5.0

## Real minutes until a full stomach is empty.
@export var satiety_minutes := SATIETY_MINUTES
## Her knitted dress and felt boots are enough down to this, in °C.
@export var comfortable_at := 12.0
## Warmth lost per real minute and degree below that, and regained per minute above it.
@export var chill_per_degree := 0.30
@export var warm_up := 7.0
## Blankets are worth this many degrees.
@export var bedding := 11.0
@export var starving_damage := 3.0
@export var freezing_damage := 3.0
@export var illness_damage := 1.5
@export var heal_per_minute := 1.6
@export var hours_awake := 17.0
@export var hours_asleep := 9.5

## What was added to her bed since.
var extra_bedding := 0.0
## How much there is about the house that a child likes to look at, see Home.get_value().
var homely := 0.0
## How well she can be nursed where she is, 1 = like anywhere.
var care := 1.0
## What full shelves and a warm room do for her mood, or empty ones. Set by SisterSenses.
var plenty := 0.0

var satiety := 78.0
var warmth := 90.0
var health := MAXIMUM
var joy := 55.0
var fear := 15.0
var energy := 85.0
## 0 = well, 100 = a high fever. Comes from freezing, goes with warmth and food.
var illness := 0.0
## How much she trusts that everything will be all right as long as he is there.
var bond := 40.0
## Sandbox settings. 0 switches hunger off.
var rate := 1.0
var is_asleep := false
var air := 15.0
## Where her fear settles as long as nothing changes. Set by SisterSenses.
var unease := 10.0
## Hours since her brother left the house, 0 while he is there.
var hours_alone := 0.0
## Everything stands still, as in tests about something else.
var is_paused := false

var _levels: Dictionary[StringName, Condition.Level] = {}


func _ready() -> void:
	var clock := GameClock.find(self)
	if clock != null:
		clock.ticked.connect(func() -> void: advance(GameClock.TICK_MINUTES, clock.get_speed()))


## `speed` is how many game minutes a real second has.
func advance(minutes: float, speed: float) -> void:
	if is_paused or health <= 0.0:
		return
	var real := minutes / speed / 60.0
	var hours := minutes / 60.0
	satiety = maxf(satiety - MAXIMUM / satiety_minutes * real * rate * (0.5 if is_asleep else 1.0), 0.0)
	_feel_the_cold(real)
	if is_asleep:
		energy = minf(energy + MAXIMUM / hours_asleep * hours * (0.6 if get_level(&"cold") != Condition.Level.FINE else 1.0), MAXIMUM)
	else:
		energy = maxf(energy - MAXIMUM / hours_awake * hours, 0.0)
	fear = move_toward(fear, unease, (30.0 if fear > unease else 60.0) * hours)
	_brood(hours)
	_heal(real)
	refresh()


func _feel_the_cold(real_minutes: float) -> void:
	var missing := (comfortable_at - air - (bedding + extra_bedding if is_asleep else 0.0)) * SandboxSettings.active.cold
	if missing > 0.0:
		warmth = maxf(warmth - missing * chill_per_degree * real_minutes, 0.0)
	else:
		warmth = minf(warmth + warm_up * minf(1.0 - missing * 0.05, 2.0) * real_minutes, MAXIMUM)
	if warmth < 25.0:
		illness = minf(illness + 3.0 * real_minutes, MAXIMUM)
	elif warmth > 50.0 and satiety > 30.0:
		illness = maxf(illness - 1.1 * care * real_minutes, 0.0)


## A child does not stay happy or sad for no reason: it slowly comes back to the middle, and
## everything that is wrong pulls it down.
func _brood(hours: float) -> void:
	var middle := 45.0 + bond * 0.12 + homely + plenty
	for value in [satiety, warmth, health]:
		middle -= maxf(40.0 - value, 0.0) * 0.5
	middle -= fear * 0.2 + minf(hours_alone, 10.0) * 2.0 + illness * 0.15
	joy = clampf(move_toward(joy, middle, 2.2 * hours), 0.0, MAXIMUM)


func _heal(real_minutes: float) -> void:
	var loss := starving_damage * float(satiety <= 0.0) + freezing_damage * float(warmth <= 0.0) + illness_damage * float(illness > 70.0)
	if loss > 0.0:
		hurt(loss * real_minutes)
	elif satiety > 35.0 and warmth > 35.0 and illness < 40.0:
		health = minf(health + heal_per_minute * real_minutes, MAXIMUM)


func hurt(amount: float) -> void:
	if health <= 0.0 or is_paused:
		return
	health = maxf(health - amount, 0.0)
	if health <= 0.0:
		died.emit()


func eat(food: ConsumableProperties) -> void:
	satiety = clampf(satiety + food.satiety + maxf(food.hydration, 0.0) * 0.25, 0.0, MAXIMUM)
	warmth = clampf(warmth + food.warmth, 0.0, MAXIMUM)
	if food.warmth > 0.0:
		illness = maxf(illness - food.warmth * 0.5, 0.0)
	refresh()


func cheer(amount: float) -> void:
	joy = clampf(joy + amount, 0.0, MAXIMUM)
	refresh()


func scare(amount: float) -> void:
	if not is_paused:
		fear = clampf(fear + amount, 0.0, MAXIMUM)
		refresh()


## How much of the fun there is in playing: less the longer she has nobody to show it to.
func get_zest() -> float:
	return lerpf(1.0, LEAST_FUN, clampf((hours_alone - FUN_ALONE_HOURS) / NO_FUN_HOURS, 0.0, 1.0))


## Her brother is back after `hours`. The longer it was, the happier she is about it, but only as long
## as it was not too long: whoever leaves her for a whole day finds a sad child who trusts him less.
func welcome(hours: float) -> void:
	var too_long := maxf(hours - LONG_HOURS, 0.0)
	cheer(maxf(minf(3.0 + hours * 2.0, 11.0) - too_long * 3.0, -4.0))
	trust(maxf(minf(hours * 0.5, 1.5) - too_long * 1.0, -4.0))
	fear = maxf(fear - 20.0, 0.0)


func trust(amount: float) -> void:
	bond = clampf(bond + amount, 0.0, MAXIMUM)


## Tells everybody whose trouble got worse or is over.
func refresh() -> void:
	for trouble: StringName in [&"hungry", &"cold", &"weak", &"ill", &"afraid", &"tired", &"sad"]:
		var level := get_level(trouble)
		if level != _levels.get(trouble, Condition.Level.FINE):
			_levels[trouble] = level
			trouble_changed.emit(trouble, level)
	changed.emit()


func get_level(trouble: StringName) -> Condition.Level:
	match trouble:
		&"hungry": return _grade(satiety, 38.0, 14.0)
		&"cold": return Condition.Level.DANGER if warmth < 18.0 else Condition.Level.COLD if warmth < 45.0 else Condition.Level.FINE
		&"weak": return _grade(health, 60.0, 30.0)
		&"ill": return _grade(MAXIMUM - illness, 75.0, 40.0)
		&"afraid": return _grade(MAXIMUM - fear, 55.0, 25.0)
		&"tired": return _grade(energy, 22.0, 6.0) if not is_asleep else Condition.Level.FINE
		&"sad": return _grade(joy, 32.0, 12.0)
	return Condition.Level.FINE


## Names of everything that is wrong, the most urgent first.
func get_troubles() -> Array[StringName]:
	var result: Array[StringName] = []
	for level: Condition.Level in [Condition.Level.DANGER, Condition.Level.WARN, Condition.Level.COLD]:
		for trouble: StringName in [&"weak", &"hungry", &"cold", &"ill", &"afraid", &"tired", &"sad"]:
			if get_level(trouble) == level:
				result.append(trouble)
	return result


func save_state() -> Dictionary:
	var state := {}
	for key: String in ["satiety", "warmth", "health", "joy", "fear", "energy", "illness", "bond", "hours_alone"]:
		state[key] = snappedf(get(key), 0.01)
	return state


func load_state(state: Dictionary) -> void:
	for key: String in ["satiety", "warmth", "health", "joy", "fear", "energy", "illness", "bond"]:
		set(key, clampf(state.get(key, get(key)), 1.0 if key == "health" else 0.0, MAXIMUM))
	hours_alone = maxf(state.get("hours_alone", 0.0), 0.0)
	refresh()


static func _grade(value: float, warn_below: float, danger_below: float) -> Condition.Level:
	return Condition.Level.DANGER if value < danger_below else Condition.Level.WARN if value < warn_below else Condition.Level.FINE
