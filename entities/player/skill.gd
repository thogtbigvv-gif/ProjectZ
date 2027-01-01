class_name Skill
extends Resource
## Something he gets better at by doing it. A new one is a file in data/skills/: what counts
## towards it, and what every level is worth. Nobody hands out points.

const FOLDER := "res://data/skills/"
## Points for level 1, 2, 3 ... The first one comes within a day or two.
const POINTS: Array[float] = [20.0, 60.0, 140.0, 280.0, 500.0]

## Written into save files through the deeds only, see DeedsComponent.
@export var id: StringName
@export var name_key := ""
## What makes him better at it.
@export var text_key := ""
@export var icon: Texture2D
@export var order := 0
## Deed -> points for each.
@export var deeds: Dictionary[StringName, float] = {}
## What a level is worth, see SkillsComponent.EFFECTS.
@export var effects: Dictionary[StringName, float] = {}
## Level -> what he can do from then on that he could not do before, as a translation key.
@export var milestones: Dictionary[int, String] = {}

static var _all: Array[Skill] = []


static func get_all() -> Array[Skill]:
	if _all.is_empty():
		for file in ResourceLoader.list_directory(FOLDER):
			_all.append(load(FOLDER + file) as Skill)
		_all.sort_custom(func(a: Skill, b: Skill) -> bool: return a.order < b.order)
	return _all


static func find(skill_id: StringName) -> Skill:
	for skill in get_all():
		if skill.id == skill_id:
			return skill
	return null


static func get_level_for(points: float) -> int:
	var level := 0
	while level < POINTS.size() and points >= POINTS[level]:
		level += 1
	return level
