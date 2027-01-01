class_name WeaponProperties
extends ItemProperties
## Melee weapon numbers. Metres, seconds, health points.

@export var damage_min := 10.0
@export var damage_max := 20.0
@export_range(0, 1) var critical_chance := 0.05
@export var reach := 1.3
@export_range(0, 180) var half_angle_deg := 50.0
## How many zombies one swing can hit.
@export var max_targets := 1
@export var knockback_speed := 1.4
@export var stagger_time := 0.4
## How much of a zombie's balance (100) one blow takes. Without any left it falls down.
@export var impact := 40.0
@export var stamina := 10.0
## From the click to the moment it connects, and to the end of the swing.
@export var hit_time := 0.2
@export var total_time := 0.6
## How far zombies hear a blow that lands, in metres. A swing at nothing is quieter.
@export var noise := 5.0
@export var hit_sound: StringName = &"hit_blunt"
## Damage per blow against doors.
@export var door_damage := 8.0
## Opens locked and boarded doors without breaking them.
@export var pries := false
## Which overlay is drawn in the survivor's hand: assets/prototype/characters/held/<look>.
@export var look: StringName = &"club"
## How it is held when there is trouble, and the movement it is used with. Actions of the
## survivor's sheet; tools/art/survivor_moves.py draws them for each look.
@export var stance: StringName = &"brace"
@export var blow: StringName = &"swipe"
## The blow that comes straight out of that one, for somebody who has learned it. Empty for
## whatever is too heavy to be turned round in the air. See PlayerStrikes.
@export var link: StringName = &""


func compare(now: ItemProperties) -> PackedStringArray:
	var held := now as WeaponProperties
	var lines := PackedStringArray()
	for change: Array in [["STAT_DAMAGE", (damage_min + damage_max - held.damage_min - held.damage_max) * 0.5, "%+.0f"], ["STAT_IMPACT", impact - held.impact, "%+.0f"],
			["STAT_REACH", reach - held.reach, "%+.1f m"], ["STAT_SPEED", total_time - held.total_time, "%+.1f s"]]:
		var text := (change[2] as String) % change[1]
		if text.to_float() != 0.0:
			lines.append("%s %s" % [TranslationServer.translate(change[0]), text])
	return lines


func describe() -> PackedStringArray:
	return PackedStringArray([
		"%s %d-%d" % [TranslationServer.translate("STAT_DAMAGE"), roundi(damage_min), roundi(damage_max)],
		"%s %d" % [TranslationServer.translate("STAT_IMPACT"), roundi(impact)],
		"%s %.1f m" % [TranslationServer.translate("STAT_REACH"), reach],
		"%s %.1f s" % [TranslationServer.translate("STAT_SPEED"), total_time]])
