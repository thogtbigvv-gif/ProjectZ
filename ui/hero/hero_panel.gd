class_name HeroPanel
extends ListPanel
## Temuulen himself: how he is, what he wants to do today, what he has become good at, and what
## he has done so far.

const TODAY := &"today"
const WINTER := &"winter"
const SKILLS := &"skills"
const READY_ICONS: Dictionary[StringName, StringName] = {&"food": &"food", &"firewood": &"material", &"house": &"shield", &"warmth": &"warmth", &"supplies": &"medical", &"nomin": &"child"}
const DEEDS := &"deeds"
const BOOKS := &"books"

var day_plan: DayPlan

var _face: HeroFace
var _about: Label
## Who he is: his face, and beside it a few words.
var _card: PanelContainer
var _skill_view: SkillView
## Skills he has got better at since one has looked at them, and the level they had before.
var _news: Dictionary[StringName, int] = {}


func _ready() -> void:
	super()
	_card = PanelContainer.new()
	_card.theme_type_variation = &"Well"
	_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override(&"separation", 8)
	_face = HeroFace.new()
	_about = Label.new()
	_about.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_about.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_about.theme_type_variation = &"Dim"
	row.add_child(_face)
	row.add_child(_about)
	_card.add_child(row)
	_left.add_child(_card)
	_left.move_child(_card, 0)
	_skill_view = SkillView.new()
	_skill_view.hide()
	_side.add_child(_skill_view)


func bind(player: Player) -> void:
	super(player)
	_news.clear()
	player.skills.learned.connect(func(skill: Skill, level: int) -> void:
		_news[skill.id] = mini(_news.get(skill.id, level - 1), level - 1))


## A second time closes it.
func open() -> void:
	_open_at(_player)


func set_touch(enabled: bool) -> void:
	_face.set_size_factor(2 if enabled else 1)
	_card.reparent(_side if enabled else _left)           # under a finger the list needs the room
	_card.get_parent().move_child(_card, 0)
	super(enabled)


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed(&"self") or event.is_echo() or _player == null or not _player.is_alive() or get_tree().paused or _player.sleep.is_active():
		return
	open()
	get_viewport().set_input_as_handled()


func _get_title() -> String:
	return tr("SPEAKER_HIM")


func _get_pages() -> Dictionary[StringName, String]:
	var pages: Dictionary[StringName, String] = {TODAY: tr("PAGE_TODAY")}
	if _has_winter():
		pages[WINTER] = tr("PAGE_WINTER")
	return pages.merged({SKILLS: tr("PAGE_SKILLS"), BOOKS: tr("PAGE_BOOKS"), DEEDS: tr("PAGE_DEEDS")})


## As long as there is something to prepare for, or to get through.
func _has_winter() -> bool:
	var season := Season.find(self)
	return season != null and not season.is_paused and season.phase != Season.Phase.THAW


func _get_summary() -> Array[Condition.Line]:
	match _tab:
		DEEDS: return [Condition.Line.new(tr("DEEDS_SUMMARY"))]
		BOOKS: return [Condition.Line.new(tr("BOOKS_SUMMARY"))]
		WINTER: return [Condition.Line.new(tr("WINTER_SUMMARY_SHUT" if Season.find(self).is_shut_in() else "WINTER_SUMMARY"))]
	return Condition.get_summary(_player) if _touch else Condition.get_report(_player)


func _refresh() -> void:
	super()
	if not is_instance_valid(_thing):
		return
	_face.expression = HeroReport.get_expression(_player)
	var clock := GameClock.find(self)
	_about.text = "\n".join(PackedStringArray([tr("HERO_AGE"), tr("HERO_DAY") % (clock.day if clock != null else 1), tr("HERO_LEVELS") % _count_levels()]))


func _count_levels() -> int:
	return Skill.get_all().reduce(func(sum: int, skill: Skill) -> int: return sum + _player.skills.get_level(skill.id), 0)


func _get_entries() -> Array[Entry]:
	match _tab:
		SKILLS: return _get_skills()
		DEEDS: return _get_deeds()
		BOOKS: return _get_books()
		WINTER: return _get_winter()
	return _get_plans()


func _get_plans() -> Array[Entry]:
	var result: Array[Entry] = []
	var entries := day_plan.get_entries() if day_plan != null else [] as Array[DayPlan.Entry]
	for plan in entries:
		var entry := Entry.new(plan.id, plan.text)
		entry.icon = Mark.get_texture(&"check" if plan.is_done else &"eye" if plan.is_urgent else &"snow" if plan.is_goal else &"tool")
		entry.is_dim = plan.is_done
		if plan.goal > 1.0:
			entry.aside = "%d %%" % floori(plan.get_progress() * 100.0) if plan.is_share else "%d/%d" % [mini(floori(plan.number + 0.001), roundi(plan.goal)), roundi(plan.goal)]
			entry.progress = plan.get_progress()
		entry.section = tr("PLANS_URGENT") if plan.is_urgent else tr("PLANS_GOAL") if plan.is_goal else "%s  %d/%d" % [tr("PLANS_TODAY"), day_plan.count_done(), day_plan.plans.size()]
		entry.lines = [Condition.Line.new(plan.about), Condition.Line.new(tr("PLAN_DONE" if plan.is_done else "PLAN_URGENT" if plan.is_urgent else "PLAN_OPEN"))]
		result.append(entry)
	if result.is_empty():
		var nothing := Entry.new("nothing", tr("PLANS_NONE"))
		nothing.is_dim = true
		nothing.lines = [Condition.Line.new(tr("PLANS_NONE_TEXT"))]
		result.append(nothing)
	return result


## The six parts of Readiness: how far each of them has got, and what is missing.
func _get_winter() -> Array[Entry]:
	var result: Array[Entry] = []
	var parts := Readiness.get_parts(self)
	var season := Season.find(self)
	var heading := "%s · %s" % [Readiness.get_countdown(season), tr("WINTER_LASTS" if season.is_shut_in() else "WINTER_READY") % roundi(Readiness.get_total(parts) * 100.0)]
	for part in parts:
		var key := "READY_" + part.id.to_upper()
		var entry := Entry.new(part.id, tr(key))
		entry.icon = Mark.get_texture(READY_ICONS[part.id])
		entry.aside = part.number
		entry.progress = part.share
		entry.bar_color = UiStyle.GROWTH if part.get_level() == Condition.Level.FINE else UiStyle.color_of(part.get_level())
		entry.section = heading
		entry.lines = [Condition.Line.new(tr(key + "_TEXT"))]
		if part.missing.is_empty():
			entry.lines.append(Condition.Line.new(tr("WINTER_NOTHING_MISSING")))
		else:
			entry.lines.append(Condition.Line.new(tr("WINTER_MISSING"), part.get_level()))
			for thing in part.missing:
				entry.lines.append(Condition.Line.new("– " + thing))
		result.append(entry)
	return result


func _get_skills() -> Array[Entry]:
	var result: Array[Entry] = []
	for skill in Skill.get_all():
		var level := _player.skills.get_level(skill.id)
		var entry := Entry.new(skill.id, tr(skill.name_key))
		entry.icon = skill.icon
		entry.aside = "%d/%d" % [level, Skill.POINTS.size()]
		entry.progress = _player.skills.get_progress(skill)
		entry.bar_color = UiStyle.GROWTH
		var today := _player.skills.get_points_today(skill)
		entry.gain = SkillView.write_points(today) if today >= SkillView.LEAST else ""
		if _news.has(skill.id):
			entry.gain = tr("SKILL_NEW_LEVEL")
		entry.lines = [Condition.Line.new(tr(skill.about_key))]
		result.append(entry)
	return result


## Every book there is, those first that lie in reach: what its chapters are about, what each of them
## is good for, and where the others might be.
func _get_books() -> Array[Entry]:
	var here: Array[Entry] = []
	var elsewhere: Array[Entry] = []
	var known: Array[Entry] = []
	var stores := Stores.around(_player)
	for book in LessonProperties.get_all():
		var lesson := book.find(LessonProperties) as LessonProperties
		var read := _player.deeds.get_chapters(book)
		var entry := Entry.new(book.id, tr(book.name_key), _read.bind(book))
		entry.icon = book.get_small_icon()
		entry.aside = "%d/%d" % [read, lesson.chapters]
		entry.progress = _player.deeds.get_progress(book)
		entry.bar_color = UiStyle.GROWTH
		entry.lines = _get_chapters(book, lesson, read)
		if read >= lesson.chapters:
			entry.section = tr("BOOKS_READ")
			known.append(entry)
		elif stores.count(book.id) > 0:
			var problem := _player.sleep.get_reading_problem(book)
			entry.section = tr("BOOKS_HERE")
			entry.action = tr("BOOK_READ_ON") % [read + 1, GameClock.find(self).write_after(_player.sleep.get_minutes_to_read(book))]
			entry.is_dim = not problem.is_empty()
			entry.refusal = tr(problem)
			here.append(entry)
		else:
			entry.section = tr("BOOKS_ELSEWHERE")
			entry.is_dim = true
			entry.lines.push_front(Condition.Line.new(tr(lesson.where_key if not lesson.where_key.is_empty() else "BOOK_SOMEWHERE"), Condition.Level.FINE, &"eye"))
			elsewhere.append(entry)
	return here + elsewhere + known


func _get_chapters(book: ItemDefinition, lesson: LessonProperties, read: int) -> Array[Condition.Line]:
	var lines: Array[Condition.Line] = [Condition.Line.new(lesson.describe()[0])]
	var home := Home.find(self)
	for chapter in range(1, lesson.chapters + 1):
		var is_known := chapter <= read
		lines.append(Condition.Line.new("%d. %s" % [chapter, LessonProperties.get_title(book, chapter)], Condition.Level.FINE, &"check" if is_known else &"book", "" if is_known else tr("TIME_MINUTES") % roundi(lesson.chapter_minutes)))
		var opens := home.get_opened_by(book.id, chapter) if home != null else PackedStringArray()
		if not opens.is_empty():
			lines.append(Condition.Line.new("→ " + ", ".join(opens)))
	return lines


func _read(book: ItemDefinition) -> void:
	close()
	_player.sleep.read(book)


## Without having chosen anything one sees what he learns most today.
func _get_busiest() -> Skill:
	var all := Skill.get_all()
	return all.reduce(func(best: Skill, skill: Skill) -> Skill: return skill if _player.skills.get_points_today(skill) > _player.skills.get_points_today(best) + SkillView.LEAST else best, all[0])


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


## On a phone there is no room for his face as well once he talks about something. A skill has more
## to show than lines of text.
func _show_side() -> void:
	var is_skills := _tab == SKILLS
	if is_skills and _find(_chosen) == null:
		_chosen = _get_busiest().id
		for i in _rows.size():
			_rows[i].set_pressed_no_signal(_rows[i].visible and _entries[i].id == _chosen)
	super()
	_card.visible = not _touch or _chosen.is_empty()
	_skill_view.visible = is_skills
	_gap.visible = not is_skills
	if not is_skills:
		return
	_shown.hide()
	_words.hide()
	var skill := Skill.find(_chosen)
	_skill_view.show_skill(skill, _player, _side.custom_minimum_size.x, _news.get(skill.id, Skill.POINTS.size()))
	if is_open():
		_news.erase(skill.id)
