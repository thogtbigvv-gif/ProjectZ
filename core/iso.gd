class_name Iso
extends RefCounted
## The one place that knows how the isometric projection works.
##
## Three spaces are used across the game:
##  - screen: Godot 2D pixels. Node positions and physics live here.
##  - ground: metres on the flat ground, x to screen-right, y towards the viewer.
##            Speeds, ranges and angles are always expressed here, so moving
##            "up" is not faster than moving "right" and view cones are true cones.
##  - tile:   map cells. Tile +x runs down-right, tile +y runs down-left.
##
## A 64x32 tile with a side of sqrt(2) m gives exactly 32 px per metre across.

const TILE_SIZE := Vector2i(64, 32)
const HALF_TILE := Vector2(32.0, 16.0)
const PX_PER_M := 32.0
const PX_PER_M_UP := 27.7128
const TILE_SIDE_M := 1.41421356
const STOREY_PX := 72


static func to_ground(screen: Vector2) -> Vector2:
	return Vector2(screen.x, screen.y * 2.0) / PX_PER_M


static func to_screen(ground: Vector2) -> Vector2:
	return Vector2(ground.x, ground.y * 0.5) * PX_PER_M


## Distance in metres between two screen positions.
static func distance(a: Vector2, b: Vector2) -> float:
	return to_ground(b - a).length()


## Unit ground direction from one screen position to another.
static func direction(from: Vector2, to: Vector2) -> Vector2:
	return to_ground(to - from).normalized()


## Surface normals transform by the inverse transpose, not like positions.
static func normal_to_ground(screen_normal: Vector2) -> Vector2:
	return Vector2(screen_normal.x, screen_normal.y * 0.5).normalized()


## Tile (0, 0) has its top corner at the world origin. Accepts fractions.
static func tile_to_screen(tile: Vector2) -> Vector2:
	return Vector2(tile.x - tile.y, tile.x + tile.y) * HALF_TILE


static func screen_to_tile(screen: Vector2) -> Vector2:
	var s := screen / HALF_TILE
	return Vector2(s.x + s.y, s.y - s.x) * 0.5


## Rectangle with sides along the tile axes (sizes in metres), as screen points.
static func ground_box(size_m: Vector2, centre_m := Vector2.ZERO) -> PackedVector2Array:
	var points := PackedVector2Array()
	for corner: Vector2 in [Vector2(-0.5, -0.5), Vector2(0.5, -0.5), Vector2(0.5, 0.5), Vector2(-0.5, 0.5)]:
		points.append(tile_to_screen((centre_m + corner * size_m) / TILE_SIDE_M))
	return points


## Circle on the ground (radius in metres), as screen points.
static func ground_circle(radius_m: float, segments := 12) -> PackedVector2Array:
	var points := PackedVector2Array()
	for i in segments:
		points.append(to_screen(Vector2.from_angle(TAU * i / segments) * radius_m))
	return points
