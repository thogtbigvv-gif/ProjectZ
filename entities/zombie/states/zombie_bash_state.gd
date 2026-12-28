class_name ZombieBashState
extends ZombieState
## Hammers on a closed door behind which it knows its prey to be. Gives up after a while.

## A noise further away than this lures it off.
const LURE_DISTANCE_M := 6.0

var door: Door

var _blow_time := 0.0
var _landed := false


func enter() -> void:
	animation = &"attack"
	zombie.halt()
	_start_blow()


func exit() -> void:
	animation = &""


func think(_elapsed: float) -> void:
	if react_to_target():
		return
	if not is_instance_valid(door) or door.is_open or door.is_broken:
		zombie.change_state(&"search")
	elif time >= zombie.config.door_patience:
		zombie.perception.forget()
		zombie.change_state(&"roam")


func physics(delta: float) -> void:
	super(delta)
	_blow_time += delta
	if not _landed and _blow_time >= zombie.config.attack_hit_time:
		_landed = true
		if is_instance_valid(door):
			door.receive_hit(zombie.config.door_damage, zombie)
	if _blow_time >= zombie.config.door_blow_time:
		_start_blow()


func on_noise() -> void:
	if Iso.distance(zombie.global_position, zombie.perception.lead) > LURE_DISTANCE_M:
		zombie.change_state(&"search")


func _start_blow() -> void:
	_blow_time = 0.0
	_landed = false
	zombie.face(zombie.look if door == null else Iso.direction(zombie.global_position, door.get_centre()))
	zombie.animator.trigger(animation, zombie.facing)
