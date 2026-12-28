class_name Interactable
extends Area2D
## Marks something the player can use. The owner reacts to `interacted`; the
## player never needs to know what kind of object it is.

signal interacted(by: Node2D)

## Translation key shown in the prompt, e.g. "ACTION_OPEN_DOOR".
@export var prompt_key := "ACTION_USE"
@export var enabled := true
## How tall it is on the screen, unless it is part of a Prop, which knows that itself.
@export var label_height := 18.0


func _init() -> void:
	collision_layer = CollisionLayers.INTERACTABLE
	collision_mask = 0
	monitoring = false


## What using it does right now, translated. Empty if it does nothing.
func get_action() -> String:
	return tr(prompt_key)


## What it is, and what there is to know about it.
func get_subject() -> String:
	return ""


## Both in one line.
func get_prompt() -> String:
	return "  ".join(PackedStringArray([get_action(), get_subject()])).strip_edges()


## True if it is not worth another look.
func is_spent() -> bool:
	return false


## Where a label above it belongs, in global coordinates.
func get_label_point() -> Vector2:
	var prop := get_parent() as Prop
	if prop != null and prop.cover_rect.has_area():
		return prop.to_global(Vector2(prop.cover_rect.get_center().x, prop.cover_rect.position.y))
	return global_position - Vector2(0, label_height)


func interact(by: Node2D) -> void:
	if enabled:
		interacted.emit(by)
