class_name SkillView
extends VBoxContainer
## One skill from close up: how good he is at it, how far it is to the next level, what makes him
## better at it, and what he has of it. Only shows; every number comes from SkillsComponent.

## How a row of the two lists is laid out: the values stand in columns.
const NOW_PC := 36.0
const NOW_TOUCH := 52.0
const NEXT_PC := 40.0
const NEXT_TOUCH := 56.0
const FRAME_PC := 30.0
const FRAME_TOUCH := 42.0
const BAR_PC := 5.0
const BAR_TOUCH := 7.0

## "+1.2 a km": deeds that are counted in metres or hours. Deed -> how many of them, and the text.
const RATES: Dictionary[StringName, Array] = {&"walk": [1000.0, "RATE_KM"], &"run": [1000.0, "RATE_KM"], &"sneak": [100.0, "RATE_100_M"], &"storm_hours": [1.0, "RATE_HOUR"]}

var _skill: Skill
var _pips := LevelPips.new()
var _mark := Mark.create(&"", UiStyle.TEXT)
var _frame := PanelContainer.new()
var _name := Label.new()
var _level := Label.new()
var _bar := StatBar.new()
var _points := Label.new()
var _to_go := Label.new()
var _today := HBoxContainer.new()
var _today_mark := Mark.create(&"better", UiStyle.GROWTH)
var _today_text := Label.new()
var _scroll := ScrollContainer.new()
var _list := VBoxContainer.new()
var _about := Label.new()
var _form := ReportLine.new()
var _rows: Array[Row] = []
var _next_row := 0
var _sections: Array[Section] = []
var _next_section := 0


## What it is, what it is worth, and what comes next or what it has brought today.
class Row extends HBoxContainer:
	var icon := Mark.create(&"")
	var title := Label.new()
	var now := Label.new()
	var next := Label.new()

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_theme_constant_override(&"separation", 5)
		icon.factor = 0.9
		title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		for label: Label in [now, next]:
			label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			label.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		icon.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		for part: Control in [icon, title, now, next]:
			add_child(part)


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_theme_constant_override(&"separation", 5)
	var head := HBoxContainer.new()
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_theme_constant_override(&"separation", 8)
	_frame.theme_type_variation = &"Well"
	_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mark.factor = 1.9
	_mark.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_frame.add_child(_mark)
	var words := VBoxContainer.new()
	words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	words.add_theme_constant_override(&"separation", 2)
	_name.theme_type_variation = &"Heading"
	_name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	var levels := HBoxContainer.new()
	levels.mouse_filter = Control.MOUSE_FILTER_IGNORE
	levels.add_theme_constant_override(&"separation", 7)
	_level.theme_type_variation = &"Small"
	levels.add_child(_pips)
	levels.add_child(_level)
	words.add_child(_name)
	words.add_child(levels)
	head.add_child(_frame)
	head.add_child(words)
	add_child(head)
	_bar.calm_color = UiStyle.GROWTH
	_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_bar)
	var numbers := HBoxContainer.new()
	numbers.mouse_filter = Control.MOUSE_FILTER_IGNORE
	numbers.add_theme_constant_override(&"separation", 6)
	_points.theme_type_variation = &"Strong"
	_to_go.theme_type_variation = &"Small"
	_to_go.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_to_go.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_today.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_today.add_theme_constant_override(&"separation", 3)
	_today_text.modulate = UiStyle.GROWTH
	_today_mark.factor = 0.8
	_today.add_child(_today_mark)
	_today.add_child(_today_text)
	for part: Control in [_points, _to_go, _today]:
		numbers.add_child(part)
	add_child(numbers)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_list.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override(&"separation", 3)
	_about.theme_type_variation = &"Dim"
	_about.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_list.add_child(_about)
	_list.add_child(_form)
	var margin := MarginContainer.new()                     # away from the scroll bar
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.add_theme_constant_override(&"margin_right", 4)
	margin.add_child(_list)
	_scroll.add_child(margin)
	add_child(_scroll)


## `seen` is the level one has seen here last: what is above it lights up.
func show_skill(skill: Skill, player: Player, width: float, seen: int) -> void:
	var skills := player.skills
	var level := skills.get_level(skill.id)
	var most := Skill.POINTS.size()
	if skill != _skill:
		_skill = skill
		_scroll.scroll_vertical = 0
	var side := FRAME_TOUCH if UiStyle.is_touch else FRAME_PC
	_frame.custom_minimum_size = Vector2(side, side)
	_mark.icon = StringName(skill.icon.resource_path.get_file().get_basename())
	_name.text = tr(skill.name_key)
	_level.text = tr("SKILL_LEVEL") % [level, most]
	_pips.show_level(level, most, skills.get_progress(skill))
	if level > seen:
		_pips.celebrate(seen)
	_bar.custom_minimum_size = Vector2(width, BAR_TOUCH if UiStyle.is_touch else BAR_PC)
	_bar.reset(skills.get_progress(skill))
	var need := skills.get_next_points(skill)
	_points.text = tr("SKILL_POINTS") % [floori(need.x), roundi(need.y)] if need.y > 0.0 else tr("SKILL_POINTS_ALL") % floori(skills.get_points(skill))
	_to_go.text = tr("SKILL_TO_LEVEL") % (level + 1) if need.y > 0.0 else tr("SKILL_TOP")
	var today := skills.get_points_today(skill)
	_today.visible = today >= LEAST
	_today_text.text = tr("SKILL_TODAY") % write_points(today)
	_about.custom_minimum_size.x = width - 14.0
	_about.text = tr(skill.about_key)
	_show_form(skill, player, level, width)
	_next_row = 0
	_next_section = 0
	_show_deeds(skill, player, width)
	_show_effects(skill, skills, level, width)
	for i in range(_next_row, _rows.size()):
		_rows[i].hide()
	for i in range(_next_section, _sections.size()):
		_sections[i].hide()


## What counts for less than this is not worth a word.
const LEAST := 0.05


## "+3", "+0.3"
static func write_points(points: float) -> String:
	return "+" + ("%.1f" % points).trim_suffix(".0")


## What he can do lies also in the state he is in.
func _show_form(skill: Skill, player: Player, level: int, width: float) -> void:
	var reasons := PackedStringArray()
	if level > 0 and skill.id == &"fight":
		for reason in player.practice.get_reasons():
			reasons.append(tr(PracticeComponent.REASONS[reason]))
	_form.visible = not reasons.is_empty()
	if _form.visible:
		_form.show_line(Condition.Line.new(tr("SKILL_FORM") % ", ".join(reasons), Condition.Level.WARN, &"stamina"), width - 14.0)


func _show_deeds(skill: Skill, player: Player, width: float) -> void:
	var is_any_active := skill.deeds.keys().any(func(deed: StringName) -> bool: return player.deeds.get_today(deed) * skill.deeds[deed] >= LEAST)
	_add_section("SKILL_GROWS_BY")
	for deed in skill.deeds:
		var is_taught := deed.begins_with("taught_")
		var rate := ""
		if RATES.has(deed):
			rate = tr(RATES[deed][1]) % write_points(skill.deeds[deed] * (RATES[deed][0] as float))
		elif not is_taught:
			rate = write_points(skill.deeds[deed])
		var today := player.deeds.get_today(deed) * skill.deeds[deed]
		var row := _add_row(HeroReport.ICONS.get(deed, &"mind"), tr("DEED_TAUGHT" if is_taught else "DEED_" + deed.to_upper()), width)
		var is_active := today >= LEAST
		row.icon.color = UiStyle.GROWTH if is_active else UiStyle.DIM
		row.title.modulate = UiStyle.TEXT if is_active else UiStyle.DIM
		row.now.text = rate
		row.now.modulate = UiStyle.TEXT if is_active else UiStyle.DIM
		row.next.text = tr("SKILL_TODAY_SHORT") % write_points(today) if is_active else ""
		row.next.visible = is_any_active
		row.next.modulate = UiStyle.GROWTH


func _show_effects(skill: Skill, skills: SkillsComponent, level: int, width: float) -> void:
	_add_section("SKILL_BRINGS")
	var is_best := level >= Skill.POINTS.size()
	for effect in skill.effects:
		var value := skills.get_value(skill, effect)
		var row := _add_row(&"check" if value != 0.0 else &"", tr("EFFECT_" + effect.to_upper()), width)
		row.icon.color = UiStyle.DIM
		row.title.modulate = UiStyle.DIM
		row.now.text = SkillsComponent.write(effect, value) if value != 0.0 else "–"
		row.now.modulate = UiStyle.TEXT
		row.next.text = "→ " + SkillsComponent.write(effect, skill.effects[effect] * (level + 1)) if not is_best else ""
		row.next.modulate = UiStyle.GROWTH
	for from: int in skill.milestones:
		var has_it := from <= level
		var row := _add_row(&"check" if has_it else &"shield", tr(skill.milestones[from]), width)
		row.icon.color = UiStyle.GROWTH if has_it else UiStyle.FAINT
		row.title.modulate = UiStyle.TEXT if has_it else UiStyle.FAINT
		row.now.text = ""
		row.next.text = "" if has_it else tr("SKILL_FROM") % from
		row.next.modulate = UiStyle.FAINT


func _add_section(key: String) -> void:
	if _next_section == _sections.size():
		_sections.append(Section.new())
		_list.add_child(_sections[-1])
	var section := _sections[_next_section]
	_next_section += 1
	section.text = tr(key)
	section.show()
	_list.move_child(section, 2 + _next_section - 1 + _next_row)


func _add_row(icon: StringName, text: String, width: float) -> Row:
	if _next_row == _rows.size():
		_rows.append(Row.new())
		_list.add_child(_rows[-1])
	var row := _rows[_next_row]
	_list.move_child(row, 2 + _next_section + _next_row)
	_next_row += 1
	row.show()
	row.next.show()
	row.icon.icon = icon if not icon.is_empty() else &"check"
	row.icon.modulate.a = 0.0 if icon.is_empty() else 1.0
	row.icon.row_height = row.title.get_line_height()
	row.now.custom_minimum_size.x = NOW_TOUCH if UiStyle.is_touch else NOW_PC
	row.next.custom_minimum_size.x = NEXT_TOUCH if UiStyle.is_touch else NEXT_PC
	row.title.text = text
	return row
