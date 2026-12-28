class_name Work
extends RefCounted
## One entry in a list of things to do with one's hands: what it is called, what it costs and
## what happens in the end. Building, repairs and cooking are all of this kind.

## Stays the same while the list changes.
var id: String
var title: String
var text: String
## Item ID -> number.
var costs: Dictionary[StringName, int] = {}
var seconds := 4.0
var sound: StringName = &""
var icon: Texture2D
## Nothing left to do here.
var is_done := false
## Says what is in the way besides the costs, or is empty.
var problem := ""
## Called when the work is finished and paid for.
var finish: Callable


func is_possible(stores: Stores) -> bool:
	return not is_done and problem.is_empty() and stores.can_pay(costs)


## Starts it. The material is taken at the end: whoever is interrupted has lost nothing.
func begin(player: Player, name_key: String) -> bool:
	if not is_possible(Stores.around(player)):
		return false
	return player.begin_task(name_key, seconds, func() -> void:
		var stores := Stores.around(player)
		if stores.can_pay(costs):
			stores.pay(costs)
			finish.call(), sound, 1.1)
