class_name RestComponent
extends Node
## How rested the survivor is. Runs down in game time, faster with exertion, and only sleep
## brings it back. Tired people have less stamina, recover it more slowly and strike slower;
## worn out they can hardly walk straight. Tiredness itself never wounds.

signal changed(value: float)
signal stage_changed(stage: Stage)

enum Stage { RESTED, TIRED, WORN_OUT }

const MAXIMUM := 100.0

## Awake and idle, from fully rested to nothing.
@export var hours_awake := 20.0
## Extra cost of every point of stamina that is spent.
@export var per_stamina := 0.005
## Hours of sleep in a good bed from nothing to fully rested.
@export var hours_asleep := 9.0
@export var tired_below := 35.0
@export var worn_out_below := 12.0
@export_group("Effects at zero")
@export_range(0, 1) var least_stamina := 0.55
@export_range(0, 1) var weakest_regen := 0.5
@export_range(0, 1) var slowest := 0.85
@export_group("")
@export var stamina: StaminaComponent

var value := MAXIMUM
var stage := Stage.RESTED
## Sandbox setting, the same as for hunger. 0 switches tiredness off.
var rate := 1.0
## Set by SleepComponent.
var is_asleep := false


func _ready() -> void:
	var clock := GameClock.find(self)
	if clock != null:
		clock.ticked.connect(func() -> void: stay_awake(GameClock.TICK_MINUTES))


func stay_awake(minutes: float) -> void:
	if is_asleep:
		return
	var exertion := stamina.take_spent() * per_stamina
	set_value(value - (minutes / 60.0 / hours_awake * MAXIMUM + exertion) * rate)


## `quality` is 1 in a bed and less on the floor.
func sleep(minutes: float, quality: float) -> void:
	stamina.take_spent()
	set_value(value + minutes / 60.0 / hours_asleep * MAXIMUM * quality)


func refresh_by(amount: float) -> void:
	set_value(value + amount)


func set_value(new_value: float) -> void:
	value = clampf(new_value, 0.0, MAXIMUM)
	var share := _share()
	stamina.set_limit(lerpf(least_stamina, 1.0, share))
	stamina.set_regen_factor(&"rest", lerpf(weakest_regen, 1.0, share))
	changed.emit(value)
	var new_stage := Stage.WORN_OUT if value < worn_out_below else Stage.TIRED if value < tired_below else Stage.RESTED
	if new_stage != stage:
		stage = new_stage
		stage_changed.emit(stage)


func get_speed_factor() -> float:
	return lerpf(slowest, 1.0, clampf(value / worn_out_below, 0.0, 1.0))


## 1 as long as it makes no difference, 0 when there is nothing left.
func _share() -> float:
	return clampf(value / tired_below, 0.0, 1.0)
