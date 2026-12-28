class_name GiftProperties
extends ItemProperties
## Something that makes a child happy: a toy, crayons, a book. She keeps it.

## What her day is made of because of it: "play", "draw" or "read".
@export var activity: StringName = &"play"
## Happiness when she gets it.
@export var joy := 25.0
## Something to hold on to at night. She is less afraid with it.
@export var comfort := 0.0


func describe() -> PackedStringArray:
	return PackedStringArray([TranslationServer.translate("STAT_GIFT")])
