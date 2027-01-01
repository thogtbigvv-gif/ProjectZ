class_name SkillsComponent
extends Node
## What he has become good at. Everything follows from his deeds, so there is nothing to save.
## Effects of the same kind add up; whoever does the work asks for them by name.

signal learned(skill: Skill, level: int)

## Effect -> how a level of it is written for the player.
const EFFECTS: Dictionary[StringName, String] = {
	&"stamina": "%+d", &"capacity": "%+.1f kg", &"chop": "%+d%%", &"hardy": "%+.1f °C",
	&"damage": "%+d%%", &"effort": "%+d%%", &"wear": "%+d%%", &"critical": "%+d%%",
	&"noise": "%+d%%", &"sneak": "%+d%%", &"search_time": "%+d%%", &"extra_find": "%+d%%",
	&"recovery": "%+d%%", &"footwork": "%+d%%", &"balance": "%+d%%", &"counter": "%+d%%", &"agility": "%+d%%",
	&"work_time": "%+d%%", &"quality": "%+d%%", &"healing": "%+d%%", &"extra_portion": "%+d%%", &"joy": "%+d%%",
}

## These are in the body, not in the head: they grow with every deed, not from level to level.
const GRADUAL: Array[StringName] = [&"recovery", &"footwork", &"balance", &"counter", &"agility"]

@export var deeds: DeedsComponent
@export var stamina: StaminaComponent
@export var inventory: InventoryComponent

var _levels: Dictionary[StringName, int] = {}
var _stamina_before := 0.0
var _capacity_before := 0.0


func _ready() -> void:
	_stamina_before = stamina.maximum
	_capacity_before = inventory.base_capacity_kg
	deeds.done.connect(_on_done)
	refresh()


func get_level(id: StringName) -> int:
	return _levels.get(id, 0)


func get_points(skill: Skill) -> float:
	var sum := 0.0
	for deed in skill.deeds:
		sum += deeds.get_total(deed) * skill.deeds[deed]
	return sum


## 0..1 of the way to the next level. 1 if there is none.
func get_progress(skill: Skill) -> float:
	var level := get_level(skill.id)
	if level >= Skill.POINTS.size():
		return 1.0
	var before := Skill.POINTS[level - 1] if level > 0 else 0.0
	return clampf((get_points(skill) - before) / (Skill.POINTS[level] - before), 0.0, 1.0)


## What he has of the way to the next level, and how long it is, both in points. The second is 0 if
## there is none.
func get_next_points(skill: Skill) -> Vector2:
	var level := get_level(skill.id)
	if level >= Skill.POINTS.size():
		return Vector2.ZERO
	var before := Skill.POINTS[level - 1] if level > 0 else 0.0
	return Vector2(maxf(get_points(skill) - before, 0.0), Skill.POINTS[level] - before)


## What he has learned since this morning.
func get_points_today(skill: Skill) -> float:
	var sum := 0.0
	for deed in skill.deeds:
		sum += deeds.get_today(deed) * skill.deeds[deed]
	return sum


## How far he has come with it, from 0 to 1, a little further with every deed.
func get_growth(id: StringName) -> float:
	var level := get_level(id)
	return 1.0 if level >= Skill.POINTS.size() else (level + get_progress(Skill.find(id))) / Skill.POINTS.size()


## What one skill is worth at the moment for one of its effects.
func get_value(skill: Skill, effect: StringName) -> float:
	return skill.effects[effect] * (get_growth(skill.id) * Skill.POINTS.size() if effect in GRADUAL else float(get_level(skill.id)))


## What all levels together are worth.
func get_bonus(effect: StringName) -> float:
	var sum := 0.0
	for skill in Skill.get_all():
		if skill.effects.has(effect):
			sum += get_value(skill, effect)
	return sum


## The same, to multiply with.
func get_factor(effect: StringName) -> float:
	return maxf(1.0 + get_bonus(effect), 0.0)


## "+15%", "+1.2 kg"
static func write(effect: StringName, value: float) -> String:
	var form := EFFECTS[effect]
	return form % (roundi(value * 100.0) if form.ends_with("%%") else value)


## Counts again. Without a word about it, as after loading.
func refresh() -> void:
	for skill in Skill.get_all():
		_levels[skill.id] = Skill.get_level_for(get_points(skill))
	_apply()


func _on_done(deed: StringName, _amount: float) -> void:
	for skill in Skill.get_all():
		if not skill.deeds.has(deed):
			continue
		var level := Skill.get_level_for(get_points(skill))
		if level > get_level(skill.id):
			_levels[skill.id] = level
			_apply()
			learned.emit(skill, level)


func _apply() -> void:
	var share := stamina.current / stamina.maximum
	stamina.maximum = _stamina_before + get_bonus(&"stamina")
	stamina.restore(stamina.maximum * share, stamina.is_exhausted)
	inventory.set_base_capacity(_capacity_before + get_bonus(&"capacity"))
