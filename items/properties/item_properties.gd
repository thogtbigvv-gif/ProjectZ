@abstract
class_name ItemProperties
extends Resource
## Base class of the blocks that give an item its behaviour.


## Lines for the inspection panel, already translated.
func describe() -> PackedStringArray:
	return PackedStringArray()


## What would change with these instead of `now`, in words. Only for what is worn or held.
func compare(_now: ItemProperties) -> PackedStringArray:
	return PackedStringArray()


static func signed(value: float) -> String:
	return "%+d" % roundi(value)
