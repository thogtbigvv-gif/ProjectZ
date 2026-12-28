class_name SoundEvent
extends Resource
## One kind of sound, e.g. "a wooden door is hit": what the player hears, and how far
## zombies hear it. A new sound is a new file in data/sounds/, not new code.

@export var id: StringName
## One of these is picked at random, never the same one twice in a row.
@export var streams: Array[AudioStream] = []
@export var volume_db := 0.0
## 0.06 = up to 6 % higher or lower each time.
@export_range(0, 0.5) var pitch_spread := 0.06
@export var bus: StringName = &"Effects"
## Beyond this many metres the player hears nothing.
@export var range_m := 18.0
## Reported to NoiseBus unless the caller knows better. 0 = nothing zombies care about.
@export var noise_m := 0.0
## How many may sound at once, and the shortest time between two of them.
@export var max_voices := 3
@export var gap_seconds := 0.04
## When all voices are taken, a sound with a higher number may cut off one with a lower.
@export var priority := 1

var _last := -1


func pick(rng: RandomNumberGenerator) -> AudioStream:
	if streams.is_empty():
		return null
	var index := rng.randi_range(0, streams.size() - 1)
	if index == _last and streams.size() > 1:
		index = (index + 1) % streams.size()
	_last = index
	return streams[index]
