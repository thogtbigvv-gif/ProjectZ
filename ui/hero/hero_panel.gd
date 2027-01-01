class_name HeroPanel
extends ListPanel
## Temuulen himself: how he is, what he wants to do today, what he has become good at, and what
## he has done so far.

const TODAY := &"today"
const SKILLS := &"skills"
const DEEDS := &"deeds"

var day_plan: DayPlan

var _face: HeroFace
var _about: Label
var _top: HBoxContainer


func _ready() -> void:
	super()
	_top = HBoxContainer.new()
	_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_top.add_theme_constant_override(&"separation", 8)
	_face = HeroFace.new()
	_about = Label.new()
	_about.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_about.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_about.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_top.add_child(_face)
	_top.add_child(_about)
	_side.add_child(_top)
	_side.move_child(_top, 0)


## A second time closes it.
func open() -> void:
	_open_at(_player)


func set_touch(enabled: bool) -> void:
	_face.set_size_factor(2 if enabled else 1)
	super(enabled)


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed(&"self") or event.is_echo() or _player == null or not _player.is_alive() or get_tree().paused or _player.sleep.is_active():
		return
	open()
	get_viewport().set_input_as_handled()


func _get_title() -> String:
	return tr("SPEAKER_HIM")


func _get_pages() -> Dictionary[StringName, String]:
	return {TODAY: tr("PAGE_TODAY"), SKILLS: tr("PAGE_SKILLS"), DEEDS: tr("PAGE_DEEDS")}


func _get_summary() -> Array[Condition.Line]:
	match _tab:
		SKILLS: return [Condition.Line.new(tr("SKILLS_SUMMARY"))]
		DEEDS: return [Condition.Line.new(tr("DEEDS_SUMMARY"))]
	return Condition.get_summary(_player) if _touch else Condition.get_report(_player)


func _refresh() -> void:
	super()
	if not is_instance_valid(_thing):
		return
	_face.expression = HeroReport.get_expression(_player)
	var clock := GameClock.find(self)
	_about.text = tr("HERO_ABOUT") % [clock.day if clock != null else 1, _count_levels()]
	_top.visible = _chosen.is_empty() or not _touch        # on a phone the text needs the room


func _count_levels() -> int:
	return Skill.get_all().reduce(func(sum: int, skill: Skill) -> int: return sum + _player.skills.get_level(skill.id), 0)


func _get_entries() -> Array[Entry]:
	match _tab:
		SKILLS: return _get_skills()
		DEEDS: return _get_deeds()
	return _get_plans()


func _get_plans() -> Array[Entry]:
	var result: Array[Entry] = []
	var entries := day_plan.get_entries() if day_plan != null else [] as Array[DayPlan.Entry]
	for plan in entries:
		var entry := Entry.new(plan.id, plan.text)
		entry.icon = Mark.get_texture(&"check" if plan.is_done else &"eye" if plan.is_urgent else &"tool")
		entry.is_dim = plan.is_done
		if plan.goal > 1.0:
			entry.aside = "%d/%d" % [mini(floori(plan.number + 0.001), roundi(plan.goal)), roundi(plan.goal)]
			entry.progress = plan.get_progress()
		entry.section = tr("PLANS_URGENT") if plan.is_urgent else "%s  %d/%d" % [tr("PLANS_TODAY"), day_plan.count_done(), day_plan.plans.size()]
		entry.lines = [Condition.Line.new(plan.about), Condition.Line.new(tr("PLAN_DONE" if plan.is_done else "PLAN_URGENT" if plan.is_urgent else "PLAN_OPEN"))]
		result.append(entry)
	if result.is_empty():
		var nothing := Entry.new("nothing", tr("PLANS_NONE"))
		nothing.is_dim = true
		nothing.lines = [Condition.Line.new(tr("PLANS_NONE_TEXT"))]
		result.append(nothing)
	return result


func _get_skills() -> Array[Entry]:
	var result: Array[Entry] = []
	for skill in Skill.get_all():
		var level := _player.skills.get_level(skill.id)
		var entry := Entry.new(skill.id, tr(skill.name_key))
		entry.icon = skill.icon
		entry.aside = "%d/%d" % [level, Skill.POINTS.size()]
		entry.progress = _player.skills.get_progress(skill)
		entry.lines = [Condition.Line.new(tr(skill.text_key))]
		entry.lines.append_array(_get_abilities(skill, level))
		if level > 0:
			entry.lines.append(Condition.Line.new("%s: %s" % [tr("SKILL_NOW") % level, ", ".join(SkillsComponent.describe(skill, level))], Condition.Level.FINE, &"check"))
		if level < Skill.POINTS.size():
			var brings := tr(skill.milestones[level + 1]) if skill.milestones.has(level + 1) else ", ".join(SkillsComponent.describe(skill, level + 1))
			entry.lines.append(Condition.Line.new("%s: %s" % [tr("SKILL_NEXT") % (level + 1), brings], Condition.Level.FINE, &"better",
					"%d%%" % floori(entry.progress * 100.0)))
		else:
			entry.lines.append(Condition.Line.new(tr("SKILL_BEST"), Condition.Level.FINE, &"check"))
		result.append(entry)
	return result


## What his body can do by now. In a fight the state he is in counts as well.
func _get_abilities(skill: Skill, level: int) -> Array[Condition.Line]:
	var lines: Array[Condition.Line] = []
	var able := PackedStringArray()
	for from: int in skill.milestones:
		if from <= level:
			able.append(tr(skill.milestones[from]))
	if not able.is_empty():
		lines.append(Condition.Line.new(tr("SKILL_CAN") % "; ".join(able), Condition.Level.FINE, &"check"))
	var reasons := PackedStringArray()
	if level > 0 and skill.id == &"fight":
		for reason in _player.practice.get_reasons():
			reasons.append(tr(PracticeComponent.REASONS[reason]))
	if not reasons.is_empty():
		lines.append(Condition.Line.new(tr("SKILL_FORM") % ", ".join(reasons), Condition.Level.WARN, &"stamina"))
	return lines


func _get_deeds() -> Array[Entry]:
	var result: Array[Entry] = []
	for deed in HeroReport.DEEDS:
		var total := _player.deeds.get_total(deed)
		if total < 1.0:
			continue
		var entry := Entry.new(deed, tr("DEED_" + deed.to_upper()))
		entry.icon = Mark.get_texture(HeroReport.ICONS[deed])
		entry.aside = HeroReport.get_number(deed, total)
		entry.lines = [Condition.Line.new(tr("DEED_TOTAL") % entry.aside), Condition.Line.new(tr("DEED_TODAY") % HeroReport.get_number(deed, _player.deeds.get_today(deed)))]
		result.append(entry)
	if result.is_empty():
		var nothing := Entry.new("nothing", tr("DEEDS_NONE"))
		nothing.is_dim = true
		nothing.lines = [Condition.Line.new(tr("DEEDS_SUMMARY"))]
		result.append(nothing)
	return result


## On a phone there is no room for his face as well once he talks about something.
func _show_side() -> void:
	super()
	_top.visible = not _touch or _chosen.is_empty()
