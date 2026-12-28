class_name IgniterProperties
extends ItemProperties
## Lights a fire while it is carried. Each fire costs one point of its durability.


func describe() -> PackedStringArray:
	return PackedStringArray([TranslationServer.translate("STAT_LIGHTS_FIRES")])
