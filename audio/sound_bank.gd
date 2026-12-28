class_name SoundBank
extends RefCounted
## All sound events by ID. Reads every resource in data/sounds/ on first use.

const FOLDER := "res://data/sounds/"

static var _events: Dictionary[StringName, SoundEvent] = {}


## Null for an unknown ID.
static func get_event(id: StringName) -> SoundEvent:
	return get_all().get(id)


static func get_all() -> Dictionary[StringName, SoundEvent]:
	if _events.is_empty():
		for file in ResourceLoader.list_directory(FOLDER):
			var event := load(FOLDER + file) as SoundEvent
			if event == null:
				push_error("Not a sound event: " + file)
			else:
				_events[event.id] = event
	return _events
