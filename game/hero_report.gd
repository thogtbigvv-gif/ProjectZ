class_name HeroReport
extends RefCounted
## What one sees in Temuulen's face, and what he has done so far, in words. Only reads. The
## state of his body in whole sentences is in Condition.

## Deed -> its text, in the order in which they are listed. "%s" is the number.
const DEEDS: Array[StringName] = [&"walk", &"search", &"kill", &"faced", &"ambush", &"dodge", &"evade", &"horde", &"chop", &"salvage", &"crate", &"build", &"repair", &"make", &"mend", &"take_apart", &"read",
	&"cook", &"hare", &"feed", &"moment", &"gift", &"errand", &"heal"]
const ICONS: Dictionary[StringName, StringName] = {&"walk": &"quiet", &"run": &"run", &"sneak": &"crouch", &"storm_hours": &"warmth", &"hit": &"punch", &"open_door": &"interact", &"search": &"search", &"kill": &"weapon", &"ambush": &"eye", &"dodge": &"dodge", &"evade": &"dodge", &"faced": &"shield", &"horde": &"shield",
	&"chop": &"material", &"salvage": &"material", &"crate": &"bag", &"build": &"tool", &"repair": &"tool", &"make": &"craft", &"mend": &"craft", &"take_apart": &"craft", &"read": &"book",
	&"cook": &"food", &"hare": &"food", &"feed": &"child", &"moment": &"child", &"gift": &"toy", &"errand": &"man", &"heal": &"medical"}
const KILOMETRE := 1000.0


## The worst that he feels, or how well things are going. See HeroFace.
static func get_expression(player: Player) -> StringName:
	if Condition.of_health(player) == Condition.Level.DANGER:
		return &"hurt"
	if Condition.get_threat(player) == Shelter.Threat.HUNTED:
		return &"tense"
	if Condition.of_warmth(player) != Condition.Level.FINE:
		return &"cold"
	if player.rest.stage == RestComponent.Stage.WORN_OUT:
		return &"tired"
	if maxi(Condition.of_need(player, player.needs.satiety), Condition.of_need(player, player.needs.hydration)) != Condition.Level.FINE:
		return &"hungry"
	if Condition.of_health(player) != Condition.Level.FINE:
		return &"hurt"
	if Condition.of_rest(player) != Condition.Level.FINE:
		return &"tired"
	var horde := Horde.find(player)
	var sister := Sister.find(player)
	if horde != null and horde.phase != Horde.Phase.QUIET or sister != null and not sister.needs.is_paused and not sister.needs.get_troubles().is_empty():
		return &"worried"
	var plan := DayPlan.find(player)
	if plan != null and plan.count_done() == DayPlan.NUMBER or sister != null and sister.senses.is_with_brother and sister.needs.joy >= SisterReport.HAPPY_ABOVE:
		return &"glad"
	return &"calm"


## "12", "3.4 km"
static func get_number(deed: StringName, amount: float) -> String:
	return _tr("DEED_KM") % (amount / KILOMETRE) if deed == &"walk" else str(floori(amount))


static func _tr(key: String) -> String:
	return TranslationServer.translate(key)
