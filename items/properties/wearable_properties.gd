class_name WearableProperties
extends ItemProperties
## Clothing and bags.

## Share of a hit that is absorbed.
@export_range(0, 1) var protection := 0.0
## How many degrees colder it may be before the wearer starts to freeze.
@export var insulation := 0.0
@export var extra_rows := 0
@export var extra_capacity_kg := 0.0
## Which overlay is drawn over the survivor: assets/prototype/characters/worn/<look>.
@export var look: StringName


func compare(now: ItemProperties) -> PackedStringArray:
	var worn := now as WearableProperties
	var lines := PackedStringArray()
	for change: Array in [["STAT_PROTECTION", (protection - worn.protection) * 100.0, "%"], ["STAT_INSULATION", insulation - worn.insulation, "°"],
			["STAT_CAPACITY", extra_capacity_kg - worn.extra_capacity_kg, " kg"]]:
		if roundi(change[1]) != 0:
			lines.append("%s %s%s" % [TranslationServer.translate(change[0]), signed(change[1]), change[2]])
	return lines


func describe() -> PackedStringArray:
	var lines := PackedStringArray()
	if protection > 0.0:
		lines.append("%s %d%%" % [TranslationServer.translate("STAT_PROTECTION"), roundi(protection * 100.0)])
	if insulation > 0.0:
		lines.append("%s +%d°" % [TranslationServer.translate("STAT_INSULATION"), roundi(insulation)])
	if extra_capacity_kg > 0.0:
		lines.append("%s +%d kg" % [TranslationServer.translate("STAT_CAPACITY"), roundi(extra_capacity_kg)])
	return lines
