class_name RepairProperties
extends ItemProperties
## Restores the weapon in the hand. One unit of the stack is used up.

@export_range(0, 1) var restores := 0.3
@export var use_seconds := 2.5
@export var use_sound: StringName = &"repair"


func describe() -> PackedStringArray:
	return PackedStringArray(["%s +%d%%" % [TranslationServer.translate("STAT_CONDITION"), roundi(restores * 100.0)]])
