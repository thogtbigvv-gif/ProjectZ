class_name SleepComponent
extends Node
## Sleeping, waiting and reading. The clock runs fast, and everything goes on meanwhile: fires burn
## down, rooms cool, the body needs food, water and warmth. Danger is not skipped either:
## see Shelter.get_risk(). A sleeper wakes up when something is wrong.

signal started(is_asleep: bool)
## `reason` is a translation key, or empty if the survivor got up by choice.
signal ended(reason: String)

enum Mode { NONE, SLEEP, WAIT, READ }

## Game minutes per second.
const SLEEP_SPEED := 40.0
const WAIT_SPEED := 20.0
## Nobody reads by less than daylight, unless a lamp or a fire is this near, in metres.
const LAMP_REACHES_M := 6.5
const FIRE_REACHES_M := 3.5
const LONGEST_HOURS := 10.0
## Food and water needed, compared to running around.
const NEEDS_ASLEEP := 0.5
const NEEDS_WAITING := 0.8
## Nobody falls asleep above this.
const NOT_TIRED_ABOVE := 75.0
## Hunger and thirst wake people up before they do harm.
const WAKE_BELOW := 8.0
const WAKES_THE_SLEEPER_M := 12.0
## Between evening and morning one can wait for daylight.
const MORNING_HOUR := 8.0
const EVENING_HOUR := 17.0

var mode := Mode.NONE
var spot: RestSpot
## What he reads, in mode READ.
var book: ItemDefinition
var rng := RandomNumberGenerator.new()

var _minutes_left := 0.0
var _minutes_passed := 0.0
var _until_look := 0.0
var _stage_before := BodyTemperatureComponent.Stage.WARM
var _needs_before := Vector2.ZERO

@onready var _player: Player = get_parent()


func _physics_process(delta: float) -> void:
	if mode == Mode.NONE:
		return
	var is_asleep := mode == Mode.SLEEP
	var clock := GameClock.find(self)
	var minutes := minf((SLEEP_SPEED if is_asleep else WAIT_SPEED) * delta, _minutes_left)
	_minutes_left -= minutes
	_minutes_passed += minutes
	clock.advance(minutes)
	var seconds := minutes / clock.get_speed()
	_player.needs.advance(seconds * (NEEDS_ASLEEP if is_asleep else NEEDS_WAITING))
	_player.body_temperature.advance(seconds)
	if is_asleep:
		_player.rest.sleep(minutes, spot.get_recovery())
	if mode == Mode.READ and _player.deeds.read(book, minutes * get_reading_pace()) > 0:
		wake()                                   # a chapter is enough to think about
		return
	_until_look -= minutes
	if _until_look <= 0.0 and mode != Mode.NONE:
		_until_look += 10.0
		_look_out(10.0)
	if mode != Mode.NONE:
		_check_the_body(is_asleep)


func is_active() -> bool:
	return mode != Mode.NONE


## Hours of sleep in `at` until fully rested.
func get_hours(at: RestSpot) -> float:
	return minf((RestComponent.MAXIMUM - _player.rest.value) / RestComponent.MAXIMUM * _player.rest.hours_asleep / maxf(at.get_recovery(), 0.01), LONGEST_HOURS)


func is_night() -> bool:
	var hour := GameClock.find(self).hour
	return hour >= EVENING_HOUR or hour < MORNING_HOUR


func get_minutes_until_morning() -> float:
	return fposmod(MORNING_HOUR - GameClock.find(self).hour, 24.0) * 60.0


## Translation key of what speaks against resting at all, or empty.
func get_problem(shelter: Shelter) -> String:
	if shelter.is_hunted:
		return "REST_HUNTED"
	if shelter.has_company:
		return "REST_NOT_ALONE"
	if _player.body_temperature.stage >= BodyTemperatureComponent.Stage.FREEZING:
		return "REST_FREEZING"
	return ""


## The same for falling asleep.
func get_sleep_problem(shelter: Shelter) -> String:
	var problem := get_problem(shelter)
	if not problem.is_empty():
		return problem
	if shelter.building == null:
		return "REST_OUTSIDE"
	if not shelter.is_enclosed:
		return "REST_OPEN"
	if minf(_player.needs.satiety, _player.needs.hydration) < WAKE_BELOW and _player.needs.rate > 0.0:
		return "REST_NEEDS"
	if _player.rest.value > NOT_TIRED_ABOVE:
		return "REST_NOT_TIRED"
	return ""


## What may go wrong within `hours`, as translation keys.
func get_warnings(at: RestSpot, shelter: Shelter, hours: float) -> Array[String]:
	var warnings: Array[String] = []
	if shelter.broken_windows > 0:
		warnings.append("REST_WARN_WINDOW")
	if _player.body_temperature.get_deficit_with(at.bedding + at.extra_bedding) > 0.0:
		warnings.append("REST_WARN_COLD")
	var sister := Sister.find(_player)
	if sister != null and sister.home != null and not sister.needs.is_paused and not sister.home.is_inside(_player.global_position):
		warnings.append("REST_WARN_SISTER")
	var fire := HeatSource.find_burning(_player, 8.0)
	if fire != null and fire.get_minutes_left() < hours * 60.0:
		warnings.append("REST_WARN_FIRE")
	var seconds := hours * 60.0 / GameClock.find(self).get_speed() * NEEDS_ASLEEP
	if _player.needs.hydration - _player.needs.get_thirst(seconds) < WAKE_BELOW:
		warnings.append("REST_WARN_THIRST")
	return warnings


func fall_asleep(at: RestSpot) -> bool:
	if at.quality <= 0.0 or not get_sleep_problem(Shelter.around(_player)).is_empty():
		return false
	return _start(Mode.SLEEP, at, get_hours(at) * 60.0)


func wait(at: RestSpot, minutes: float) -> bool:
	if not get_problem(Shelter.around(_player)).is_empty():
		return false
	return _start(Mode.WAIT, at, minutes)


## Goes on with `what` until the chapter is finished. Without a place to sit he sits down where he is.
func read(what: ItemDefinition, at: RestSpot = null) -> bool:
	if not get_reading_problem(what).is_empty():
		return false
	var before := book
	book = what                                  # whoever hears that it begins wants to know what
	if not _start(Mode.READ, at, INF):
		book = before
		return false
	Sounds.play(&"paper", _player.global_position, _player)
	return true


## The book in reach that he would go on with: the one he has begun last, or else any that he does not
## know yet. Null if there is none.
func find_book() -> ItemDefinition:
	var stores := Stores.around(_player)
	var found: ItemDefinition = null
	for one in LessonProperties.get_all():
		if one.id in _player.deeds.lessons or stores.count(one.id) <= 0:
			continue
		if one == book:
			return one
		if found == null or _player.deeds.get_progress(one) > _player.deeds.get_progress(found):
			found = one
	return found


## Translation key of what speaks against reading `what` here and now, or empty.
func get_reading_problem(what: ItemDefinition) -> String:
	if what.id in _player.deeds.lessons:
		return "NOTICE_KNOWN"
	var problem := get_problem(Shelter.around(_player))
	if problem.is_empty() and not _has_light():
		return "READ_TOO_DARK"
	return problem


## Minutes of a book in a minute of the day. One reads faster by a good lamp.
func get_reading_pace() -> float:
	var home := Home.find(self)
	return 1.0 + (home.get_value(&"reading") if home != null and home.is_inside(_player.global_position) else 0.0)


## Minutes of the day until the chapter of `what` that he is in is finished.
func get_minutes_to_read(what: ItemDefinition) -> float:
	return _player.deeds.get_minutes_left(what) / get_reading_pace()


func _has_light() -> bool:
	if Daylight.brightness_at(_player) >= HomeLamp.DARK_BELOW or (_player.get_node(^"HeldLight") as HeldLight).is_lit:
		return true
	for lamp: HomeLamp in get_tree().get_nodes_in_group(&"home_lamps"):
		if lamp.is_lit and Iso.distance(lamp.global_position, _player.global_position) < LAMP_REACHES_M:
			return true
	return HeatSource.find_burning(_player, FIRE_REACHES_M) != null


func wake(reason := "") -> void:
	if mode == Mode.NONE:
		return
	mode = Mode.NONE
	_player.rest.is_asleep = false
	_player.body_temperature.bedding = 0.0
	_player.body_temperature.feel()
	for zombie: Zombie in get_tree().get_nodes_in_group(&"zombies"):
		zombie.pass_time(_minutes_passed / 60.0, _player.global_position)
	ended.emit(reason)


func _start(new_mode: Mode, at: RestSpot, minutes: float) -> bool:
	if mode != Mode.NONE or GameClock.find(self) == null or not (_player.lie_down(at, new_mode == Mode.SLEEP) if at != null else _player.sit_down()):
		return false
	mode = new_mode
	spot = at
	_minutes_left = minutes
	_minutes_passed = 0.0
	_until_look = 10.0
	_stage_before = _player.body_temperature.stage
	_needs_before = Vector2(_player.needs.satiety, _player.needs.hydration)
	_player.rest.is_asleep = mode == Mode.SLEEP
	_player.body_temperature.bedding = at.bedding + at.extra_bedding if at != null else 0.0
	started.emit(mode == Mode.SLEEP)
	return true


## Who is around may change at any time, so it is looked at again and again.
func _look_out(minutes: float) -> void:
	for zombie: Zombie in get_tree().get_nodes_in_group(&"zombies"):
		var distance := Iso.distance(zombie.global_position, _player.global_position)
		if distance < WAKES_THE_SLEEPER_M and (zombie.state_id in Zombie.HUNTING or zombie.perception.sees_target):
			wake("WOKE_DANGER")
			return
	var shelter := Shelter.around(_player)
	if rng.randf() >= 1.0 - pow(1.0 - shelter.get_risk(), minutes / 60.0):
		return
	var visitor := shelter.send_visitor(rng)
	if visitor != null:
		Sounds.play(&"zombie_groan", visitor.global_position, visitor, 0.0)
		wake("WOKE_NOISE")


func _check_the_body(is_asleep: bool) -> void:
	var needs := _player.needs
	if _player.body_temperature.stage > _stage_before and _player.body_temperature.stage >= BodyTemperatureComponent.Stage.COLD:
		wake("WOKE_COLD")
	elif needs.hydration < WAKE_BELOW and _needs_before.y >= WAKE_BELOW:
		wake("WOKE_THIRST")
	elif needs.satiety < WAKE_BELOW and _needs_before.x >= WAKE_BELOW:
		wake("WOKE_HUNGER")
	elif is_asleep and _player.rest.value >= RestComponent.MAXIMUM:
		wake("WOKE_RESTED")
	elif _minutes_left <= 0.0:
		wake("WOKE_RESTED" if is_asleep else "WOKE_WAITED")
