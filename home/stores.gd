class_name Stores
extends RefCounted
## Everything the siblings can reach: the bag of the player and, at home, what is in the
## cupboards. The bag comes first.

var grids: Array[InventoryGrid] = []


static func around(player: Player) -> Stores:
	var stores := Stores.new()
	stores.grids.append(player.inventory.grid)
	var home := Home.find(player)
	if home != null and home.is_inside(player.global_position):
		stores.grids.append_array(home.get_stores().grids)
	return stores


func count(id: StringName) -> int:
	var sum := 0
	for grid in grids:
		sum += grid.count_of(id)
	return sum


func can_pay(costs: Dictionary[StringName, int]) -> bool:
	for id in costs:
		if count(id) < costs[id]:
			return false
	return true


func pay(costs: Dictionary[StringName, int]) -> void:
	for id in costs:
		for _i in costs[id]:
			take(id)


## Takes one of them away. False if there is none.
func take(id: StringName) -> bool:
	for grid in grids:
		for stack in grid.stacks:
			if stack.item.id == id:
				grid.consume(stack)
				return true
	return false


## The same with the one that is worn the most.
func take_worst(id: StringName) -> bool:
	var worst: ItemStack = null
	var place: InventoryGrid = null
	for grid in grids:
		for stack in grid.stacks:
			if stack.item.id == id and (worst == null or stack.get_condition() < worst.get_condition()):
				worst = stack
				place = grid
	if worst != null:
		place.consume(worst)
	return worst != null


## One stack of every kind of item for which `test` is true, those that spoil the day first
## come last: sorted by `value`, the highest first.
func find_all(test: Callable, value: Callable) -> Array[ItemStack]:
	var kinds: Dictionary[StringName, ItemStack] = {}
	for grid in grids:
		for stack in grid.stacks:
			if not kinds.has(stack.item.id) and test.call(stack.item):
				kinds[stack.item.id] = stack
	var result: Array[ItemStack] = kinds.values()
	result.sort_custom(func(a: ItemStack, b: ItemStack) -> bool: return value.call(a.item) > value.call(b.item))
	return result


## Puts new things into the bag, or into a cupboard. False if there is no room anywhere.
func put(stack: ItemStack) -> bool:
	for grid in grids:
		if grid.add(stack):
			return true
	return false
