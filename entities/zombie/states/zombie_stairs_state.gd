class_name ZombieStairsState
extends ZombieState
## Comes up out of the stairwell, or down the flight from the floor above, and goes on from where the
## stairs end. See StairTraffic, which knows who comes and when.

## Compared to level ground.
const PACE := 0.8
## How far into the flight it is seen for the first time, in metres.
const FROM_BELOW_M := 1.8
const FROM_ABOVE_M := 2.0

var stairs: Stairs
## Where it stands when it is done.
var landing := Vector2.ZERO
## What it does then.
var next: StringName = &"chase"

var _along := 0.0
var _end := 0.0
var _rest_y := 0.0
var _is_there := false
var _usual_look: Material


## Seconds until it is off the stairs.
static func get_seconds(config: ZombieConfig) -> float:
	return FROM_ABOVE_M / (config.chase_speed * PACE)


func enter() -> void:
	drives_body = true
	_is_there = false
	_along = FROM_ABOVE_M if stairs.leads > 0 else FROM_BELOW_M
	_end = -Iso.distance(stairs.get_step(0.0), landing)
	_rest_y = zombie.animator.offset.y
	_usual_look = zombie.animator.material
	if stairs.leads < 0 and _usual_look is ShaderMaterial:             # what is still below the floor is not seen
		zombie.animator.material = _usual_look.duplicate() as ShaderMaterial
		(zombie.animator.material as ShaderMaterial).set_shader_parameter(&"cut_below", 1.0)
	zombie.halt()
	zombie.wanted_speed = zombie.config.chase_speed
	zombie.face(Iso.direction(stairs.get_step(1.0), stairs.get_step(0.0)))
	_stand()
	zombie.reset_physics_interpolation()


func exit() -> void:
	drives_body = false
	zombie.animator.offset.y = _rest_y
	zombie.animator.material = _usual_look
	zombie.get_node(^"Shadow").position.y = 0.0
	if not _is_there:                            # struck, or shot at: it falls down the rest
		zombie.global_position = landing
		zombie.reset_physics_interpolation()


func physics(delta: float) -> void:
	super(delta)
	var speed := zombie.config.chase_speed * PACE
	_along -= speed * delta
	zombie.ground_velocity = zombie.look * speed
	_stand()
	if _along <= _end:
		_is_there = true
		zombie.change_state(next)


func _stand() -> void:
	zombie.global_position = stairs.get_step(_along)
	var lift := stairs.get_height(_along) * Iso.PX_PER_M_UP
	zombie.animator.offset.y = _rest_y - lift
	(zombie.get_node(^"Shadow") as Node2D).position.y = -lift
	(zombie.get_node(^"Shadow") as CanvasItem).visible = lift >= 0.0
