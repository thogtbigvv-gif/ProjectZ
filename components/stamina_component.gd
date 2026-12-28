class_name StaminaComponent
extends Node
## Short-term exertion. Running dry forces a rest until `recovered_at` is reached,
## which stops run/walk stuttering at zero.

signal changed(current: float, maximum: float)
## Somebody wanted to do something and had not enough left.
signal refused

@export var maximum := 100.0
@export var regen_per_second := 14.0
@export var regen_delay := 0.8
@export_range(0.0, 1.0) var recovered_at := 0.3

var current := 0.0
var is_exhausted := false
## Product of everything that slows recovery down: hunger, cold. 1 = unaffected.
var regen_multiplier := 1.0

## Share of the maximum that can be reached at the moment.
var limit := 1.0

var _spent := 0.0
var _regen_factors: Dictionary[StringName, float] = {}

var _rest_time := 0.0


func _ready() -> void:
	current = maximum


func _physics_process(delta: float) -> void:
	_rest_time += delta
	if _rest_time < regen_delay or current >= maximum * limit:
		return
	current = minf(current + regen_per_second * regen_multiplier * delta, maximum * limit)
	if is_exhausted and current >= maximum * limit * recovered_at:
		is_exhausted = false
	changed.emit(current, maximum)


## Each survival system sets a factor of its own.
func set_regen_factor(id: StringName, factor: float) -> void:
	_regen_factors[id] = factor
	regen_multiplier = 1.0
	for each: float in _regen_factors.values():
		regen_multiplier *= each


func set_limit(share: float) -> void:
	if is_equal_approx(share, limit):
		return
	limit = share
	current = minf(current, maximum * limit)
	changed.emit(current, maximum)


## Everything spent since the last call: how hard the body has worked.
func take_spent() -> float:
	var result := _spent
	_spent = 0.0
	return result


func restore(value: float, exhausted: bool) -> void:
	current = clampf(value, 0.0, maximum)
	is_exhausted = exhausted
	changed.emit(current, maximum)


func can_spend(amount: float) -> bool:
	return not is_exhausted and current >= amount


## Like can_spend(), for somebody who wants to do it now.
func demand(amount: float) -> bool:
	if can_spend(amount):
		return true
	refused.emit()
	return false


func spend(amount: float) -> void:
	_rest_time = 0.0
	_spent += minf(amount, current)
	current = maxf(current - amount, 0.0)
	if current <= 0.0:
		is_exhausted = true
	changed.emit(current, maximum)
