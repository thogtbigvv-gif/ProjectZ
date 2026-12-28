class_name ZombieDownState
extends ZombieState
## Knocked off its feet: harmless until it is up again, and hit harder in the meantime.
## Uses the death animation, backwards for getting up. It keeps twitching, so that nobody
## takes it for a corpse.

const GET_UP_SECONDS := 0.8
const TWITCH_EVERY := 0.55
const TWITCH_SECONDS := 0.09

var push := Vector2.ZERO

var _is_rising := false


func enter() -> void:
	drives_body = true
	animation = &"death"
	_is_rising = false
	zombie.halt()
	zombie.face(-push)
	zombie.animator.trigger(animation, zombie.facing)
	zombie.collision_layer = CollisionLayers.DOWNED
	Sounds.play(&"body_fall", zombie.global_position, zombie)


func exit() -> void:
	drives_body = false
	animation = &""
	zombie.animator.offset.x = 0.0
	zombie.collision_layer = CollisionLayers.ZOMBIE
	zombie.balance = zombie.config.balance


func physics(delta: float) -> void:
	super(delta)
	push = push.move_toward(Vector2.ZERO, 7.0 * delta)
	zombie.move_on_ground(push, delta)
	if time >= zombie.config.down_time:
		zombie.change_state(&"chase" if zombie.perception.has_lead else &"idle")
	elif time >= zombie.config.down_time - GET_UP_SECONDS:
		if not _is_rising:
			_is_rising = true
			zombie.animator.offset.x = 0.0
			zombie.animator.trigger_backwards(animation, zombie.facing)
	else:
		zombie.animator.offset.x = 1.0 if fmod(time, TWITCH_EVERY) < TWITCH_SECONDS else 0.0
