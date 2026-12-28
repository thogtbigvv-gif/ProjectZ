class_name RepairProperties
extends UsableProperties
## Restores the weapon in the hand.

@export_range(0, 1) var restores := 0.3


func _init() -> void:
	action_key = "ACTION_REPAIR"
	use_seconds = 2.5
	use_sound = &"repair"


func describe() -> PackedStringArray:
	return PackedStringArray(["%s +%d%%" % [TranslationServer.translate("STAT_CONDITION"), roundi(restores * 100.0)]])
