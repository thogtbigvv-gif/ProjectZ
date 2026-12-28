class_name ConsumableProperties
extends ItemProperties
## Eaten, drunk or applied. One unit of the stack is used up.

@export var satiety := 0.0
@export var hydration := 0.0
@export var health := 0.0
@export var use_seconds := 1.5
## Translation key of the button and the progress text.
@export var action_key := "ACTION_EAT"
@export var use_sound: StringName = &"eat"


func describe() -> PackedStringArray:
	var lines := PackedStringArray()
	for pair: Array in [["STAT_SATIETY", satiety], ["STAT_HYDRATION", hydration], ["STAT_HEALTH", health]]:
		if pair[1] != 0.0:
			lines.append("%s %s" % [TranslationServer.translate(pair[0]), signed(pair[1])])
	return lines
