class_name Tools
extends RefCounted
## What some work cannot be done without. It is enough to have it on oneself, or at home in the
## cupboards: nobody has to take a hammer into the hand first. Work wears it out like blows do.

## Kind of work -> what it can be done with, the best first.
const KINDS: Dictionary[StringName, Array] = {
	&"pry": [&"crowbar", &"hammer"],
	&"hammer": [&"hammer"],
	&"split": [&"hatchet", &"axe"],
	&"cut": [&"kitchen_knife", &"hatchet", &"axe"],
}


## In the hand, in the bag, or in `stores`. Null if there is none.
static func find(player: Player, kind: StringName, stores: Stores = null) -> ItemStack:
	var grids: Array[InventoryGrid] = [player.inventory.grid]
	if stores != null:
		grids.append_array(stores.grids)
	var held := player.inventory.get_equipped(ItemDefinition.Slot.HAND)
	for id: StringName in KINDS[kind]:
		if held != null and held.item.id == id:
			return held
		for grid in grids:
			for stack in grid.stacks:
				if stack.item.id == id:
					return stack
	return null


## Uses up as much of it as `blows` would. It may break.
static func wear(player: Player, tool: ItemStack, blows: float, stores: Stores = null) -> void:
	if tool == null:
		return
	if tool == player.inventory.get_equipped(ItemDefinition.Slot.HAND):
		player.melee.wear(blows)
		return
	tool.durability = maxf(tool.durability - blows, 0.0)
	var grids: Array[InventoryGrid] = [player.inventory.grid]
	if stores != null:
		grids.append_array(stores.grids)
	for grid in grids:
		if tool in grid.stacks:
			if tool.durability <= 0.0:
				grid.remove(tool)
				Sounds.play(&"weapon_break", player.global_position, player)
				player.melee.weapon_broke.emit(tool.item)
			else:
				grid.changed.emit()
			return


## "crowbar or hammer", for telling somebody what is missing.
static func get_names(kind: StringName) -> String:
	return (" %s " % TranslationServer.translate("OR")).join(PackedStringArray(KINDS[kind].map(func(id: StringName) -> String:
		return TranslationServer.translate(ItemDatabase.get_item(id).name_key))))
