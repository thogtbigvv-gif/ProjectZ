class_name ZombieListenState
extends ZombieState
## A sound from far off, and not a loud one: it stops, turns its head that way and listens. If
## there is another one it goes to see. If not, it may well take it for nothing. So whoever stands
## still at the right moment gets away, and whoever walks on does not.

const SHORTEST := 0.9
const LONGEST := 2.0
## Seconds after which another sound is another sound and not the end of the first one.
const PAUSE := 0.3
## One in so many goes there although it has heard no more.
const CURIOSITY := 0.45

var _duration := 0.0
var _turns_at := 0.0


func enter() -> void:
	_duration = zombie.rng.randf_range(SHORTEST, LONGEST)
	_turns_at = zombie.rng.randf_range(0.1, 0.35)
	zombie.halt()
	zombie.voice.wonder()               # so one knows that one has been heard


func think(_elapsed: float) -> void:
	if react_to_target():
		return
	if time >= _turns_at:
		zombie.face(Iso.to_ground(zombie.perception.lead - zombie.global_position))
	if time < _duration or zombie.perception.sees_target:        # it is just making somebody out
		return
	if zombie.rng.randf() < CURIOSITY:
		zombie.change_state(&"search")
	else:
		zombie.perception.forget()
		zombie.change_state(&"idle")


func on_noise() -> void:
	if time >= PAUSE or not zombie.perception.is_faint:
		zombie.change_state(&"search")
