class_name HomePower
extends Node
## The electricity of the house: batteries that the panels on the roof fill by day, and everything that
## lives on them: lamps, the radio, the fan and the live wire. Empty means dark, silent and harmless.
## Counted in hours that the lamps would burn. Child of Home.

## The batteries have run out, or there is enough in them again.
signal switched(has_come_back: bool)

const ID := &"power"
## What the batteries hold, by level of the upgrade.
const ROOM: Array[float] = [0.0, 30.0, 48.0, 60.0]
## What the panels give in an hour of bright sun.
const SUN: Array[float] = [0.0, 0.0, 4.0, 8.0]
## What can be put in, and how much there is in each of them.
const SPARES: Dictionary[StringName, float] = {&"battery": 10.0, &"car_battery": 30.0}
## What is taken: in an hour of light, in an hour of a night with the wire on, for one who touches it, for the radio.
const LAMPS := 1.0
const WIRE := 0.6
const STRIKE := 0.5
const RADIO := 1.0
## As much has to be there before everything goes on again.
const ENOUGH := 2.0
## Below this the sky is too dark for the panels.
const DIM := 0.3

var charge := 0.0
var is_on := false

var _level := 0

@onready var _home: Home = get_parent()


func _ready() -> void:
	_begin_to_count.call_deferred()             # the clock is there once everything else is


func _begin_to_count() -> void:
	var clock := GameClock.find(self) if is_inside_tree() else null
	if clock != null:
		clock.ticked.connect(_on_ticked)


func get_room() -> float:
	return ROOM[clampi(_level, 0, ROOM.size() - 1)]


## 0 to 1.
func get_share() -> float:
	return charge / get_room() if _level > 0 else 0.0


## New batteries are full, old ones keep what they have.
func set_level(level: int) -> void:
	var before := get_room()
	_level = level
	if level <= 0:
		charge = 0.0
	elif get_room() > before:
		charge = minf(charge + get_room() - before, get_room())
	is_on = charge > ENOUGH or is_on and charge > 0.0


## What the sun gives in an hour now.
func get_gain() -> float:
	var sun := SUN[clampi(_level, 0, SUN.size() - 1)]
	if sun <= 0.0:
		return 0.0
	var weather := Weather.find(self)
	var clear := clampf(weather.sight, 0.0, 1.0) if weather != null else 1.0
	return sun * clampf((Daylight.brightness_at(self) - DIM) / (1.0 - DIM), 0.0, 1.0) * clear * clear


## What is taken in an hour now.
func get_use() -> float:
	if not is_on:
		return 0.0
	var use := 0.0
	for lamp: HomeLamp in get_tree().get_nodes_in_group(&"home_lamps"):
		if lamp.is_electric and lamp.is_lit:
			use = LAMPS
	return use + (WIRE if _level >= 3 and Daylight.brightness_at(self) < HomeLamp.DARK_BELOW else 0.0)


## Takes something for one moment. False if there is no electricity.
func take(amount: float) -> bool:
	if not is_on:
		return false
	charge = maxf(charge - amount, 0.0)
	_judge()
	return true


## Which of the spares in `stores` fits in now without waste. Empty: none.
func find_spare(stores: Stores) -> StringName:
	for id in SPARES:
		if _level > 0 and charge + SPARES[id] <= get_room() and stores.count(id) > 0:
			return id
	return &""


func add_spare(id: StringName) -> void:
	charge = minf(charge + SPARES[id], get_room())
	_judge()


## How things stand, in one sentence.
func describe() -> String:
	if not is_on:
		return tr("POWER_EMPTY" if SUN[_level] > 0.0 else "POWER_EMPTY_NO_SUN")
	if get_gain() > 0.1 and charge < get_room() - 0.1:
		return tr("POWER_CHARGING")
	var use := get_use()
	return tr("POWER_LASTS") % maxi(roundi(charge / (use if use > 0.0 else LAMPS)), 1) if get_gain() <= 0.1 else tr("POWER_FULL")


func save_state() -> Dictionary:
	return {charge = snappedf(charge, 0.01), is_on = is_on}


## After Home has built everything again. Without a state the batteries are as good as new.
func load_state(state: Dictionary) -> void:
	charge = clampf(float(state.get("charge", get_room())), 0.0, get_room())
	is_on = charge > 0.0 and bool(state.get("is_on", true))
	_home.refresh_power()


func _on_ticked() -> void:
	if _level <= 0:
		return
	var hours := GameClock.TICK_MINUTES / 60.0
	charge = clampf(charge + (get_gain() - get_use()) * hours, 0.0, get_room())
	_judge()


func _judge() -> void:
	var has_enough := charge > (0.0 if is_on else ENOUGH) and _level > 0
	if has_enough == is_on:
		return
	is_on = has_enough
	_home.refresh_power()
	switched.emit(is_on)
