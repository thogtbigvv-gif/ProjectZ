class_name PlayerConfig
extends Resource
## Tunable survivor numbers. Metres, seconds, metres per second.

@export_group("Movement")
@export var walk_speed := 1.7
@export var run_speed := 3.7
@export var crouch_speed := 0.95
@export var run_stamina_per_second := 11.0

## Metres per second gained or lost in a second. A walk is up after two steps, a run takes
## half a second, and coming out of one half a metre.
@export_group("Weight")
@export var acceleration := 10.0
@export var run_acceleration := 6.0
@export var braking := 12.0
@export var turn_rate_deg := 720.0
@export var run_turn_rate_deg := 430.0
## How fast the chest comes round for a blow.
@export var strike_turn_rate_deg := 1800.0
## What is left of all that with all you can carry.
@export_range(0, 1) var full_load_agility := 0.6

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

## The step that puts the body behind a blow.
@export_group("Blows")
@export var strike_step_speed := 0.9
## Share of the way back after a blow at which one can walk on, and the speed until it is over.
@export_range(0, 1) var recovered_at := 0.55
@export_range(0, 1) var recovering_speed := 0.6
## The second punch follows if asked for this soon after the first.
@export var follow_up_time := 0.45
## How long the hands stay up after a fight.
@export var guard_time := 3.5

## A dodge gets the body out of the way. It does not make it invulnerable.
@export_group("Dodge")
@export var dodge_speed := 4.3
@export var dodge_time := 0.4
@export var dodge_stamina := 16.0
## From the end of one to the start of the next.
@export var dodge_cooldown := 0.7

@export_group("Damage")
@export var hurt_time := 0.28
@export var hurt_speed_factor := 0.45
@export var invulnerable_time := 0.6
## Speed with which a blow throws one back.
@export var hurt_push := 1.5

## Zombies hear footsteps this far on snow; other floors multiply it (FloorType).
@export_group("Noise radius")
@export var walk_noise := 3.5
@export var crouch_noise := 1.2
@export var run_noise := 10.0
@export var shove_noise := 5.0
@export var dodge_noise := 4.0
## How much louder running sounds to the player, and how much softer sneaking.
@export var run_loudness_db := 5.0
@export var crouch_loudness_db := -9.0
