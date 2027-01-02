class_name GroundPile
extends Node2D
## Things somebody dropped, or that fell out of the sky or off a tree. Disappears once everything
## has been picked up.

signal emptied

var entity_id: StringName
## Empty for things that were dropped. See ItemDrops.KINDS.
var kind: StringName = &""

## Still in the air: nobody sees it or gets at it. A saved game finds it on the ground.
var is_falling := false:
	set(value):
		is_falling = value
		visible = not value
		container.enabled = not value

@onready var container: LootContainer = $Container


func _ready() -> void:
	add_to_group(&"ground_piles")
	if container.type.loot != null:
		container.interacted.connect(func(_by: Node2D) -> void:
			if not container.get_grid().changed.is_connected(_on_changed):
				watch())


## Something with contents of its own that he has not looked into yet.
func is_unopened() -> bool:
	return container.type.loot != null and not container.is_opened() and not is_queued_for_deletion()


## Call once it has contents. A crate is watched from the moment it is opened.
func watch() -> void:
	if container.type.loot == null or container.is_opened():
		container.get_grid().changed.connect(_on_changed)


func save_state() -> Dictionary:
	var state := {position = SaveFile.pack_point(global_position)}
	if not kind.is_empty():
		state.kind = String(kind)
	return state


func _on_changed() -> void:
	if container.get_grid().is_empty():
		container.enabled = false
		emptied.emit()
		queue_free()
