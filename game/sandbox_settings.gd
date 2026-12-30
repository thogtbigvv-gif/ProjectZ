class_name SandboxSettings
extends Resource
## The rules of one playthrough, chosen when it starts and saved with it.

## What the new-game screen offers: property -> {translation key: value}.
const CHOICES := {
	zombie_amount = {LEVEL_FEW = 0.5, LEVEL_NORMAL = 1.0, LEVEL_MANY = 2.0},
	zombie_toughness = {LEVEL_WEAK = 0.7, LEVEL_NORMAL = 1.0, LEVEL_TOUGH = 1.5},
	loot_amount = {LEVEL_SCARCE = 0.5, LEVEL_NORMAL = 1.0, LEVEL_PLENTY = 1.5},
	day_minutes = {DAY_30 = 30.0, DAY_60 = 60.0, DAY_120 = 120.0},
	cold = {LEVEL_OFF = 0.0, LEVEL_MILD = 0.65, LEVEL_NORMAL = 1.0, LEVEL_HARSH = 1.35},
	needs_rate = {LEVEL_OFF = 0.0, LEVEL_SLOW = 0.5, LEVEL_NORMAL = 1.0, LEVEL_FAST = 2.0},
	hordes = {LEVEL_OFF = 0.0, LEVEL_FEW = 0.6, LEVEL_NORMAL = 1.0, LEVEL_MANY = 1.5},
	renewal = {LEVEL_OFF = 0.0, LEVEL_SLOW = 0.5, LEVEL_NORMAL = 1.0, LEVEL_FAST = 2.0},
}

## The running game's settings. Always set; tests and Main replace it.
static var active := SandboxSettings.new()

## 32 bit, so that it survives JSON, which stores numbers as doubles.
@export var world_seed := 1990
@export_range(0.25, 2.0) var loot_amount := 1.0
@export_range(0.0, 2.0) var zombie_amount := 1.0
## Never more of them at once, however many days have passed. Not on the new-game screen.
@export_range(0, 200) var zombie_maximum := 32
@export_range(0.5, 2.0) var zombie_toughness := 1.0
## How long a day of 24 hours lasts, in real minutes.
@export_range(5.0, 1440.0) var day_minutes := 60.0
## How hard the cold bites. 0 switches it off.
@export_range(0.0, 2.0) var cold := 1.0
## Speed of hunger and thirst. 0 switches them off.
@export_range(0.0, 2.0) var needs_rate := 1.0
## How many come to the house in the nights of the horde, and how often. 0 = never.
@export_range(0.0, 2.0) var hordes := 1.0
## How much there is to find again in places that have been emptied. 0 = nothing.
@export_range(0.0, 2.0) var renewal := 1.0


## The same rules in a world of its own.
func with_new_seed() -> SandboxSettings:
	var copy := duplicate() as SandboxSettings
	copy.world_seed = randi()
	return copy


## The same for everybody who plays with this seed, different for every `id`.
func seed_for(id: String) -> int:
	return hash("%d/%s" % [world_seed, id])


func to_dict() -> Dictionary:
	return {world_seed = world_seed, loot_amount = loot_amount, zombie_amount = zombie_amount, zombie_maximum = zombie_maximum, zombie_toughness = zombie_toughness,
		day_minutes = day_minutes, cold = cold, needs_rate = needs_rate, hordes = hordes, renewal = renewal}


static func from_dict(data: Dictionary) -> SandboxSettings:
	var settings := SandboxSettings.new()
	settings.world_seed = int(data.get("world_seed", settings.world_seed))
	settings.loot_amount = clampf(data.get("loot_amount", 1.0), 0.25, 2.0)
	settings.zombie_amount = clampf(data.get("zombie_amount", 1.0), 0.0, 2.0)
	settings.zombie_maximum = clampi(int(data.get("zombie_maximum", settings.zombie_maximum)), 0, 200)
	settings.zombie_toughness = clampf(data.get("zombie_toughness", 1.0), 0.5, 2.0)
	settings.day_minutes = clampf(data.get("day_minutes", 60.0), 5.0, 1440.0)
	settings.cold = clampf(data.get("cold", 1.0), 0.0, 2.0)
	settings.needs_rate = clampf(data.get("needs_rate", 1.0), 0.0, 2.0)
	settings.hordes = clampf(data.get("hordes", 1.0), 0.0, 2.0)             # new in 0.7.5
	settings.renewal = clampf(data.get("renewal", 1.0), 0.0, 2.0)
	return settings
