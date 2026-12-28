class_name HeatSourceType
extends Resource
## A kind of stove or open fire.

@export var id: StringName
@export var name_key := ""
## Game minutes of fuel that fit in. One more piece always fits if it is below that.
@export var capacity_minutes := 480.0
## 1 = fuel lasts as long as it says. An open fire eats it faster.
@export var burn_rate := 1.0
## Degrees per game minute it adds to a room of nine tiles.
@export var room_warmth := 0.4
## A stove built into a wall warms the rooms behind it too, with this share of `room_warmth`.
@export_range(0, 1) var wall_share := 0.0
## Degrees somebody feels right beside it, fading to nothing at `reach_m`.
@export var radiance := 25.0
@export var reach_m := 3.0
@export_group("Light")
@export var light_radius_m := 4.0
@export_range(0, 1) var light_strength := 0.6
@export var light_color := Color(1.0, 0.62, 0.3)
