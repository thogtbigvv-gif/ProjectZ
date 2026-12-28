class_name SpawnPoint
extends Marker2D
## Where a zombie appears when the session starts.

## Stable ID, written by the bakers and handed on to the zombie. See EntityId.
@export var entity_id: StringName
@export var config: ZombieConfig
## Used only if the sandbox setting `zombie_amount` is at least this.
@export var from_amount := 0.0


func is_wanted() -> bool:
	return SandboxSettings.active.zombie_amount >= from_amount
