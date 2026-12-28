class_name UpgradePart
extends Node2D
## Something that is only there once an upgrade of the home has been built: a chest, felt on
## the wall, a trap in the yard. The bakers put these where the blueprint wants them.

## HomeUpgrade.id
@export var upgrade: StringName
## For upgrades with several steps: from which one on.
@export var from_level := 1
@export var scene: PackedScene
## Stable ID of what appears. See EntityId.
@export var entity_id: StringName

var thing: Node2D


func _init() -> void:
	y_sort_enabled = true
	add_to_group(&"upgrade_parts")


func show_level(level: int) -> void:
	if level >= from_level and thing == null:
		thing = scene.instantiate() as Node2D
		add_child(thing)
	elif level < from_level and thing != null:
		thing.queue_free()
		thing = null
