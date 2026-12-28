class_name ZombieRoamState
extends ZombieState
## Shuffles to a random reachable point around `home`. After a failed search this
## is also what brings the zombie back to its area.

const TIMEOUT := 25.0


func enter() -> void:
	var radius := zombie.config.roam_radius * sqrt(zombie.rng.randf())
	var offset := Vector2.from_angle(zombie.rng.randf() * TAU) * radius
	var goal := PathFollower.nearest_walkable(zombie, zombie.home + Iso.to_screen(offset))
	zombie.walk_to(goal, zombie.config.roam_speed)


func think(_elapsed: float) -> void:
	if react_to_target():
		return
	if not zombie.path.is_active or zombie.path.is_stuck or time > TIMEOUT:
		zombie.change_state(&"idle")


func on_noise() -> void:
	zombie.change_state(&"search")
