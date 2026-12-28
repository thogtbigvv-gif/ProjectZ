class_name Memento
extends Interactable
## Something in the house that has a story: a photograph, the telephone, a coat nobody wears.
## What there is to think about it is up to Story, and changes as time goes on.

## Lines about it have the topic "look_<id>".
@export var id: StringName
@export var name_key := ""


func _init() -> void:
	super()
	prompt_key = "ACTION_LOOK_AT"


func _ready() -> void:
	add_to_group(&"mementos")


func get_subject() -> String:
	return tr(name_key)


func interact(by: Node2D) -> void:
	super(by)
	var story := Story.find(self)
	if enabled and story != null and by is Player:
		story.look_at(self, by as Player)
