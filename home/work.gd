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
## A few characters beside the title, as how much of it is done.
var aside := ""
## The part of the house it is about, or null.
var upgrade: HomeUpgrade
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
## What it counts as, see DeedsComponent.
var deed: StringName = &"build"
## Translation key of what is said when it is finished, with a place for the title.
var done_key := "NOTICE_WORK_DONE"
var icon: Texture2D
## Nothing left to do here.
var is_done := false
## Says what is in the way besides the costs, or is empty.
var problem := ""
## What might help against `problem`.
var hint := ""
## Nobody gathers material for what he does not know how to do: `problem` is told before anything that is missing.
var is_unknown := false
## A kind of tool it takes and uses up a little, see Tools.KINDS. Whoever sets it says so in
## `problem` if there is none.
var tool: StringName = &""
var tool_wear := 0.0
## Item ID of the one thing that this is done to. It is used up, but nobody calls that a price.
var takes: StringName = &""
## Called when the work is finished and paid for.
var finish: Callable


func get_short_title() -> String:
	return title if short_title.is_empty() else short_title


func is_possible(stores: Stores) -> bool:
	return not is_done and problem.is_empty() and stores.can_pay(costs) and (takes.is_empty() or stores.count(takes) > 0)


## Starts it. The material is taken at the end: whoever is interrupted has lost nothing.
## `verb_key` stands before the title while it goes on.
func begin(player: Player, verb_key: String) -> bool:
	if not is_possible(Stores.around(player)):
		return false
	return player.begin_task("%s: %s" % [tr(verb_key), get_short_title()], seconds * SisterCompany.get_work_factor(player) * player.skills.get_factor(&"work_time"), func() -> void:
		var stores := Stores.around(player)
		if is_possible(stores):
			stores.pay(costs)
			if not takes.is_empty():
				stores.take_worst(takes)
			if not tool.is_empty():
				Tools.wear(player, Tools.find(player, tool, stores), tool_wear, stores)
			finish.call()
			if not deed.is_empty():
				player.deeds.add(deed)
			player.worked.emit(self)
		else:                                # somebody else has eaten it, or it has been put away
			player.noticed.emit.call_deferred("NOTICE_WORK_NO_MATERIAL"), sound, 1.1, posture)
