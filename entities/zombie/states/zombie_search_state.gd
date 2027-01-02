class_name ZombieSearchState
extends ZombieState
## Goes to the last lead (sighting, noise or footprint) and looks around there. If it saw its prey
## leave, it goes on in that direction. Then it pokes around in ever wider circles until it
## loses interest, and stays closer to this place from then on.

enum Step { LEAD, TRAIL, AROUND }

## How far it follows the direction in which the prey disappeared.
const TRAIL_M := 5.5
const POKE_RADIUS_M := 2.0
const POKE_WIDER_M := 0.8
const POKE_RADIUS_MAX_M := 6.0
## Half the angle it sweeps while looking around.
const SWEEP := deg_to_rad(65.0)
const SETTLE_SHARE := 0.5

var _step := Step.LEAD
var _is_looking := false
var _look_left := 0.0
var _look_time := 0.0
var _look_from := Vector2.DOWN
var _centre := Vector2.ZERO
var _pokes := 0


func enter() -> void:
	_step = Step.LEAD
	_is_looking = false
	_pokes = 0
	zombie.walk_to(zombie.perception.lead, zombie.config.search_speed)


func think(elapsed: float) -> void:
	if react_to_target():
		return
	if time < zombie.config.search_time and (zombie.try_bash() or _step == Step.LEAD and zombie.try_window()):
		return
	if not _is_looking and zombie.path.is_active and not zombie.path.is_stuck:
		if _step == Step.LEAD:
			time = 0.0                  # the clock starts on arrival
		return
	if time >= zombie.config.search_time and not zombie.perception.sees_target:       # it is just making somebody out
		zombie.perception.forget()
		zombie.settle(SETTLE_SHARE)
		zombie.change_state(&"roam")
	elif not _is_looking:
		_look_around()
	else:
		_look_left -= elapsed
		zombie.face(_look_from.rotated(sin((1.0 - _look_left / _look_time) * TAU) * SWEEP))
		if _look_left <= 0.0:
			_go_on()


func on_noise() -> void:
	enter()
	time = 0.0


func _look_around() -> void:
	zombie.halt()
	_is_looking = true
	_look_time = zombie.rng.randf_range(1.0, 2.0)
	_look_left = _look_time
	_look_from = zombie.look


func _go_on() -> void:
	_is_looking = false
	var senses := zombie.perception
	if _step == Step.LEAD and not senses.heading.is_zero_approx():
		_step = Step.TRAIL
		_walk(senses.lead + Iso.to_screen(senses.heading * TRAIL_M), zombie.config.search_speed)
		return
	if _step != Step.AROUND:
		_step = Step.AROUND
		_centre = zombie.global_position
	var radius := minf(POKE_RADIUS_M + POKE_WIDER_M * _pokes, POKE_RADIUS_MAX_M)
	_pokes += 1
	_walk(_centre + Iso.to_screen(Vector2.from_angle(zombie.rng.randf() * TAU) * radius), zombie.config.roam_speed)


func _walk(to: Vector2, speed: float) -> void:
	zombie.walk_to(PathFollower.nearest_walkable(zombie, to), speed)
