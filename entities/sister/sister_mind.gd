class_name SisterMind
extends Node
## Decides what she does next. First what cannot wait - hiding, sleeping, eating, getting
## warm, or under the blankets if there is no fire - and otherwise what she feels like: every activity has a weight that depends on the
## time of day, her mood and her toys, less of what she did lately, and a good deal of chance.

signal began(activity: SisterActivity)
signal finished(activity: SisterActivity)

enum Phase { IDLE, GO, DO, HELD }

## Seconds between two looks at whether something more urgent has come up.
const THINK_SECONDS := 0.6
const AFRAID_ENOUGH_TO_HIDE := 72.0
const HUNGRY_ENOUGH := 42.0
const COLD_ENOUGH := 48.0
const BEDTIME := 21.0
const WAKE_UP_TIME := 7.0
## What she did lately counts this much less, and forgets it at this rate per hour.
const BORED := 0.12
const FORGET_PER_HOUR := 0.35

var phase := Phase.IDLE
var activity: SisterActivity
var spot: ActivitySpot
var minutes_left := 0.0
var rng := RandomNumberGenerator.new()
## What she eats, chosen when she sits down.
var meal: ItemDefinition

var _think_left := 0.0
var _interest: Dictionary[StringName, float] = {}
var _last_spot: ActivitySpot
## What she was in the middle of when her brother spoke to her, and how long it would have taken.
var _broken_off := &""
var _broken_minutes := 0.0
var _broken_spot: ActivitySpot

@onready var _sister: Sister = get_parent()


func _ready() -> void:
	rng.randomize()
	var clock := GameClock.find(self)
	if clock != null:
		clock.ticked.connect(_on_ticked)


func _physics_process(delta: float) -> void:
	if phase == Phase.HELD:
		return
	_think_left -= delta
	if _think_left <= 0.0:
		_think_left = THINK_SECONDS
		think()
		if phase == Phase.DO and activity.faces_him:
			_sister.turn_to_brother()
	if phase == Phase.GO and _sister.has_arrived():
		_arrive()


func think() -> void:
	var urgent := get_urgent()
	if not urgent.is_empty():
		if activity == null or (activity.id != urgent and not _is_as_good(urgent)):
			begin(urgent)
	elif phase == Phase.IDLE:
		begin(choose())


## What cannot wait, or empty.
func get_urgent() -> StringName:
	var needs := _sister.needs
	if needs.is_paused:
		return &""
	if needs.fear >= AFRAID_ENOUGH_TO_HIDE or (activity != null and activity.id == &"hide" and needs.fear > 50.0):
		return &"hide"
	if is_bedtime() and (needs.energy < 92.0 or needs.is_asleep) or needs.energy < 8.0:
		return &"sleep"
	if needs.satiety < HUNGRY_ENOUGH and _find_meal() != null:
		return &"eat"
	if needs.warmth < COLD_ENOUGH:
		return &"warm_up" if _sister.home.get_stove().is_burning else &"wrap_up"
	return &""


func is_bedtime() -> bool:
	var clock := GameClock.find(self)
	return clock != null and (clock.hour >= BEDTIME or clock.hour < WAKE_UP_TIME)


## Something she feels like doing.
func choose() -> StringName:
	var clock := GameClock.find(self)
	var hour := clock.hour if clock != null else 12.0
	var facts := Facts.of(self)
	var ids: Array[StringName] = []
	var weights := PackedFloat32Array()
	for id in SisterActivity.get_all():
		var it := SisterActivity.find(id)
		if it.weight <= 0.0 or hour < it.hours.x or hour >= it.hours.y or not Conditions.are_met(it.when, facts):
			continue
		var weight: float = it.weight * _interest.get(id, 1.0)
		if not it.likes.is_empty():
			weight *= 1.0 + 0.5 * _sister.count_gifts(it.likes)
		if it.joy > 0.0 and _sister.needs.joy < 25.0:
			weight *= 0.4                    # sad children do not play
		ids.append(id)
		weights.append(weight)
	return ids[rng.rand_weighted(weights)] if not ids.is_empty() else &"sit"


## Goes there and does it. `minutes` is how long, or 0 for as long as she likes.
func begin(id: StringName, minutes := 0.0) -> void:
	_begin_at(id, minutes, null)


func _begin_at(id: StringName, minutes: float, wanted: ActivitySpot) -> void:
	_end()
	_broken_off = &""
	activity = SisterActivity.find(id)
	minutes_left = minutes if minutes > 0.0 else rng.randf_range(activity.minutes.x, activity.minutes.y)
	spot = wanted if wanted != null else _find_spot()
	_last_spot = spot
	if id == &"eat":
		meal = _find_meal()
	phase = Phase.GO
	_sister.go_to(spot)


## Listens until release(). Whoever sits stays seated and looks up.
func hold() -> void:
	if phase == Phase.HELD or _sister.needs.is_asleep:
		return
	var doing := activity if phase == Phase.DO else null
	var minutes := minutes_left
	var at := spot
	_end()
	phase = Phase.HELD
	if doing == null:
		_sister.stand()
		return
	_broken_off = doing.id
	_broken_minutes = minutes
	_broken_spot = at
	if doing.is_seated():
		_sister.look_up()
	else:
		_sister.stand()


## Goes on with what she was doing, unless something else has come up.
func release() -> void:
	if phase != Phase.HELD:
		return
	phase = Phase.IDLE
	_think_left = rng.randf_range(0.8, 2.0) if get_urgent() != &"hide" else 0.0
	if not _broken_off.is_empty() and _broken_minutes > 2.0 and get_urgent() in [&"", _broken_off]:
		_begin_at(_broken_off, _broken_minutes, _broken_spot)
	_broken_off = &""


## Wakes up, stops playing.
func interrupt() -> void:
	_end()
	phase = Phase.IDLE
	_sister.stand()


func save_state() -> Dictionary:
	return {activity = String(activity.id) if activity != null else "", minutes = snappedf(minutes_left, 0.1), is_there = phase == Phase.DO,
		interest = _interest.duplicate(), spot = SaveFile.pack_point(spot.global_position) if spot != null else []}


func load_state(state: Dictionary) -> void:
	for id: String in state.get("interest", {}):
		_interest[StringName(id)] = clampf(state.interest[id], 0.0, 1.0)
	var id := StringName(state.get("activity", ""))
	if SisterActivity.find(id) == null:
		return
	begin(id, maxf(state.get("minutes", 0.0), 1.0))
	var at := SaveFile.unpack_point(state.get("spot"), spot.global_position if spot != null else Vector2.ZERO)
	for candidate in _get_spots(activity):
		if candidate.global_position.distance_to(at) < 1.0:
			spot = candidate
	if state.get("is_there", false):
		_sister.appear_at(spot)
		_arrive()
	else:
		_sister.go_to(spot)


func _arrive() -> void:
	phase = Phase.DO
	_sister.settle(spot, activity.pose)
	_sister.needs.is_asleep = activity.pose == &"sleep"
	began.emit(activity)


func _on_ticked() -> void:
	for id in _interest:
		_interest[id] = minf(_interest[id] + FORGET_PER_HOUR * GameClock.TICK_MINUTES / 60.0, 1.0)
	if phase != Phase.DO:
		return
	minutes_left -= GameClock.TICK_MINUTES
	if activity.joy != 0.0:
		_sister.needs.joy = clampf(_sister.needs.joy + activity.joy * (1.0 + 0.4 * _sister.count_gifts(activity.likes)) * GameClock.TICK_MINUTES / 60.0, 0.0, SisterNeeds.MAXIMUM)
	if activity.id == &"sleep" and is_bedtime() and _sister.needs.fear < AFRAID_ENOUGH_TO_HIDE:
		return
	if minutes_left <= 0.0:
		_end()
		phase = Phase.IDLE
		_think_left = 0.0


## Leaves whatever she is doing. Only what was not cut short has a result.
func _end() -> void:
	if activity == null:
		return
	var done := activity
	if phase == Phase.DO:
		_interest[done.id] = BORED
	var is_complete := phase == Phase.DO and minutes_left <= 0.0
	activity = null
	_sister.needs.is_asleep = false
	if is_complete:
		if done.id == &"eat":
			_eat()
		finished.emit(done)


## The food is gone when the plate is empty.
func _eat() -> void:
	var item := meal
	meal = null
	if item != null and _sister.home.get_stores().take(item.id):
		var food := item.find(ConsumableProperties) as ConsumableProperties
		_sister.needs.eat(food)
		if not food.leaves.is_empty():           # an empty bottle is worth keeping
			_sister.home.get_stores().put(ItemDatabase.make(food.leaves))
		_sister.ate.emit(item, false)


## She takes what does not need cooking and leaves the best for her brother.
func _find_meal() -> ItemDefinition:
	if _sister.home == null:
		return null
	var foods := _sister.home.get_stores().find_all(func(item: ItemDefinition) -> bool:
		var food := item.find(ConsumableProperties) as ConsumableProperties
		return food != null and item.category in [ItemDefinition.Category.FOOD, ItemDefinition.Category.DRINK] and food.satiety >= 5.0,
		func(item: ItemDefinition) -> float: return -absf((item.find(ConsumableProperties) as ConsumableProperties).satiety - 26.0))
	return foods[0].item if not foods.is_empty() else null


## Eating is as good as a meal; a nap is as good as sleep.
func _is_as_good(urgent: StringName) -> bool:
	return activity != null and ((urgent in [&"sleep", &"wrap_up"] and activity.pose == &"sleep") or (urgent != &"hide" and activity.id == &"eat"))


func _get_spots(it: SisterActivity) -> Array[ActivitySpot]:
	var result: Array[ActivitySpot] = []
	for id in it.spots:
		result.append_array(ActivitySpot.find_all(_sister.home.building, id))
	return result


## One of its places, not the same as last time if there is another. Hiding: the one that is
## furthest from whoever is in the house.
func _find_spot() -> ActivitySpot:
	var spots := _get_spots(activity)
	if activity.id == &"hide" and _sister.senses.has_intruder:
		var worst := _sister.home.get_intruders()[0].global_position if not _sister.home.get_intruders().is_empty() else _sister.global_position
		spots.sort_custom(func(a: ActivitySpot, b: ActivitySpot) -> bool: return a.global_position.distance_to(worst) > b.global_position.distance_to(worst))
		return spots[0]
	if spots.size() > 1:
		spots.erase(_last_spot)
	return spots[rng.randi() % spots.size()] if not spots.is_empty() else null
