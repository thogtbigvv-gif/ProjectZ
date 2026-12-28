class_name ZombieSearchState
extends ZombieState
## Goes to the last lead (sighting or noise), pokes around there, then gives up and
## roams back home.

const POKE_RADIUS_M := 2.6

var _arrived := false
var _look_left := 0.0


func enter() -> void:
	_arrived = false
	_look_left = 0.0
	zombie.walk_to(zombie.perception.lead, zombie.config.search_speed)


func think(elapsed: float) -> void:
	if react_to_target():
		return
	if time < zombie.config.search_time and zombie.try_bash():
		return
	if not _arrived:
		if zombie.path.is_active and not zombie.path.is_stuck:
			time = 0.0                  # the clock starts on arrival
			return
		_arrived = true
		zombie.halt()
		_look_left = 1.2
	if time >= zombie.config.search_time:
		zombie.perception.forget()
		zombie.change_state(&"roam")
		return
	if zombie.path.is_active and not zombie.path.is_stuck:
		return
	_look_left -= elapsed
	if _look_left <= 0.0:
		_look_left = zombie.rng.randf_range(0.8, 1.8)
		var offset := Vector2.from_angle(zombie.rng.randf() * TAU) * POKE_RADIUS_M
		zombie.walk_to(zombie.perception.lead + Iso.to_screen(offset), zombie.config.roam_speed)


func on_noise() -> void:
	enter()
	time = 0.0
