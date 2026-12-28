class_name ZombieStaggerState
extends ZombieState
## Knocked back by a shove or a blow, helpless for a moment.

var push := Vector2.ZERO
var duration := 0.0


func enter() -> void:
	drives_body = true
	animation = &"stagger"
	zombie.halt()
	zombie.face(-push)
	zombie.animator.trigger(animation, zombie.facing)


func exit() -> void:
	drives_body = false
	animation = &""


func physics(delta: float) -> void:
	super(delta)
	push = push.move_toward(Vector2.ZERO, 7.0 * delta)
	zombie.move_on_ground(push, delta)
	if time >= duration:
		zombie.change_state(&"chase" if zombie.perception.has_lead else &"idle")
