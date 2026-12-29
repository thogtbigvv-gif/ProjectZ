class_name DialogueBook
extends RefCounted
## All lines of the game by topic, and which of them were said lately. More lines are more
## entries in data/story/lines.json with their texts in locale/story.csv; nothing in here
## knows what they are about.

const FILE := "res://data/story/lines.json"

static var _topics: Dictionary[StringName, Array] = {}

## Line ID -> game minutes at which it was said last.
var said: Dictionary[String, float] = {}
var rng := RandomNumberGenerator.new()


static func get_topics() -> Dictionary[StringName, Array]:
	if _topics.is_empty():
		for data: Dictionary in (load(FILE) as JSON).data:
			var line := DialogueLine.from_dict(data)
			if not _topics.has(line.topic):
				_topics[line.topic] = []
			_topics[line.topic].append(line)
	return _topics


## A line about `topic` that fits, or null. The more a line asks for, the better it fits: it
## is preferred to those that can always be said. Said lines rest for a while; if all of them
## do, the one that was said longest ago is due, unless `may_repeat` is false.
func pick(topic: StringName, facts: Facts, minutes: float, may_repeat := true) -> DialogueLine:
	var fitting: Array[DialogueLine] = []
	var resting: Array[DialogueLine] = []
	for line: DialogueLine in get_topics().get(topic, []):
		if line.is_once and said.has(line.id) or not Conditions.are_met(line.when, facts):
			continue
		(resting if said.has(line.id) and minutes - said[line.id] < line.rest_hours * 60.0 else fitting).append(line)
	if fitting.is_empty():
		if resting.is_empty() or not may_repeat:
			return null
		resting.sort_custom(func(a: DialogueLine, b: DialogueLine) -> bool: return said[a.id] < said[b.id])
		return resting[0]
	if fitting.any(func(line: DialogueLine) -> bool: return line.is_urgent):
		fitting = fitting.filter(func(line: DialogueLine) -> bool: return line.is_urgent)
	return fitting[rng.rand_weighted(PackedFloat32Array(fitting.map(func(line: DialogueLine) -> float: return line.weight * (1.0 + 1.5 * line.when.size()))))]


## True if nothing about it was said lately.
func is_rested(topic: StringName, minutes: float) -> bool:
	return get_topics().get(topic, []).all(func(line: DialogueLine) -> bool:
		return not said.has(line.id) or minutes - said[line.id] >= line.rest_hours * 60.0)


func remember(line: DialogueLine, minutes: float) -> void:
	said[line.id] = minutes


func save_state() -> Dictionary:
	return said.duplicate()


func load_state(state: Dictionary) -> void:
	said.clear()
	for id: String in state:
		said[id] = float(state[id])
