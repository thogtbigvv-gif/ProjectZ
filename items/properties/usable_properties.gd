@abstract
class_name UsableProperties
extends ItemProperties
## Something that is done with an item and takes a moment. One unit is used up, except for books.

@export var use_seconds := 1.5
## Translation key of the button and the progress text.
@export var action_key := "ACTION_USE"
@export var use_sound: StringName = &"rustle"
## What the body does meanwhile: one of PlayerAnimation.LEADS.
@export var posture: StringName = &"work"
