class_name ConsumableProperties
extends UsableProperties
## Eaten, drunk or applied.

@export var satiety := 0.0
@export var hydration := 0.0
@export var health := 0.0
## Hot food warms from inside.
@export var warmth := 0.0
## Keeps awake for a while.
@export var rest := 0.0
## ID of what is left in the hand afterwards, such as an empty bottle. Not the item itself:
## a bottle that is emptied and filled again would make files load each other in a circle.
@export var leaves: StringName


func _init() -> void:
	action_key = "ACTION_EAT"
	use_sound = &"eat"
	posture = &"eat"


func describe() -> PackedStringArray:
	var lines := PackedStringArray()
	for pair: Array in [["STAT_SATIETY", satiety], ["STAT_HYDRATION", hydration], ["STAT_HEALTH", health], ["STAT_WARMTH", warmth], ["STAT_REST", rest]]:
		if pair[1] != 0.0:
			lines.append("%s %s" % [TranslationServer.translate(pair[0]), signed(pair[1])])
	return lines
