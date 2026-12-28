class_name PlayerConfig
extends Resource
## Tunable survivor numbers. Metres, seconds, metres per second.

@export_group("Movement")
@export var walk_speed := 1.7
@export var run_speed := 3.7
@export var acceleration := 14.0
@export var run_stamina_per_second := 11.0

@export_group("Load")
## Share of the carrying capacity that does not slow you down.
@export_range(0, 1) var light_load := 0.6
## Speed factor when carrying all you can.
@export_range(0, 1) var full_load_speed := 0.6
## How much more stamina running costs with all you can carry.
@export var full_load_effort := 1.8

@export_group("Wounds")
## Health below which one begins to limp, and the speed with hardly any left.
@export var limp_below := 30.0
@export_range(0, 1) var limp_speed := 0.75

@export_group("Shove")
@export var shove_reach := 1.35
@export_range(0, 180) var shove_half_angle_deg := 65.0
@export var shove_knockback_speed := 3.2
## What a shove costs a zombie in balance (100).
@export var shove_impact := 40.0
@export var shove_stamina := 14.0
@export var shove_hit_time := 0.14
@export var shove_total_time := 0.42

@export_group("Damage")
@export var hurt_time := 0.28
@export var hurt_speed_factor := 0.45
@export var invulnerable_time := 0.6

## Zombies hear footsteps this far on snow; other floors multiply it (FloorType).
@export_group("Noise radius")
@export var walk_noise := 3.5
@export var run_noise := 10.0
@export var shove_noise := 5.0
## Metres travelled between two audible steps.
@export var step_length := 0.72
## How much louder running sounds to the player.
@export var run_loudness_db := 5.0
