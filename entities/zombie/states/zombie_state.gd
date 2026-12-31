@abstract
class_name ZombieState
extends RefCounted
## Base class for zombie behaviours. To add one: extend this, then register it in
## Zombie._ready().

var zombie: Zombie
## Seconds since the state was entered.
var time := 0.0
## Non-empty while the state plays its own one-shot animation.
var animation: StringName = &""
## True if the state moves the body itself instead of following a path.
var drives_body := false


func _init(owner: Zombie) -> void:
	zombie = owner


func enter() -> void:
	pass


func exit() -> void:
	pass


## Slow tick: perception and decisions.
func think(_elapsed: float) -> void:
	pass


## Every physics frame.
func physics(delta: float) -> void:
	time += delta


## A noise was heard; `zombie.perception.lead` already points at it.
func on_noise() -> void:
	pass


## The same for those with nothing better to do.
func look_into_it() -> void:
	zombie.change_state(&"listen" if zombie.perception.is_faint else &"search")


## For those with nothing better to do. Returns true if the state was changed.
func react_to_footprints(elapsed: float) -> bool:
	if zombie.building != null or not zombie.perception.notice_footprints(elapsed, zombie.look, Daylight.brightness_at(zombie)):
		return false
	zombie.change_state(&"search")
	return true


## Shared by all calm states. Returns true if the state was changed.
func react_to_target() -> bool:
	if zombie.perception.awareness >= 1.0 and zombie.perception.sees_target:
		if zombie.state_id not in Zombie.HUNTING:
			zombie.call_others()
		zombie.change_state(&"chase")
		return true
	return false
