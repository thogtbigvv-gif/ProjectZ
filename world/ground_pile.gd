class_name GroundPile
extends Node2D
## Things somebody dropped. Disappears once everything has been picked up.

signal emptied

var entity_id: StringName

@onready var container: LootContainer = $Container


func _ready() -> void:
	add_to_group(&"ground_piles")


## Call once it has contents.
func watch() -> void:
	container.get_grid().changed.connect(_on_changed)


func save_state() -> Dictionary:
	return {position = SaveFile.pack_point(global_position)}


func _on_changed() -> void:
	if container.get_grid().is_empty():
		container.enabled = false
		emptied.emit()
		queue_free()
