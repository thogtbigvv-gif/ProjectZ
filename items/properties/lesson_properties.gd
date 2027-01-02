class_name LessonProperties
extends UsableProperties
## A book one learns something from. It stays what it is, but nobody learns the same thing twice.
##
## It is read chapter by chapter, and that takes hours of the day, see SleepComponent.read(). What a
## chapter is about stands in the texts "<name key>_CH1" and so on. What he can do once he knows it
## stands with the thing itself: HomeStep.book and Recipe.book.

## Skill.id
@export var skill: StringName
## As much as so many deeds would have taught him, for the whole book.
@export var points := 40.0
## Where one might find it: what he remembers of whoever owned it. May be empty.
@export var where_key := ""
@export_range(1, 6) var chapters := 3
## Minutes of the day that one chapter takes.
@export var chapter_minutes := 60.0


func _init() -> void:
	action_key = "ACTION_READ"
	use_sound = &"paper"
	posture = &"sit"


## Every book of this kind, in the order of their IDs.
static func get_all() -> Array[ItemDefinition]:
	var result: Array[ItemDefinition] = []
	for item: ItemDefinition in ItemDatabase.get_all().values():
		if item.find(LessonProperties) != null:
			result.append(item)
	result.sort_custom(func(a: ItemDefinition, b: ItemDefinition) -> bool: return String(a.id) < String(b.id))
	return result


func describe() -> PackedStringArray:
	return PackedStringArray([TranslationServer.translate("STAT_TEACHES") % TranslationServer.translate(Skill.find(skill).name_key)])


func get_minutes() -> float:
	return chapters * chapter_minutes


## What chapter `number` of `book` is about, already translated. They count from 1.
static func get_title(book: ItemDefinition, number: int) -> String:
	return TranslationServer.translate("%s_CH%d" % [book.name_key, number])
