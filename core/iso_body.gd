class_name IsoBody
extends CharacterBody2D
## Kinematic body that is driven in ground space (metres per second).
##
## CharacterBody2D.move_and_slide() would slide in squashed screen space, which
## makes characters speed up along walls. Here the leftover motion is projected in
## ground space instead, so sliding speed is physically right in every direction.

const MAX_SLIDES := 4
## The engine default (0.08 px) is a tenth of a walking step at this scale, and makes
## bodies stutter while sliding along walls.
const SAFE_MARGIN := 0.01

## What the body really did last frame, after collisions. Metres per second.
var ground_velocity := Vector2.ZERO
## Share of its speed that the ground allows, e.g. less in deep snow. See update_footing().
var footing := 1.0
## The building it is in, or null. As old as `footing`.
var building: Building


## Looks at what is underfoot. Not done every frame: whoever owns the body decides when.
func update_footing() -> void:
	building = District.building_at(self)
	footing = District.floor_at(self, building).speed_factor


func move_on_ground(wanted: Vector2, delta: float) -> void:
	var start := global_position
	var remaining := wanted * delta
	for _i in MAX_SLIDES:
		if remaining.length_squared() < 1e-9:
			break
		var hit := move_and_collide(Iso.to_screen(remaining), false, SAFE_MARGIN)
		if hit == null:
			break
		remaining = Iso.to_ground(hit.get_remainder()).slide(Iso.normal_to_ground(hit.get_normal()))
		if remaining.dot(wanted) <= 0.0:
			break
	ground_velocity = Iso.to_ground(global_position - start) / delta


## Where one has to go to get to them. See Player.
func get_reachable_point() -> Vector2:
	return global_position
