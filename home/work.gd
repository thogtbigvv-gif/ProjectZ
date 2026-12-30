class_name Work
extends RefCounted
## One entry in a list of things to do with one's hands: what it is called, what it costs and
## what happens in the end. Building, repairs and cooking are all of this kind.

## Stays the same while the list changes.
var id: String
var title: String
## The same without numbers, for while it goes on and when it is finished. Empty = the title.
var short_title := ""
var text: String
## Translation key of what is on the button.
var action_key := "ACTION_BUILD"
## Item ID -> number.
var costs: Dictionary[StringName, int] = {}
## Minutes that it takes from the fire. Only to be told: whoever sets it draws them in `finish`.
var fuel_minutes := 0.0
var seconds := 4.0
var sound: StringName = &""
## What he looks like meanwhile, see PlayerAnimation.
var posture: StringName = &"work"
## Translation key of what is said when it is finished, with a place for the title.
var done_key := "NOTICE_WORK_DONE"
var icon: Texture2D
## Nothing left to do here.
var is_done := false
## Says what is in the way besides the costs, or is empty.
var problem := ""
## Called when the work is finished and paid for.
var finish: Callable


func get_short_title() -> String:
	return title if short_title.is_empty() else short_title


func is_possible(stores: Stores) -> bool:
	return not is_done and problem.is_empty() and stores.can_pay(costs)


## Starts it. The material is taken at the end: whoever is interrupted has lost nothing.
## `verb_key` stands before the title while it goes on.
func begin(player: Player, verb_key: String) -> bool:
	if not is_possible(Stores.around(player)):
		return false
	return player.begin_task("%s: %s" % [tr(verb_key), get_short_title()], seconds * SisterCompany.get_work_factor(player), func() -> void:
		var stores := Stores.around(player)
		if stores.can_pay(costs):
			stores.pay(costs)
			finish.call()
			player.worked.emit(self)
		else:                                # somebody else has eaten it, or it has been put away
			player.noticed.emit.call_deferred("NOTICE_WORK_NO_MATERIAL"), sound, 1.1, posture)
