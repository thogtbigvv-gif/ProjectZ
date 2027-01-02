class_name ZombieClimbState
extends ZombieBashState
## Goes to a window behind which it knows its prey to be, smashes it and climbs in. Boards have to be
## broken first, and mostly outlast its patience. Whoever strikes or shoves it while it lies across the
## sill throws it back out.

enum Step { GO, SMASH, OVER }

## So many blows until the glass gives way: time to hear it, and to be somewhere else.
const BLOWS_FOR_GLASS := 3
const CLIMB_SECONDS := 2.1
## Longer than this it does not try to get to the window.
const GO_SECONDS := 14.0
const THERE_M := 0.35
## How high the sill is, in pixels.
const SILL_PX := 17.0
const FRAMES := 6

var window: WindowPane
## Where it stands to break the glass, and where it comes down.
var outside := Vector2.ZERO
var inside := Vector2.ZERO

var _step := Step.GO
var _blows := 0
var _over := 0.0
var _rest_y := 0.0


func enter() -> void:
	_step = Step.GO
	_blows = 0
	_over = 0.0
	animation = &""
	zombie.walk_to(outside, zombie.config.chase_speed)


func exit() -> void:
	super()
	if _step == Step.OVER:
		drives_body = false
		zombie.animator.offset.y = _rest_y
		window.climber = null
		if _over < 1.0:
			_place(outside)


func think(_elapsed: float) -> void:
	if _step == Step.OVER or (not _is_behind_it(zombie.get_target()) and react_to_target()):
		return
	if not is_instance_valid(window):
		zombie.change_state(&"search")
	elif _step == Step.GO:
		if Iso.distance(zombie.global_position, outside) < THERE_M:
			_step = Step.SMASH
			time = 0.0
			super.enter()
		elif zombie.path.is_stuck or not zombie.path.is_active or time > GO_SECONDS:
			zombie.change_state(&"search")
	elif window.is_broken and window.climber == null:
		_climb()
	elif time >= zombie.config.door_patience:
		_give_up()


func physics(delta: float) -> void:
	time += delta
	if _step == Step.SMASH and not window.is_broken:
		_hammer(delta)
	elif _step == Step.OVER:
		_over = minf(_over + delta / CLIMB_SECONDS, 1.0)
		zombie.global_position = outside.lerp(inside, smoothstep(0.15, 0.85, _over))
		zombie.animator.offset.y = _rest_y - SILL_PX * sin(PI * clampf((_over - 0.08) / 0.72, 0.0, 1.0))
		zombie.animator.pose(animation, zombie.facing, mini(int(_over * FRAMES), FRAMES - 1))
		if _over >= 1.0:
			zombie.change_state(&"chase" if zombie.perception.is_sure else &"search")


## With its body across the sill it cannot turn round.
func on_noise() -> void:
	if _step != Step.OVER:
		super()


func is_in_window() -> bool:
	return _step == Step.OVER and _over < 1.0


## Seen through the broken glass he is still on the other side of it.
func _is_behind_it(prey: Player) -> bool:
	return prey != null and is_instance_valid(window) and District.building_at(prey) != null and District.building_at(prey).is_ancestor_of(window)


func _climb() -> void:
	_step = Step.OVER
	window.climber = zombie
	drives_body = true
	animation = &"climb"
	zombie.halt()
	zombie.ground_velocity = Vector2.ZERO
	zombie.face(Iso.direction(outside, inside))
	_rest_y = zombie.animator.offset.y
	zombie.voice.say(zombie.config.growl_sound)
	window.entered.emit(zombie)


func _place(at: Vector2) -> void:
	zombie.global_position = at
	zombie.reset_physics_interpolation()


func _get_aim() -> Vector2:
	return Iso.direction(outside, inside)


func _strike() -> void:
	_blows += 1
	if window.is_boarded or _blows >= BLOWS_FOR_GLASS:
		window.receive_hit(zombie.config.door_damage, zombie)
	else:
		window.rattle(zombie)
