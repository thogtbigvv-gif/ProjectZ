class_name NeedsComponent
extends Node
## Food and water. Both run down slowly. Low values slow down stamina recovery, zero
## costs health, and a well-fed body heals a little by itself.

signal changed(satiety: float, hydration: float)

const MAXIMUM := 100.0
const TICK_SECONDS := 1.0
## Real minutes until a full stomach is empty.
const SATIETY_MINUTES := 40.0

@export var satiety_minutes := SATIETY_MINUTES
@export var hydration_minutes := 25.0
## Below this, stamina comes back more slowly.
@export var weak_below := 35.0
@export var weakest_regen := 0.35
## Above this for both, health comes back.
@export var heal_above := 60.0
@export var heal_per_minute := 6.0
@export var starving_damage_per_minute := 8.0
@export var parched_damage_per_minute := 16.0
@export var health: HealthComponent
@export var stamina: StaminaComponent

var satiety := MAXIMUM
var hydration := MAXIMUM
## Sandbox setting. 0 switches hunger and thirst off.
var rate := 1.0
## Set by the body's temperature: keeping warm uses up food, and a cold body does not heal.
var hunger_factor := 1.0
## Share of what he would like to eat that he allows himself, see LongNight.
var appetite := 1.0
var can_heal := true

var _tick_left := TICK_SECONDS
var _pending_damage := 0.0


func _physics_process(delta: float) -> void:
	_tick_left -= delta
	if _tick_left <= 0.0:
		_tick_left += TICK_SECONDS
		advance(TICK_SECONDS)


func advance(seconds: float) -> void:
	if health.is_dead:
		return
	var minutes := seconds / 60.0
	satiety = maxf(satiety - MAXIMUM / satiety_minutes * minutes * rate * hunger_factor * appetite, 0.0)
	hydration = maxf(hydration - MAXIMUM / hydration_minutes * minutes * rate, 0.0)
	if can_heal and satiety >= heal_above and hydration >= heal_above:
		health.heal(heal_per_minute * minutes)
	_pending_damage += (starving_damage_per_minute * float(satiety <= 0.0) + parched_damage_per_minute * float(hydration <= 0.0)) * minutes
	if _pending_damage >= 1.0:          # whole points, or the screen would flash all the time
		health.take_damage(floorf(_pending_damage))
		_pending_damage -= floorf(_pending_damage)
	_apply()


## How much water `seconds` cost.
func get_thirst(seconds: float) -> float:
	return MAXIMUM / hydration_minutes * seconds / 60.0 * rate


## `skill` is how well he knows how to dress a wound.
func consume(food: ConsumableProperties, skill := 1.0) -> void:
	satiety = clampf(satiety + food.satiety, 0.0, MAXIMUM)
	hydration = clampf(hydration + food.hydration, 0.0, MAXIMUM)
	health.heal(food.health * skill)
	_apply()


func set_values(new_satiety: float, new_hydration: float) -> void:
	satiety = clampf(new_satiety, 0.0, MAXIMUM)
	hydration = clampf(new_hydration, 0.0, MAXIMUM)
	_apply()


func _apply() -> void:
	stamina.set_regen_factor(&"needs", lerpf(weakest_regen, 1.0, clampf(minf(satiety, hydration) / weak_below, 0.0, 1.0)))
	changed.emit(satiety, hydration)
