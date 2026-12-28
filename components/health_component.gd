class_name HealthComponent
extends Node
## Hit points for anything that can be hurt.

signal changed(current: float, maximum: float)
signal damaged(amount: float, source: Node2D)
signal died

@export var maximum := 100.0

var current := 0.0
var is_dead: bool:
	get: return current <= 0.0


func _ready() -> void:
	current = maximum


func take_damage(amount: float, source: Node2D = null) -> void:
	if is_dead or amount <= 0.0:
		return
	current = maxf(current - amount, 0.0)
	changed.emit(current, maximum)
	damaged.emit(amount, source)
	if is_dead:
		died.emit()


## Sets the value without anybody being hurt or healed, e.g. after loading.
func restore(value: float) -> void:
	current = clampf(value, 0.0, maximum)
	changed.emit(current, maximum)


func heal(amount: float) -> void:
	if is_dead or amount <= 0.0 or current >= maximum:
		return
	current = minf(current + amount, maximum)
	changed.emit(current, maximum)
