class_name BodyTemperatureComponent
extends Node
## Warmth of the survivor's body. Compares what the air feels like - temperature, wind, a
## fire close by, exertion - with what the clothes can hold off.
##
## Being cold first costs stamina, then speed, and in the end health. It runs in real
## time like hunger: what counts is how long the player stays out, however short the days.

signal changed(value: float)
signal stage_changed(stage: Stage)

enum Stage { WARM, CHILLED, COLD, FREEZING, DYING }

const NORMAL := 37.0
const TICK_SECONDS := 0.5
## Body temperature at which each stage begins.
const STAGE_BELOW: Dictionary[Stage, float] = {Stage.CHILLED: 36.0, Stage.COLD: 35.0, Stage.FREEZING: 33.0, Stage.DYING: 31.0}
const LOWEST := 25.0

@export var health: HealthComponent
@export var stamina: StaminaComponent
@export var needs: NeedsComponent
@export var inventory: InventoryComponent

@export_group("Comfort (°C)")
## What a resting survivor stands without any winter clothes.
@export var comfortable_at := 8.0
@export var wind_chill := 12.0
@export var walking_warms := 3.0
@export var running_warms := 10.0
## An empty stomach burns nothing: this many degrees more are missing.
@export var hungry_chills := 4.0
@export_group("Speed")
## Degrees of body temperature lost in the long run per degree that is missing.
@export var loss_per_degree := 0.25
@export var minutes_to_cool := 12.0
@export var minutes_to_warm := 2.5
@export_group("Effects")
@export_range(0, 1) var weakest_regen := 0.3
@export_range(0, 1) var slowest := 0.7
@export var damage_per_minute := 10.0
## How much faster food is used up while freezing.
@export var extra_hunger := 0.6

var value := NORMAL
var stage := Stage.WARM
## Degrees missing at the moment. Above 0 the body is losing warmth.
var deficit := 0.0
## Temperature of the air around the survivor, and what it feels like before clothes.
var air := Air.MILD
var felt := Air.MILD
## Degrees that blankets are worth while lying in bed.
var bedding := 0.0

var _tick_left := TICK_SECONDS
var _pending_damage := 0.0

@onready var _body: Player = get_parent()


func _physics_process(delta: float) -> void:
	_tick_left -= delta
	if _tick_left <= 0.0:
		_tick_left += TICK_SECONDS
		advance(TICK_SECONDS)


func advance(seconds: float) -> void:
	if health.is_dead:
		return
	feel()
	var minutes := seconds / 60.0
	var target := maxf(NORMAL - maxf(deficit, 0.0) * loss_per_degree, LOWEST)
	var time := minutes_to_cool if target < value else minutes_to_warm
	if target < value and District.building_at(_body) == null:
		var season := Season.find(self)
		if season != null:
			time /= season.bite
	value = lerpf(value, target, 1.0 - exp(-minutes / time))
	if stage == Stage.DYING:
		_pending_damage += damage_per_minute * minutes * remap(value, STAGE_BELOW[Stage.DYING], LOWEST, 1.0, 3.0)
		if _pending_damage >= 1.0:
			health.take_damage(floorf(_pending_damage))
			_pending_damage -= floorf(_pending_damage)
	_apply()


## Looks up what the place is like, without letting time pass.
func feel() -> void:
	felt = _measure()
	var hunger := 1.0 - clampf(needs.satiety / needs.weak_below, 0.0, 1.0)
	deficit = (comfortable_at + hungry_chills * hunger - inventory.get_insulation() - _body.skills.get_bonus(&"hardy") - bedding - felt) * SandboxSettings.active.cold


## What `deficit` would be with these blankets.
func get_deficit_with(new_bedding: float) -> float:
	return deficit + (bedding - new_bedding) * SandboxSettings.active.cold


func set_value(new_value: float) -> void:
	value = clampf(new_value, LOWEST, NORMAL)
	_apply()


## Hot food warms from inside. `percent` is of the whole bar, like the other effects of food.
func warm_by(percent: float) -> void:
	if percent > 0.0:
		set_value(value + percent / 100.0 * (NORMAL - STAGE_BELOW[Stage.DYING]))


## 0 = as cold as it gets before the end, 1 = warm. For the bar on the screen.
func get_ratio() -> float:
	return clampf(inverse_lerp(STAGE_BELOW[Stage.DYING], NORMAL, value), 0.0, 1.0)


func get_speed_factor() -> float:
	return lerpf(slowest, 1.0, clampf(inverse_lerp(STAGE_BELOW[Stage.DYING], 34.0, value), 0.0, 1.0))


func _measure() -> float:
	air = Air.temperature_at(_body)
	var result := air - Air.wind_at(_body) * wind_chill
	var speed := _body.ground_velocity.length()
	if speed > 0.5:
		result += running_warms if _body.is_running else walking_warms
	var here := District.building_at(_body)
	var radiance := 0.0
	for fire: HeatSource in get_tree().get_nodes_in_group(&"heat_sources"):
		if fire.is_burning and Iso.distance(fire.global_position, _body.global_position) < fire.type.reach_m and District.building_at(fire) == here:
			radiance = maxf(radiance, fire.get_radiance_at(_body.global_position))
	return result + radiance


func _apply() -> void:
	stamina.set_regen_factor(&"cold", lerpf(weakest_regen, 1.0, clampf(inverse_lerp(STAGE_BELOW[Stage.FREEZING], 36.5, value), 0.0, 1.0)))
	needs.hunger_factor = 1.0 + extra_hunger * clampf(deficit / 40.0, 0.0, 1.0)
	needs.can_heal = value >= STAGE_BELOW[Stage.COLD]
	changed.emit(value)
	var new_stage := Stage.WARM
	for candidate in STAGE_BELOW:
		if value < STAGE_BELOW[candidate]:
			new_stage = candidate
	if new_stage != stage:
		stage = new_stage
		stage_changed.emit(stage)
