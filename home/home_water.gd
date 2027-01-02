class_name HomeWater
extends Node
## Water that is kept in the house, in a barrel and later in a tank. Snow is poured in and melts by
## itself as long as the kitchen is warm enough; in a house that freezes it turns to ice again.
## Counted in bottles. Child of Home, see WaterBarrel for what one does with it.

const ID := &"water"
## The room it stands in, in the order of the blueprint.
const KITCHEN := 1
## What one carries in from the door at a time, in a pail.
const PAIL := 4.0
## In °C.
const MELTS_ABOVE := 3.0
const FREEZES_BELOW := -2.0
## Bottles an hour, and how much faster the copper tank is, which has warm bricks under it.
const MELTS := 1.5
const TANK := 2.0

var water := 0.0
## Snow and ice, as much as becomes of it.
var snow := 0.0

@onready var _home: Home = get_parent()


func _ready() -> void:
	_begin_to_count.call_deferred()             # the clock is there once everything else is


func _begin_to_count() -> void:
	var clock := GameClock.find(self) if is_inside_tree() else null
	if clock != null:
		clock.ticked.connect(_on_ticked)


func get_room() -> float:
	return _home.get_value(&"barrel")


func get_free() -> float:
	return maxf(get_room() - water - snow, 0.0)


## Whole bottles that can be drawn now.
func get_bottles() -> int:
	return floori(water + 0.001)


func add_snow(bottles: float) -> void:
	snow += minf(bottles, get_free())


## False if there is not so much in it.
func draw(bottles: float) -> bool:
	if water + 0.001 < bottles:
		return false
	water = maxf(water - bottles, 0.0)
	return true


## How much of the snow becomes water in an hour now. Below zero water freezes.
func get_pace() -> float:
	var stove := _home.get_stove()
	var is_kept_warm := _home.get_level(ID) >= 2 and stove != null and stove.is_burning
	var degrees := _home.building.get_climate().temperatures[KITCHEN]
	if degrees > MELTS_ABOVE or is_kept_warm:
		return MELTS * (TANK if _home.get_level(ID) >= 2 else 1.0)
	return -MELTS if degrees < FREEZES_BELOW else 0.0


func save_state() -> Dictionary:
	return {water = snappedf(water, 0.01), snow = snappedf(snow, 0.01)}


func load_state(state: Dictionary) -> void:
	water = clampf(float(state.get("water", 0.0)), 0.0, get_room())
	snow = clampf(float(state.get("snow", 0.0)), 0.0, get_room() - water)


func _on_ticked() -> void:
	if water + snow <= 0.0:
		return
	var change := clampf(get_pace() * GameClock.TICK_MINUTES / 60.0, -water, snow)
	water += change
	snow -= change
