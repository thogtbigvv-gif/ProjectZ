class_name HomeUpgrade
extends Resource
## Something one can build for the house, in one or several steps. A new one is a file in
## data/home/upgrades/ and a place for it in the blueprint (see UpgradePart). What it does stands
## in its steps, see HomeStep.

## What belongs together in the list, in this order.
const GROUPS: Array[StringName] = [&"walls", &"heat", &"food", &"craft", &"family", &"yard"]

## Written into save files, so it must never change once released.
@export var id: StringName
## What it is called. Later steps have their own name and text, with "_2" behind the key.
@export var name_key := ""
## What it is good for.
@export var text_key := ""
## Other upgrades that it works together with, see the texts "USE_…".
@export var works_with: Array[StringName] = []
## One of GROUPS.
@export var group: StringName = &"walls"
## Position in the list, by urgency.
@export var order := 0
## How often it can be built. More than there are steps: the last one again, e.g. a second snare.
@export var levels := 1
@export var steps: Array[HomeStep] = []
@export var sound: StringName = &"build"


## What leads to `level`, which counts from 1.
func get_step(level: int) -> HomeStep:
	return steps[clampi(level, 1, steps.size()) - 1]


func get_name_key(level: int) -> String:
	return name_key + _get_suffix(level)


func get_text_key(level: int) -> String:
	return text_key + _get_suffix(level)


## What it does, in plain words, without a word about how it looks.
func get_use_key(level: int) -> String:
	return "USE_" + String(id).to_upper() + _get_suffix(level)


## What the house has of `effect` once `level` is built.
func get_effect(effect: StringName, level: int) -> float:
	return get_step(level).effects.get(effect, 0.0) if level > 0 else 0.0


func _get_suffix(level: int) -> String:
	var step := clampi(level, 1, steps.size())
	return "_%d" % step if step > 1 else ""
