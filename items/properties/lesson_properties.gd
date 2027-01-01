class_name LessonProperties
extends UsableProperties
## A book one learns something from. It stays what it is, but nobody learns the same thing twice.

## Skill.id
@export var skill: StringName
## As much as so many deeds would have taught him.
@export var points := 40.0
## Where one might find it: what he remembers of whoever owned it. May be empty.
@export var where_key := ""


func _init() -> void:
	action_key = "ACTION_READ"
	use_seconds = 14.0
	use_sound = &"paper"
	posture = &"sit"


func describe() -> PackedStringArray:
	return PackedStringArray([TranslationServer.translate("STAT_TEACHES") % TranslationServer.translate(Skill.find(skill).name_key)])
