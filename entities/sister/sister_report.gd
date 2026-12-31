class_name SisterReport
extends RefCounted
## How the sister is, in words. Only reads. See SisterNeeds for the numbers.

## After so many hours alone he starts to worry, and then to worry a lot.
const LONG_HOURS := SisterNeeds.LONG_HOURS
const TOO_LONG_HOURS := 9.0
const HAPPY_ABOVE := 65.0


## What one sees when one looks at her: every trouble in a sentence, the worst first.
static func get_lines(sister: Sister) -> Array[Condition.Line]:
	var lines: Array[Condition.Line] = []
	for trouble in sister.needs.get_troubles():
		var level := sister.needs.get_level(trouble)
		lines.append(Condition.Line.new(_tr("HER_STATE_%s%s" % [String(trouble).to_upper(), "_BAD" if level == Condition.Level.DANGER else ""]), level))
	if lines.is_empty():
		lines.append(Condition.Line.new(_tr("HER_STATE_WELL" if sister.needs.joy < HAPPY_ABOVE else "HER_STATE_HAPPY")))
	return lines


## What is in her face, see SisterFace: her worst trouble, or how glad she is.
static func get_expression(sister: Sister) -> StringName:
	const FACES: Dictionary[StringName, StringName] = {&"hungry": &"sad", &"cold": &"cold", &"weak": &"ill", &"ill": &"ill", &"afraid": &"afraid", &"tired": &"tired", &"sad": &"sad"}
	if sister.needs.is_asleep:
		return &"asleep"
	var troubles := sister.needs.get_troubles()
	if not troubles.is_empty():
		return FACES[troubles[0]]
	return &"happy" if sister.needs.joy >= HAPPY_ABOVE else &"calm"


## "Nomin is drawing."
static func get_doing(sister: Sister) -> String:
	var mind := sister.mind
	if mind.activity == null:
		return _tr("DOING_LISTEN")
	return _tr(mind.activity.get_name_key() if mind.phase == SisterMind.Phase.DO else "DOING_WALK")


## The one thing about her he has to know now, or null. At home he sees it; away from home he
## can only know what he left behind: how long she has been alone, and how long the fire lasts.
static func get_alert(sister: Sister) -> Condition.Line:
	var line := _find_alert(sister)
	if line != null:
		line.icon = &"child"
	return line


static func _find_alert(sister: Sister) -> Condition.Line:
	if sister.home == null or sister.needs.is_paused:
		return null
	if sister.senses.is_with_brother:
		if sister.senses.has_intruder:
			return Condition.Line.new(_tr("HER_ALERT_INTRUDER"), Condition.Level.DANGER)
		var troubles := sister.needs.get_troubles()
		if troubles.is_empty():
			return null
		var level := sister.needs.get_level(troubles[0])
		return Condition.Line.new(_tr("HER_ALERT_" + String(troubles[0]).to_upper()), level)
	if sister.senses.has_intruder or sister.needs.get_level(&"weak") == Condition.Level.DANGER:
		return Condition.Line.new(_tr("HER_ALERT_FEELING"), Condition.Level.DANGER)
	var hours := sister.needs.hours_alone
	var stove := sister.home.get_stove()
	if stove != null and not stove.is_burning and hours > 0.5 and SandboxSettings.active.cold > 0.0:
		return Condition.Line.new(_tr("HER_ALERT_FIRE_OUT"), Condition.Level.WARN)
	if hours >= LONG_HOURS:
		return Condition.Line.new(_tr("HER_ALERT_ALONE") % floori(hours), Condition.Level.DANGER if hours >= TOO_LONG_HOURS else Condition.Level.WARN)
	return null


static func _tr(key: String) -> String:
	return TranslationServer.translate(key)
