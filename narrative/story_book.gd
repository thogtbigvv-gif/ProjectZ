class_name StoryBook
extends RefCounted
## The chapters, what is on his mind in each of them, and the small things that happen on the
## way, read from data/story/story.json. More of the story is more entries in that file.

const FILE := "res://data/story/story.json"


class Objective:
	var id: StringName
	var chapter := 0
	## Translation key.
	var text: String
	## When it comes to his mind, and when it is off it again. See Conditions.
	var when := []
	var done := []
	## It can still come up after its chapter, because there is no hurry about it.
	var is_lasting := false
	## Nothing one could do from the house: nobody thinks of it as long as the door is shut.
	var is_outside := false
	## See Story.run().
	var does: Array[String] = []


class Chapter:
	var number := 0
	var title: String
	## Shown one after the other on the title card.
	var pages: Array[String] = []
	## When it begins.
	var when := []
	## Winter does not wait for him: it begins whatever chapter it was before.
	var is_from_any := false
	var does: Array[String] = []


class Event:
	var id: StringName
	var when := []
	## Chance per game hour that it happens while the conditions are met. 1 = at once.
	var chance := 1.0
	## Game hours before it may happen again, or 0 if it happens only once.
	var again_hours := 0.0
	var does: Array[String] = []


## Something he may set himself for a day. See DayPlan.
class Plan:
	var id: StringName
	## Translation key.
	var text: String
	## Of one kind there is only one a day.
	var kind: StringName
	var when := []
	## What is counted, see Facts, and how much of it is enough.
	var fact: String
	var goal := 1.0
	## The larger, the sooner it is chosen.
	var weight := 1.0
	## As with objectives.
	var is_outside := false
	var does: Array[String] = []


## What a day of the week before the great cold is for. See DayPlan.
class Goal:
	var id: StringName
	## Translation key. What it is good for is the same with "_TEXT".
	var text: String
	## The day it belongs to, or 0: for a day whose own is done already.
	var day := 0
	## The part of Readiness it helps with.
	var part: StringName
	var fact: String
	var goal := 1.0
	var does: Array[String] = []


static var _chapters: Array[Chapter] = []
static var _plans: Array[Plan] = []
static var _goals: Array[Goal] = []
static var _objectives: Array[Objective] = []
static var _cards: Dictionary = {}
static var _events: Array[Event] = []


static func get_chapters() -> Array[Chapter]:
	_read()
	return _chapters


static func get_objectives() -> Array[Objective]:
	_read()
	return _objectives


static func get_events() -> Array[Event]:
	_read()
	return _events


static func get_plans() -> Array[Plan]:
	_read()
	return _plans


static func get_goals() -> Array[Goal]:
	_read()
	return _goals


static func find_goal(id: StringName) -> Goal:
	for goal in get_goals():
		if goal.id == id:
			return goal
	return null


static func find_plan(id: StringName) -> Plan:
	for plan in get_plans():
		if plan.id == id:
			return plan
	return null


static func find_chapter(number: int) -> Chapter:
	for chapter in get_chapters():
		if chapter.number == number:
			return chapter
	return null


## Everything that was told up to a chapter, to be read again.
static func get_pages_until(number: int) -> Array[String]:
	var pages: Array[String] = []
	for chapter in get_chapters():
		if chapter.number <= number:
			pages.append_array(chapter.pages)
	return pages


## Pages of a card that belongs to no chapter.
static func get_card(id: String) -> Array[String]:
	_read()
	var pages: Array[String] = []
	pages.assign(_cards[id])
	return pages


static func _read() -> void:
	if not _chapters.is_empty():
		return
	var data: Dictionary = (load(FILE) as JSON).data
	_cards = data.cards
	for entry: Dictionary in data.chapters:
		var chapter := Chapter.new()
		chapter.number = int(entry.number)
		chapter.title = entry.title
		chapter.pages.assign(entry.pages)
		chapter.when = entry.get("when", [])
		chapter.is_from_any = entry.get("from_any", false)
		chapter.does.assign(entry.get("does", []))
		_chapters.append(chapter)
	for entry: Dictionary in data.objectives:
		var objective := Objective.new()
		objective.id = StringName(entry.id)
		objective.chapter = int(entry.chapter)
		objective.text = "OBJECTIVE_" + (entry.id as String).to_upper()
		objective.when = entry.get("when", [])
		objective.done = entry.get("done", [])
		objective.is_lasting = entry.get("lasting", false)
		objective.is_outside = entry.get("outside", false)
		objective.does.assign(entry.get("does", []))
		_objectives.append(objective)
	for entry: Dictionary in data.plans:
		var plan := Plan.new()
		plan.id = StringName(entry.id)
		plan.text = "PLAN_" + (entry.id as String).to_upper()
		plan.kind = StringName(entry.get("kind", entry.id))
		plan.when = entry.get("when", [])
		plan.fact = entry.goal[0]
		plan.goal = float(entry.goal[1])
		plan.weight = entry.get("weight", 1.0)
		plan.is_outside = entry.get("outside", false)
		plan.does.assign(entry.get("does", []))
		_plans.append(plan)
	for entry: Dictionary in data.goals:
		var goal := Goal.new()
		goal.id = StringName(entry.id)
		goal.text = "GOAL_" + (entry.id as String).to_upper()
		goal.day = int(entry.get("day", 0))
		goal.part = StringName(entry.part)
		goal.fact = entry.goal[0]
		goal.goal = float(entry.goal[1])
		goal.does.assign(entry.get("does", []))
		_goals.append(goal)
	for entry: Dictionary in data.events:
		var event := Event.new()
		event.id = StringName(entry.id)
		event.when = entry.get("when", [])
		event.chance = entry.get("chance", 1.0)
		event.again_hours = entry.get("again", 0.0)
		event.does.assign(entry.get("does", []))
		_events.append(event)
