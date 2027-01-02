class_name DialogueLine
extends RefCounted
## Something that can be said: one or more texts, when they fit, and what may be answered.
## See DialogueBook.

## One answer of the player.
class Choice:
	## Translation key of what he says.
	var text: String
	## What follows, as translation keys.
	var then: Array[String] = []
	## See Story.run().
	var does: Array[String] = []
	## Item ID -> number. What it takes, out of the bag and the cupboards. Nobody can say it without.
	var costs: Dictionary[StringName, int] = {}
	## See Conditions. Not there at all if it does not apply.
	var when := []

	## What is in her face when she has heard it, as far as it matters to her.
	func get_face() -> StringName:
		var joy := 0.0
		var fear := 0.0
		for effect in does:
			if effect.begins_with("joy "):
				joy += float(effect.get_slice(" ", 1))
			elif effect.begins_with("fear "):
				fear += float(effect.get_slice(" ", 1))
		return &"laugh" if joy >= 7.0 else &"happy" if joy >= 3.0 else &"sad" if joy < 0.0 else &"afraid" if fear > 0.0 else &"calm"


var id: String
var topic: StringName
## Translation keys, one after the other. Who speaks is in the name: see get_speaker().
var texts: Array[String] = []
## Her face meanwhile, see SisterFace. Empty = the way she is just now.
var face: StringName
## See Conditions.
var when := []
var weight := 1.0
## As long as it fits and is not resting, nothing else is said.
var is_urgent := false
## Game hours until it can be said again.
var rest_hours := 30.0
var is_once := false
var choices: Array[Choice] = []
## See Story.run().
var does: Array[String] = []


## Translation key of who says it, or empty for what is only thought or read.
static func get_speaker(text_key: String) -> String:
	for prefix: String in ["HER", "HIM", "RADIO", "NEIGHBOUR"]:
		if text_key.begins_with(prefix + "_"):
			return "SPEAKER_" + prefix
	return ""


static func from_dict(data: Dictionary) -> DialogueLine:
	var line := DialogueLine.new()
	line.id = data.id
	line.topic = StringName(data.topic)
	line.texts.assign(data.get("say", [data.id]))
	line.face = StringName(data.get("face", ""))
	line.when = data.get("when", [])
	line.weight = data.get("weight", 1.0)
	line.rest_hours = data.get("rest", 30.0)
	line.is_urgent = data.get("must", false)
	line.is_once = data.get("once", false)
	line.does.assign(data.get("does", []))
	for entry: Dictionary in data.get("choices", []):
		var choice := Choice.new()
		choice.text = entry.say
		choice.then.assign(entry.get("then", []))
		choice.does.assign(entry.get("does", []))
		choice.when = entry.get("when", [])
		for id: String in entry.get("costs", {}):
			choice.costs[StringName(id)] = int(entry.costs[id])
		line.choices.append(choice)
	return line
