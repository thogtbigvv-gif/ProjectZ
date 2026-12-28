class_name Facing
extends RefCounted
## Eight facing directions, in the row order used by every character sheet.

enum { E, SE, S, SW, W, NW, N, NE }

const COUNT := 8
const SUFFIXES: Array[StringName] = [&"e", &"se", &"s", &"sw", &"w", &"nw", &"n", &"ne"]
## Extra angle needed before the sprite turns, so headings that sit on a
## boundary do not flicker between two rows.
const HYSTERESIS := deg_to_rad(6.0)


static func from_ground(direction: Vector2, current := -1) -> int:
	if direction.is_zero_approx():
		return current if current >= 0 else S
	if current >= 0:
		var off := absf(angle_difference(to_ground(current).angle(), direction.angle()))
		if off <= PI / COUNT + HYSTERESIS:
			return current
	return posmod(roundi(direction.angle() / (TAU / COUNT)), COUNT)


static func to_ground(facing: int) -> Vector2:
	return Vector2.from_angle(facing * TAU / COUNT)
