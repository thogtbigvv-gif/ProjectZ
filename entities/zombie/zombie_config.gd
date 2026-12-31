class_name ZombieConfig
extends Resource
## One zombie type. A new type is a new .tres file, not new code. `individual()` turns it
## into one particular zombie of that type.

@export var id: StringName = &"walker"
@export var frames: SpriteFrames

@export var max_health := 100.0

@export_group("Movement (m/s)")
@export var roam_speed := 0.6
@export var search_speed := 0.95
@export var chase_speed := 1.35
@export var acceleration := 5.0
@export var roam_radius := 7.0

@export_group("When nothing happens")
## Seconds it stands around before it wanders off again.
@export var idle_time_min := 1.5
@export var idle_time_max := 4.5
## Chance to trail after a neighbour instead of going its own way.
@export_range(0, 1) var sociability := 0.0
## How far its home moves along when it roams: 0 stays in its area for ever, 1 drifts anywhere.
@export_range(0, 1) var wanderlust := 0.0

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
## How far off it may be about where a noise came from, as a share of the distance.
@export_range(0, 1) var hearing_error := 0.15
## Within this share of a noise's radius it knows at once that somebody is there. Further away it
## stops and listens first, unless the noise carries so far that nobody can mistake it.
@export_range(0, 1) var clear_share := 0.5
@export var loud_m := 12.0
## Its growl at the sight of prey sends calm neighbours this near to the same place.
@export var call_range := 6.0

@export_group("Footprints")
## How near it has to be to make out footprints in daylight; in the dark night_vision applies.
@export var print_range := 2.5
## Seconds between two glances at the ground, and how often one of them means anything to it.
@export var print_glance := 3.0
@export_range(0, 1) var print_interest := 0.35
## Having gone after some, it does not care about footprints for this long.
@export var print_boredom := 60.0

@export_group("Memory (s)")
## Keeps tracking the real position this long after losing sight.
@export var pursuit_memory := 1.2
## From the moment it arrives where it last saw or heard something.
@export var search_time := 14.0

@export_group("Attack")
@export var attack_range := 0.95
@export var attack_damage := 12.0
@export var attack_hit_time := 0.36
@export var attack_total_time := 0.70
@export var attack_cooldown := 0.55

@export_group("Shoved and struck")
@export var stagger_time := 0.75
## Shoves and blows use this up; at zero it falls. It comes back when it is left alone.
@export var balance := 100.0
@export var balance_per_second := 22.0
@export var balance_delay := 1.2
## A blow with less impact than this does not stop a lunge that has begun.
@export var steadiness := 20.0
## Seconds on the ground, getting up included.
@export var down_time := 3.0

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

## Share by which individuals of this type may differ, up or down.
@export_group("Differences between individuals")
@export_range(0, 0.9) var vary_speed := 0.14
@export_range(0, 0.9) var vary_sight := 0.2
@export_range(0, 0.9) var vary_hearing := 0.25
@export_range(0, 0.9) var vary_patience := 0.45
@export_range(0, 0.9) var vary_strength := 0.2
@export_range(0, 0.9) var vary_health := 0.2
@export_range(0, 0.9) var vary_restlessness := 0.6
## Share of them that wander through the district instead of staying around one place.
@export_range(0, 1) var wanderers := 0.35


## The same type as one particular zombie: faster or slower, sharper or duller. The same
## number always gives the same one, so nothing about it needs to be saved.
func individual(number: int) -> ZombieConfig:
	var one := duplicate() as ZombieConfig
	var rng := RandomNumberGenerator.new()
	rng.seed = number
	var speed := _vary(rng, vary_speed)
	one.roam_speed *= speed
	one.search_speed *= speed
	one.chase_speed *= speed
	one.vision_range *= _vary(rng, vary_sight)
	one.hearing_multiplier *= _vary(rng, vary_hearing)
	var patience := _vary(rng, vary_patience)
	one.pursuit_memory *= patience
	one.search_time *= patience
	one.door_patience *= patience
	var strength := _vary(rng, vary_strength)
	one.attack_damage *= strength
	one.door_damage *= strength
	var sturdiness := _vary(rng, vary_health)
	one.max_health *= sturdiness
	one.balance *= sturdiness
	var calm := _vary(rng, vary_restlessness)
	one.idle_time_min *= calm
	one.idle_time_max *= calm
	one.sociability = rng.randf()
	one.wanderlust = rng.randf_range(0.3, 0.9) if rng.randf() < wanderers else 0.0
	return one


## Mostly close to 1, rarely at either end.
static func _vary(rng: RandomNumberGenerator, share: float) -> float:
	return 1.0 + share * clampf(rng.randfn(0.0, 0.5), -1.0, 1.0)


static func find(type: StringName) -> ZombieConfig:
	var path := "res://entities/zombie/%s.tres" % type
	return load(path if ResourceLoader.exists(path) else "res://entities/zombie/walker.tres") as ZombieConfig
