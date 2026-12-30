class_name Crafting
extends RefCounted
## What he does with his hands and a few tools: makes things, mends what is worn, and takes apart
## what is of no use as it is. WorkPanel shows it. Building the house is in Home, cooking in
## HomeStove.

## What a thing is like that a beginner has made or mended.
const FIRST_CONDITION := 0.7
## A proper bench helps.
const AT_PROPER_BENCH := 0.12
const MEND_BY := 0.35
## Nobody mends what is as good as new.
const MEND_BELOW := 0.92
const MEND_SECONDS := 4.0
const APART_SECONDS := 3.0
const TOOL_WEAR := 1.0


## At the bench everything is there to see; elsewhere only what needs no bench.
static func get_making(player: Player, is_at_bench: bool) -> Array[Work]:
	var result: Array[Work] = []
	var places: Array[Recipe.Place] = [Recipe.Place.ANYWHERE]
	if is_at_bench:
		places.append(Recipe.Place.BENCH)
	for recipe in Recipe.get_all(places):
		var item := ItemDatabase.get_item(recipe.makes)
		var work := _begin_work(player, "make_" + recipe.id, item, recipe.tool)
		work.title = _tr(recipe.get_name_key()) + ("  x%d" % recipe.count if recipe.count > 1 else "")
		work.text = _tr(item.description_key) + ("\n" + _describe(item) if not item.properties.is_empty() else "")
		work.action_key = "ACTION_MAKE"
		work.costs = recipe.costs
		work.seconds = recipe.seconds
		work.done_key = "NOTICE_MADE"
		work.deed = &"make"
		var obstacle := recipe.get_obstacle(player)
		if not obstacle.is_empty():
			work.problem = obstacle
		work.finish = func() -> void:
			for stack in recipe.make(recipe.count, get_quality(player)):
				_hand_over(stack, player)
		result.append(work)
	return result


## Everything in the hand, in the bag and in the cupboards that wears out and has done so.
static func get_mending(player: Player) -> Array[Work]:
	var result: Array[Work] = []
	for stack in _get_worn_things(player):
		var work := _begin_work(player, "mend_%d" % stack.get_instance_id(), stack.item, stack.item.mending_tool)
		work.title = "%s  %d%%" % [_tr(stack.item.name_key), ceili(stack.get_condition() * 100.0)]
		work.short_title = _tr(stack.item.name_key)
		var after := minf(stack.get_condition() + MEND_BY + player.skills.get_bonus(&"quality"), 1.0)
		work.text = _tr("MEND_TEXT") % [ceili(stack.get_condition() * 100.0), roundi(after * 100.0)]
		work.action_key = "ACTION_MEND"
		work.costs = stack.item.mended_with
		work.seconds = MEND_SECONDS
		work.done_key = "NOTICE_MENDED"
		work.deed = &"mend"
		work.finish = func() -> void:
			stack.durability = minf(stack.durability + stack.item.max_durability * (MEND_BY + player.skills.get_bonus(&"quality")), stack.item.max_durability)
			player.inventory.notify_equipment(stack.item.slot)
			player.inventory.grid.changed.emit()
		result.append(work)
	return result


## Everything that is made of something. The most worn piece of a kind goes first.
static func get_taking_apart(player: Player) -> Array[Work]:
	var result: Array[Work] = []
	var stores := Stores.around(player)
	for stack in stores.find_all(func(item: ItemDefinition) -> bool: return not item.parts.is_empty(), func(item: ItemDefinition) -> float: return -item.category):
		var item := stack.item
		var work := _begin_work(player, "apart_" + item.id, item, item.parts_tool)
		var number := stores.count(item.id)
		work.title = _tr(item.name_key) + ("  x%d" % number if number > 1 else "")
		work.short_title = _tr(item.name_key)
		work.text = _tr("APART_TEXT") % ", ".join(PackedStringArray(item.parts.keys().map(func(id: StringName) -> String: return "%d x %s" % [item.parts[id], _tr(ItemDatabase.get_item(id).name_key)])))
		work.action_key = "ACTION_TAKE_APART"
		work.seconds = APART_SECONDS
		work.done_key = "NOTICE_TAKEN_APART"
		work.deed = &"take_apart"
		work.takes = item.id
		work.finish = func() -> void:
			for id in item.parts:
				for _i in item.parts[id]:
					_hand_over(ItemDatabase.make(id), player)
		result.append(work)
	return result


## Condition of what he makes now, 0 to 1.
static func get_quality(player: Player) -> float:
	var home := Home.find(player)
	return minf(FIRST_CONDITION + player.skills.get_bonus(&"quality") + (AT_PROPER_BENCH if home != null and home.has(&"bench") else 0.0), 1.0)


## What this item goes into besides the house and the pot. Translated names.
static func get_uses(id: StringName) -> PackedStringArray:
	var result := PackedStringArray()
	for recipe in Recipe.get_all([Recipe.Place.ANYWHERE, Recipe.Place.BENCH]):
		if recipe.costs.has(id):
			result.append(_tr(recipe.get_name_key()))
	return result


static func _begin_work(player: Player, id: String, item: ItemDefinition, tool: StringName) -> Work:
	var work := Work.new()
	work.id = id
	work.icon = item.get_small_icon()
	work.sound = &"build" if tool == &"hammer" else &"rustle"
	work.tool = tool
	work.tool_wear = TOOL_WEAR
	if not tool.is_empty() and Tools.find(player, tool, Stores.around(player)) == null:
		work.problem = _tr("NEEDS_TOOL") % Tools.get_names(tool)
	return work


static func _get_worn_things(player: Player) -> Array[ItemStack]:
	var result: Array[ItemStack] = []
	var there: Array[ItemStack] = []
	there.assign(player.inventory.equipment.values())
	for grid in Stores.around(player).grids:
		there.append_array(grid.stacks)
	for stack in there:
		if stack.item.has_durability() and not stack.item.mended_with.is_empty() and stack.get_condition() < MEND_BELOW:
			result.append(stack)
	result.sort_custom(func(a: ItemStack, b: ItemStack) -> bool: return a.get_condition() < b.get_condition())
	return result


static func _describe(item: ItemDefinition) -> String:
	var parts := PackedStringArray()
	for block in item.properties:
		if block is not FuelProperties:
			parts.append_array(block.describe())
	return "  ".join(parts)


static func _hand_over(stack: ItemStack, player: Player) -> void:
	if not Stores.around(player).put(stack):
		player.item_use.left_over.emit(stack)


static func _tr(key: String) -> String:
	return TranslationServer.translate(key)
