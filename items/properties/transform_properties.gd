class_name TransformProperties
extends UsableProperties
## Turns into something else in the right place: snow melts at a fire, a bottle is filled
## with snow outside.

enum Place { SNOW, FIRE }

## How close to the fire one has to stand.
const FIRE_REACH_M := 2.2

## Item ID, see ConsumableProperties.leaves.
@export var becomes: StringName
@export var place := Place.FIRE
## Game minutes of fuel it takes out of the fire. Water from snow is never free.
@export var fuel_minutes := 15.0


## True if `who` stands where this can be done.
func is_possible(who: Node2D) -> bool:
	if place == Place.SNOW:
		return District.building_at(who) == null or LongNight.is_at_the_snow(who)
	return HeatSource.find_burning(who, FIRE_REACH_M) != null


func describe() -> PackedStringArray:
	return PackedStringArray([TranslationServer.translate("STAT_BECOMES_" + (Place.find_key(place) as String)) % TranslationServer.translate(ItemDatabase.get_item(becomes).name_key)])
