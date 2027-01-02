class_name Season
extends Node
## The winter as a whole. For a week it is as it always is, then the great cold comes, and after
## three days nobody can be outside any more. It eases off after about another week.
##
## Only knows how cold, how windy and how deep it is and when. Weather takes its limits from here,
## and rooms, bodies, sight and sound follow the weather. What people do about it is not decided
## here, and so neither is when the door stays shut: see LongNight.

signal phase_changed(phase: Phase)

enum Phase { PREPARE, FREEZE, SHUT_IN, THAW }

const FOLDER := "res://data/season/"
const MINUTES_PER_DAY := GameClock.MINUTES_PER_DAY
## Days until nothing is left of it, once it thaws.
const THAW_DAYS := 2.0
## The snow stays longer than the cold.
const MELT_DAYS := 5.0
## A game from before there was a season: whoever is not beyond this day has the whole week.
const WHOLE_WEEK_UNTIL := 5
const GRACE_DAYS := 3
const STIFF := 0.45

@export var clock: GameClock
## The morning on which the front arrives.
@export var first_day := 8
## So long does the house have to hold once the door is shut.
@export var hold_days := 6.0

## Nothing ever changes, as in tests about something else.
var is_paused := false:
	set(value):
		is_paused = value
		_update()
var phase := Phase.PREPARE
var winter_day := 8
## Game minutes at which the door was shut, and at which it began to thaw.
var shut_at := 0.0
var thawed_at := 0.0

## What is true now, see SeasonStage.
var temperature := 0.0
var wind := 0.0
var snowfall := 0.0
var sight := 1.0
var noise_carry := 1.0
var bite := 1.0
var depth := 0.0
var tint := Color.WHITE

var _stages: Array[SeasonStage] = []


func _ready() -> void:
	add_to_group(&"season")
	for file in ResourceLoader.list_directory(FOLDER):
		_stages.append(load(FOLDER + file) as SeasonStage)
	_stages.sort_custom(func(a: SeasonStage, b: SeasonStage) -> bool: return a.at < b.at)
	clock.ticked.connect(_update)
	load_state({})


## The season of the running game, or null, as in small tests.
static func find(node: Node) -> Season:
	return node.get_tree().get_first_node_in_group(&"season") as Season


## Days since the great cold began; negative as long as it has not.
func get_days() -> float:
	return clock.minutes / MINUTES_PER_DAY + 1.0 - winter_day


## Whole days that are left to prepare, today included. 0 once it has begun.
func get_days_left() -> int:
	return maxi(winter_day - clock.day, 0) if phase == Phase.PREPARE else 0


## Days since the door was shut, or 0.
func get_days_held() -> float:
	return (clock.minutes - shut_at) / MINUTES_PER_DAY if phase == Phase.SHUT_IN else 0.0


func get_days_until_thaw() -> float:
	return maxf(hold_days - get_days_held(), 0.0) if phase == Phase.SHUT_IN else 0.0


## How bad it is, from 0, an ordinary winter, to 1.
func get_severity() -> float:
	return clampf(temperature / _get_worst(), 0.0, 1.0)


## What is left of the speed of those outside: they are not warm, and joints freeze.
static func get_pace(node: Node) -> float:
	var season := Season.find(node)
	return lerpf(1.0, STIFF, season.get_severity()) if season != null else 1.0


## Nobody goes outside any more.
func is_shut_in() -> bool:
	return phase == Phase.SHUT_IN


## It has begun and is not over.
func is_great_cold() -> bool:
	return phase == Phase.FREEZE or phase == Phase.SHUT_IN


## The door stays shut from now on.
func shut() -> void:
	shut_at = clock.minutes
	_enter(Phase.SHUT_IN)


func thaw() -> void:
	thawed_at = clock.minutes
	_enter(Phase.THAW)


## The mean temperature outside when it is at its worst, with the weather as it usually is.
func get_lowest() -> float:
	var weather := Weather.find(self)
	return (weather.mean_temperature if weather != null else 0.0) + _get_worst()


func _enter(new_phase: Phase) -> void:
	phase = new_phase
	_update()
	phase_changed.emit(phase)


func _update() -> void:
	if _stages.is_empty():
		return
	if not is_paused and phase == Phase.PREPARE and get_days() >= 0.0:
		phase = Phase.FREEZE
		_take(get_days())
		phase_changed.emit(phase)
		return
	match phase:
		_ when is_paused:
			_take(-INF)
		Phase.THAW:
			var over := (clock.minutes - thawed_at) / MINUTES_PER_DAY
			_take((thawed_at / MINUTES_PER_DAY) + 1.0 - winter_day)
			_ease(1.0 - smoothstep(0.0, THAW_DAYS, over), 1.0 - smoothstep(0.0, MELT_DAYS, over))
		_:
			_take(get_days())


## As it is so many days after the beginning.
func _take(days: float) -> void:
	var before := _stages[0]
	var after := _stages[-1]
	for stage in _stages:
		if stage.at <= days:
			before = stage
	for i in range(_stages.size() - 1, -1, -1):
		if _stages[i].at > days:
			after = _stages[i]
	var share := clampf(inverse_lerp(before.at, after.at, days), 0.0, 1.0) if after.at > before.at else 0.0
	temperature = lerpf(before.temperature, after.temperature, share)
	wind = lerpf(before.wind, after.wind, share)
	snowfall = lerpf(before.snowfall, after.snowfall, share)
	sight = lerpf(before.sight, after.sight, share)
	noise_carry = lerpf(before.noise_carry, after.noise_carry, share)
	bite = lerpf(before.bite, after.bite, share)
	depth = lerpf(before.depth, after.depth, share)
	tint = before.tint.lerp(after.tint, share)


## Only so much of it is left.
func _ease(left: float, snow_left: float) -> void:
	temperature *= left
	wind *= left
	snowfall *= left
	sight = lerpf(1.0, sight, left)
	noise_carry = lerpf(1.0, noise_carry, left)
	bite = lerpf(1.0, bite, left)
	depth *= snow_left
	tint = Color.WHITE.lerp(tint, left)


func _get_worst() -> float:
	return _stages.reduce(func(worst: float, stage: SeasonStage) -> float: return minf(worst, stage.temperature), -1.0)


func save_state() -> Dictionary:
	return {phase = phase, winter_day = winter_day, shut_at = snappedf(shut_at, 0.01), thawed_at = snappedf(thawed_at, 0.01)}


## An empty state is the start of a new game.
func load_state(state: Dictionary) -> void:
	phase = clampi(int(state.get("phase", Phase.PREPARE)), 0, Phase.size() - 1) as Phase
	winter_day = int(state.get("winter_day", first_day))
	shut_at = float(state.get("shut_at", 0.0))
	thawed_at = float(state.get("thawed_at", 0.0))
	_update()


## A game that was saved when winters were all the same: it gets its great cold, but not at once.
func begin_late() -> void:
	load_state({winter_day = first_day if clock.day <= WHOLE_WEEK_UNTIL else clock.day + GRACE_DAYS})
