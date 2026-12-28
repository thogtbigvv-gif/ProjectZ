class_name SandboxSettings
extends Resource
## The rules of one playthrough, chosen when it starts and saved with it.

## The running game's settings. Always set; tests and Main replace it.
static var active := SandboxSettings.new()

## 32 bit, so that it survives JSON, which stores numbers as doubles.
@export var world_seed := 1990
@export_range(0.25, 2.0) var loot_amount := 1.0
@export_range(0.0, 2.0) var zombie_amount := 1.0
@export_range(0.5, 2.0) var zombie_toughness := 1.0
## Speed of hunger and thirst. 0 switches them off.
@export_range(0.0, 2.0) var needs_rate := 1.0


## The same for everybody who plays with this seed, different for every `id`.
func seed_for(id: String) -> int:
	return hash("%d/%s" % [world_seed, id])
