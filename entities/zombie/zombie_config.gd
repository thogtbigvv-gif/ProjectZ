class_name ZombieConfig
extends Resource
## One zombie type. A new type is a new .tres file, not new code.

@export var id: StringName = &"walker"
@export var frames: SpriteFrames

@export var max_health := 100.0

@export_group("Movement (m/s)")
@export var roam_speed := 0.6
@export var search_speed := 0.95
@export var chase_speed := 1.35
@export var acceleration := 5.0
@export var roam_radius := 7.0

@export_group("Senses")
@export var vision_range := 12.0
## Share of that range at which it sees somebody in complete darkness.
@export_range(0, 1) var night_vision := 0.4
@export_range(0, 360) var vision_angle_deg := 130.0
## Inside this radius the target is noticed from any side, if nothing is between.
@export var proximity_range := 1.8
## Seconds in plain sight before a chase starts: at point-blank and at full range.
@export var notice_time_near := 0.15
@export var notice_time_far := 1.6
@export var hearing_multiplier := 1.0
## Share of a noise's radius that is left after passing a wall.
@export_range(0, 1) var hearing_through_walls := 0.55

@export_group("Memory (s)")
## Keeps tracking the real position this long after losing sight.
@export var pursuit_memory := 1.2
@export var search_time := 9.0

@export_group("Attack")
@export var attack_range := 0.95
@export var attack_damage := 12.0
@export var attack_hit_time := 0.36
@export var attack_total_time := 0.70
@export var attack_cooldown := 0.55

@export_group("Shoved")
@export var stagger_time := 0.75

@export_group("Doors")
## Damage per blow, seconds between blows, and how long it keeps at one door.
@export var door_damage := 8.0
@export var door_blow_time := 1.1
@export var door_patience := 25.0

@export_group("Voice")
@export var groan_sound: StringName = &"zombie_groan"
@export var growl_sound: StringName = &"zombie_growl"
@export var attack_sound: StringName = &"zombie_attack"
@export var hurt_sound: StringName = &"zombie_hurt"
@export var death_sound: StringName = &"zombie_death"
## Seconds between two groans. While chasing, a third of that.
@export var groan_gap_min := 7.0
@export var groan_gap_max := 20.0
@export var step_length := 0.6
@export var step_loudness_db := -3.0

@export_group("Processing (s between decisions)")
@export var think_interval := 0.12
@export var think_interval_far := 0.5
@export var far_distance := 24.0


static func find(type: StringName) -> ZombieConfig:
	var path := "res://entities/zombie/%s.tres" % type
	return load(path if ResourceLoader.exists(path) else "res://entities/zombie/walker.tres") as ZombieConfig
