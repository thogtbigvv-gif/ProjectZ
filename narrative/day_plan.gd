class_name DayPlan
extends Node
## What he sets himself for the day: three things every morning, chosen by how things stand, out of
## "plans" in data/story/story.json. Whatever cannot wait comes on top: a horde that is on its way,
## a crate from the air, what the neighbour has asked for. Nothing is lost by leaving a plan
## undone; tomorrow is another day. Doing them teaches him something and keeps spirits up.

## Something new to do: in the morning, or because something has happened.
signal planned(entries: Array[Entry])
signal finished(entry: Entry)
## All three of a morning.
signal day_well_spent

const NUMBER := 3
## One of them is always about her or about the house: that is what he does the others for.
const FOR_HOME: Array[StringName] = [&"nomin", &"home", &"house", &"warm"]
## Before that nobody makes plans.
const FROM_HOUR := 6.0
## The first day has the story's own.
const FROM_DAY := 2
const FOR_ALL_THREE: Array[String] = ["count good_days", "joy 4", "bond 1", "remark day_well_spent"]
const LOOK_SECONDS := 0.5
const HORDE := &"horde"
const CRATE := &"crate"
const ERRAND := &"errand"


## One line of the list.
class Entry:
	var id: StringName
	## Already translated: what, and how or why.
	var text: String
	var about: String
	var number := 0.0
	var goal := 1.0
	var is_done := false
	var is_urgent := false


	func get_progress() -> float:
		return 1.0 if is_done else clampf(number / goal, 0.0, 1.0)


	## "Chop wood  3/8", or without numbers if there is only one of it.
	func get_line() -> String:
		return text if goal <= 1.0 else "%s  %d/%d" % [text, mini(floori(number + 0.001), roundi(goal)), roundi(goal)]


## Plan ID -> whether it is done, of this day.
var plans: Dictionary[StringName, bool] = {}
## As get_entries() was a moment ago, for the interface.
var entries: Array[Entry] = []
var is_paused := false
var rng := RandomNumberGenerator.new()

var _until_look := 0.0
var _day := 0
## Plan ID -> the day it was last chosen on.
var _last: Dictionary[StringName, int] = {}
## IDs of the urgent ones that he knows of.
var _known: Array[StringName] = []


func _ready() -> void:
	add_to_group(&"day_plan")
	rng.randomize()


func _process(delta: float) -> void:
	_until_look -= delta
	if _until_look <= 0.0:
		_until_look = LOOK_SECONDS
		look()


## The plans of the running session, or null, as in small tests.
static func find(node: Node) -> DayPlan:
	return node.get_tree().get_first_node_in_group(&"day_plan") as DayPlan


## What cannot wait first, then the others in the order in which they were chosen.
func get_entries() -> Array[Entry]:
	var result: Array[Entry] = []
	var story := Story.find(self)
	if story == null or story.chapter == 0:
		return result
	var facts := Facts.of(self)
	if facts.get_value("horde") != "quiet":
		result.append(_make_urgent(HORDE, tr("PLAN_HORDE")))
	if facts.get_value("crate"):
		result.append(_make_urgent(CRATE, tr("PLAN_CRATE")))
	var errand := Neighbour.get_errand(story)
	if not errand.is_empty():
		result.append(_make_urgent(ERRAND, tr("PLAN_ERRAND") % ["%d x %s" % [errand[1], tr(ItemDatabase.get_item(errand[0]).name_key)]]))
	for id in plans:
		var plan := StoryBook.find_plan(id)
		var entry := Entry.new()
		entry.id = id
		entry.text = tr(plan.text)
		entry.about = tr(plan.text + "_TEXT")
		entry.goal = plan.goal
		entry.is_done = plans[id]
		entry.number = plan.goal if entry.is_done else float(facts.get_value(plan.fact))
		result.append(entry)
	return result


## The next thing to do, or null.
func get_next() -> Entry:
	for entry in entries:
		if not entry.is_done:
			return entry
	return null


func count_done() -> int:
	return plans.values().count(true)


## A look at how far he is, and in the morning at what there is to do.
func look() -> void:
	var story := Story.find(self)
	if is_paused or story == null or story.is_paused or story.chapter == 0:
		entries.clear()
		return
	var player := get_tree().get_first_node_in_group(&"player") as Player
	var clock := GameClock.find(self)
	if player == null or clock == null or not player.is_alive() or player.sleep.is_active():
		return
	var day := DeedsComponent.get_day(self)
	if day != _day and clock.day >= FROM_DAY and clock.hour >= FROM_HOUR:
		_day = day
		_choose()
		planned.emit(get_entries())
	entries = get_entries()
	for entry in entries:
		if not entry.is_urgent and not entry.is_done and entry.number >= entry.goal:
			_finish(entry)
	var urgent := entries.filter(func(entry: Entry) -> bool: return entry.is_urgent)
	var news: Array[Entry] = []
	news.assign(urgent.filter(func(entry: Entry) -> bool: return entry.id not in _known))
	_known.assign(urgent.map(func(entry: Entry) -> StringName: return entry.id))
	if not news.is_empty():
		planned.emit(news)


func _finish(entry: Entry) -> void:
	plans[entry.id] = true
	entry.is_done = true
	finished.emit(entry)
	var story := Story.find(self)
	story.run(StoryBook.find_plan(entry.id).does)
	if count_done() == plans.size():
		story.run(FOR_ALL_THREE)
		day_well_spent.emit()


## Three that make sense today, of different kinds, those he has not had for long first.
func _choose() -> void:
	plans.clear()
	var facts := Facts.of(self)
	var open := StoryBook.get_plans().filter(func(plan: StoryBook.Plan) -> bool:
		return Conditions.are_met(plan.when, facts) and float(facts.get_value(plan.fact)) < plan.goal)
	var weights: Dictionary[StoryBook.Plan, float] = {}
	for plan: StoryBook.Plan in open:
		weights[plan] = plan.weight * clampf(float(_day - _last.get(plan.id, _day - 9)) - 0.6, 0.15, 5.0) * rng.randf_range(0.6, 1.4)
	open.sort_custom(func(a: StoryBook.Plan, b: StoryBook.Plan) -> bool: return weights[a] > weights[b])
	var first := open.find_custom(func(plan: StoryBook.Plan) -> bool: return plan.kind in FOR_HOME)
	if first > 0:
		open.push_front(open.pop_at(first))
	var kinds: Array[StringName] = []
	for plan: StoryBook.Plan in open:
		if plans.size() < NUMBER and plan.kind not in kinds:
			kinds.append(plan.kind)
			plans[plan.id] = false
			_last[plan.id] = _day


func _make_urgent(id: StringName, text: String) -> Entry:
	var entry := Entry.new()
	entry.id = id
	entry.text = text
	entry.about = tr("PLAN_%s_TEXT" % id.to_upper())
	entry.is_urgent = true
	return entry


# --- saved games -----------------------------------------------------------------------------------------

func save_state() -> Dictionary:
	return {day = _day, plans = plans.duplicate(), last = _last.duplicate(), known = _known.duplicate()}


func load_state(state: Dictionary) -> void:
	entries.clear()
	_until_look = 0.0
	_day = int(state.get("day", 0))
	plans.clear()
	_last.clear()
	_known.clear()
	var saved: Dictionary = state.get("plans", {})
	for id: String in saved:
		if StoryBook.find_plan(StringName(id)) != null:      # one that is no longer in the game is no plan
			plans[StringName(id)] = bool(saved[id])
	var last: Dictionary = state.get("last", {})
	for id: String in last:
		_last[StringName(id)] = int(last[id])
	for id: Variant in state.get("known", []):
		_known.append(StringName(str(id)))
