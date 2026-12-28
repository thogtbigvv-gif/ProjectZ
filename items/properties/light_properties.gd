class_name LightProperties
extends ItemProperties
## Something that gives light while it is held.

@export var reach := 9.0
@export_range(0, 1) var strength := 0.9
@export var color := Color(1.0, 0.94, 0.8)


func describe() -> PackedStringArray:
	return PackedStringArray(["%s %d m" % [TranslationServer.translate("STAT_LIGHT"), roundi(reach)]])
