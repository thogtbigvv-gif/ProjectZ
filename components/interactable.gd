class_name Interactable
extends Area2D
## Marks something the player can use. The owner reacts to `interacted`; the
## player never needs to know what kind of object it is.

signal interacted(by: Node2D)

## Translation key shown in the prompt, e.g. "ACTION_OPEN_DOOR".
@export var prompt_key := "ACTION_USE"
@export var enabled := true


func _init() -> void:
	collision_layer = CollisionLayers.INTERACTABLE
	collision_mask = 0
	monitoring = false


## Translated text for the prompt.
func get_prompt() -> String:
	return tr(prompt_key)


func interact(by: Node2D) -> void:
	if enabled:
		interacted.emit(by)
