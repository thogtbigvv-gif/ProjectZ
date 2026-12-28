class_name FuelProperties
extends ItemProperties
## Something that burns in a stove.

## Game minutes one unit lasts.
@export var minutes := 90.0


func describe() -> PackedStringArray:
	return PackedStringArray(["%s %d:%02d" % [TranslationServer.translate("STAT_BURNS"), int(minutes) / 60, int(minutes) % 60]])
