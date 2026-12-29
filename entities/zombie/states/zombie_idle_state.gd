class_name ZombieIdleState
extends ZombieState
## Stands and sways for a while, now and then turning its head, then wanders off.

var _duration := 0.0
var _next_turn := 0.0


func enter() -> void:
	_duration = zombie.rng.randf_range(zombie.config.idle_time_min, zombie.config.idle_time_max)
	_next_turn = zombie.rng.randf_range(1.5, 4.0)
	zombie.halt()


func think(elapsed: float) -> void:
	if react_to_target() or react_to_footprints(elapsed):
		return
	if time >= _duration:
		zombie.change_state(&"roam")
	elif time >= _next_turn:
		_next_turn = time + zombie.rng.randf_range(1.5, 4.0)
		var angle := zombie.rng.randf_range(0.7, 1.6)
		zombie.face(zombie.look.rotated(angle if zombie.rng.randf() < 0.5 else -angle))


func on_noise() -> void:
	zombie.change_state(&"search")
