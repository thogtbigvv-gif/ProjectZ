class_name ZombieChaseState
extends ZombieState
## Heads for the target. Once sight has been lost for longer than the pursuit
## memory, it only knows where the target was last seen.

const REPATH_DISTANCE_M := 0.45

var _stuck_time := 0.0


func enter() -> void:
	_stuck_time = 0.0
	zombie.walk_to(zombie.perception.lead, zombie.config.chase_speed)


func think(elapsed: float) -> void:
	var target := zombie.get_target()
	if target == null:
		zombie.perception.forget()
		zombie.change_state(&"idle")
		return
	var senses := zombie.perception
	if not senses.sees_target:
		if senses.time_since_seen > zombie.config.pursuit_memory:
			zombie.change_state(&"search")
			return
		senses.set_lead(target.global_position)
	var distance := Iso.distance(zombie.global_position, target.global_position)
	if senses.sees_target and distance <= zombie.config.attack_range:
		zombie.halt()
		zombie.face(Iso.direction(zombie.global_position, target.global_position))
		if zombie.attack_ready_in <= 0.0:
			zombie.change_state(&"attack")
		return
	if zombie.try_bash():
		return
	_stuck_time = _stuck_time + elapsed if zombie.path.is_stuck else 0.0
	if not zombie.path.is_active or zombie.path.is_stuck \
			or Iso.distance(zombie.path.destination, senses.lead) > REPATH_DISTANCE_M:
		zombie.walk_to(senses.lead, zombie.config.chase_speed)
