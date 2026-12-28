class_name ZombieIdleState
extends ZombieState
## Stands and sways for a while, then wanders off.

var _duration := 0.0


func enter() -> void:
	_duration = zombie.rng.randf_range(1.5, 4.5)
	zombie.halt()


func think(_elapsed: float) -> void:
	if react_to_target():
		return
	if time >= _duration:
		zombie.change_state(&"roam")


func on_noise() -> void:
	zombie.change_state(&"search")
