class_name Memento
extends Interactable
## Something in the house that has a story: a photograph, the telephone, a coat nobody wears.
## What there is to think about it is up to Story, and changes as time goes on.

## See `hangs`.
const CATCHES_THE_EYE := -0.8

## Lines about it have the topic "look_<id>".
@export var id: StringName
@export var name_key := ""
## Hangs on the wall above something else that is nearer to the hand. It comes first as long as
## he has not thought about it lately; otherwise it could never be chosen.
@export var hangs := false


func _init() -> void:
	super()
	prompt_key = "ACTION_LOOK_AT"
	gesture = &"look"


func _ready() -> void:
	add_to_group(&"mementos")


func get_subject() -> String:
	return tr(name_key)


func get_reluctance() -> float:
	var story := Story.find(self) if hangs else null
	return CATCHES_THE_EYE if story != null and story.book.is_rested(StringName("look_" + id), story.get_minutes()) else reluctance


func interact(by: Node2D) -> void:
	super(by)
	var story := Story.find(self)
	if enabled and story != null and by is Player:
		story.look_at(self, by as Player)
