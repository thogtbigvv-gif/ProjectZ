class_name WorldEvent
extends Resource
## Something that can happen in the settlement by itself. A new one is a new .tres file in
## data/events/, not new code: when it fits, how often, and what it does.

const FOLDER := "res://data/events/"

@export var id: StringName
## What it is like: shots, weather, radio, traces, unrest, block, light. See `kind_hours`.
@export var kind: StringName
## Everything that has to be true, in the words of Facts. See Conditions.
@export var when: Array[String] = []
## Lots in the draw, see WorldEvents.LOTS. 0 = never by itself, only as what follows from another.
@export_range(0, 40) var weight := 4.0
## Game hours until the same can happen again, and until anything of its kind can.
@export var again_hours := 24.0
@export var kind_hours := 6.0
## In the life of a world. 0 = as often as it likes.
@export var most_times := 0
## It wants to be noticed, so it waits until he is not in danger, asleep, or busy with something.
@export var wants_attention := true
## Words of EventWork, of WorldEvents ("later") and of Story.run(), in this order. If the first
## cannot be done, it did not happen.
@export var does: Array[String] = []


static func get_all() -> Array[WorldEvent]:
	var result: Array[WorldEvent] = []
	for file in ResourceLoader.list_directory(FOLDER):
		result.append(load(FOLDER + file) as WorldEvent)
	return result
