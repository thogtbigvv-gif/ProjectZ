class_name SpawnPoint
extends Marker2D
## Where a zombie stands when a game starts, or may turn up later. See Population.

## Stable ID, written by the bakers and handed on to the zombie. See EntityId.
@export var entity_id: StringName
@export var config: ZombieConfig
## Used only if the sandbox setting `zombie_amount` is at least this.
@export var from_amount := 0.0
## False: nobody is here at first. It is a place for those who come later.
@export var is_start := true


func is_wanted() -> bool:
	return is_start and SandboxSettings.active.zombie_amount >= from_amount
