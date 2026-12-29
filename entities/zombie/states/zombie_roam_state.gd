class_name ZombieRoamState
extends ZombieState
## Shuffles to a random reachable point around `home`, or after a neighbour. After a failed
## search this is also what brings the zombie back to its area. Areas are not fixed: those
## who wander or follow others move theirs along, so no street stays empty for ever.

const TIMEOUT := 25.0
## How far away it notices a neighbour that is going somewhere.
const COMPANY_RANGE_M := 9.0
## Small groups, not one big crowd.
const GROUP_SIZE := 4

var _drift := 0.0


func enter() -> void:
	var leader := _find_company() if zombie.rng.randf() < zombie.config.sociability else null
	var centre := zombie.home if leader == null else leader.path.destination
	var radius := (zombie.config.roam_radius if leader == null else 1.5) * sqrt(zombie.rng.randf())
	var offset := Vector2.from_angle(zombie.rng.randf() * TAU) * radius
	_drift = zombie.config.wanderlust if leader == null else maxf(zombie.config.wanderlust, 0.5)
	zombie.walk_to(PathFollower.nearest_walkable(zombie, centre + Iso.to_screen(offset)), zombie.config.roam_speed)


func think(elapsed: float) -> void:
	if react_to_target() or react_to_footprints(elapsed):
		return
	if not zombie.path.is_active or zombie.path.is_stuck or time > TIMEOUT:
		zombie.settle(_drift)
		zombie.change_state(&"idle")


func on_noise() -> void:
	zombie.change_state(&"search")


## The nearest neighbour on its way somewhere, unless there are enough around already.
func _find_company() -> Zombie:
	var best: Zombie = null
	var nearest := COMPANY_RANGE_M
	var around := 0
	for other: Zombie in zombie.get_tree().get_nodes_in_group(&"zombies"):
		var distance := Iso.distance(zombie.global_position, other.global_position)
		if other == zombie or distance > COMPANY_RANGE_M:
			continue
		around += int(distance < COMPANY_RANGE_M * 0.5)
		if distance < nearest and other.state_id == &"roam" and other.path.is_active:
			nearest = distance
			best = other
	return best if around < GROUP_SIZE else null
