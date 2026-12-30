class_name InventoryComponent
extends Node
## What a character carries: a grid that grows with the bag, and worn equipment.
## Everything that moves items in or out of the equipment goes through here.

signal equipment_changed(slot: ItemDefinition.Slot)

@export var columns := 8
## Without a bag there are only pockets.
@export var pocket_rows := 2
@export var base_capacity_kg := 12.0

var grid: InventoryGrid
var equipment: Dictionary[ItemDefinition.Slot, ItemStack] = {}


func _init() -> void:
	grid = InventoryGrid.new()


func _ready() -> void:
	grid.columns = columns
	_apply_equipment()


## Whoever is stronger can carry more.
func set_base_capacity(kg: float) -> void:
	base_capacity_kg = kg
	_apply_equipment()


func get_equipped(slot: ItemDefinition.Slot) -> ItemStack:
	return equipment.get(slot)


## 0 = carrying nothing, 1 = at the limit.
func get_load_ratio() -> float:
	return grid.get_weight() / grid.capacity_kg


## Share of a hit absorbed by everything worn.
func get_protection() -> float:
	var total := 0.0
	for stack: ItemStack in equipment.values():
		var wearable := stack.item.find(WearableProperties) as WearableProperties
		if wearable != null:
			total += wearable.protection
	return minf(total, 0.75)


## Degrees of cold held off by everything worn.
func get_insulation() -> float:
	var total := 0.0
	for stack: ItemStack in equipment.values():
		var wearable := stack.item.find(WearableProperties) as WearableProperties
		if wearable != null:
			total += wearable.insulation
	return total


## Puts on a stack lying in `source` (default: the own grid). Whatever was worn there
## goes back to `source`. Fails, changing nothing, if there is no room for the exchange.
func equip(stack: ItemStack, source: InventoryGrid = null) -> bool:
	var from := source if source != null else grid
	var slot := stack.item.slot
	if slot == ItemDefinition.Slot.NONE or stack not in from.stacks:
		return false
	return _attempt([from, grid], slot, func() -> bool:
		var old: ItemStack = equipment.get(slot)
		from.remove(stack)
		equipment[slot] = stack
		if not _apply_equipment():
			return false
		return old == null or from.add(old) or (from != grid and grid.add(old)))


## Takes something off and puts it into `target` (default: the own grid), at `cell` if
## that is given.
func unequip(slot: ItemDefinition.Slot, target: InventoryGrid = null, cell := Vector2i(-1, -1), rotated := false) -> bool:
	var to := target if target != null else grid
	if not equipment.has(slot):
		return false
	return _attempt([to, grid], slot, func() -> bool:
		var stack: ItemStack = equipment[slot]
		equipment.erase(slot)
		if not _apply_equipment():
			return false
		if cell.x < 0:
			return to.add(stack)
		if to.units_that_fit_by_weight(stack.item) < 1:
			return false
		stack.cell = Vector2i(-99, -99)  # nowhere yet, so that it cannot block itself
		to.stacks.append(stack)
		return to.move(stack, to, cell, rotated))


## Removes something for good, e.g. a weapon that broke.
func destroy_equipped(slot: ItemDefinition.Slot) -> void:
	if equipment.erase(slot):
		_apply_equipment()
		equipment_changed.emit(slot)


## Call after changing a worn stack in place, e.g. its durability.
func notify_equipment(slot: ItemDefinition.Slot) -> void:
	equipment_changed.emit(slot)


func to_dict() -> Dictionary:
	var worn := {}
	for slot in equipment:
		worn[ItemDefinition.Slot.find_key(slot)] = equipment[slot].to_dict()
	return {items = grid.to_array(), equipment = worn}


## Returns the stacks that found no place.
func load_dict(data: Dictionary) -> Array[ItemStack]:
	equipment.clear()
	grid.stacks = []
	var worn: Dictionary = data.get("equipment", {})
	for slot_name: String in worn:
		var stack := ItemStack.from_dict(worn[slot_name])
		if stack != null and ItemDefinition.Slot.get(slot_name, -1) == stack.item.slot:
			equipment[stack.item.slot] = stack
	_apply_equipment()
	var lost := grid.load_array(data.get("items", []))
	for slot: ItemDefinition.Slot in ItemDefinition.Slot.values():
		equipment_changed.emit(slot)
	return lost


## Recomputes size, capacity and carried weight. False if the contents do not fit.
func _apply_equipment() -> bool:
	var rows := pocket_rows
	var capacity := base_capacity_kg
	var weight := 0.0
	for stack: ItemStack in equipment.values():
		weight += stack.get_weight()
		var wearable := stack.item.find(WearableProperties) as WearableProperties
		if wearable != null:
			rows += wearable.extra_rows
			capacity += wearable.extra_capacity_kg
	grid.capacity_kg = capacity
	grid.reserved_kg = weight
	return grid.set_rows(rows) and grid.get_weight() <= capacity + InventoryGrid.EPSILON_KG


## Runs a change that touches several places and undoes all of it if it fails.
func _attempt(grids: Array[InventoryGrid], slot: ItemDefinition.Slot, action: Callable) -> bool:
	var worn := equipment.duplicate()
	var before := grids.map(func(entry: InventoryGrid) -> Array: return entry.snapshot())
	if action.call():
		equipment_changed.emit(slot)
		grid.changed.emit()
		return true
	equipment = worn
	for i in grids.size():
		grids[i].stacks = []            # let the grid resize freely before it is refilled
	_apply_equipment()
	for i in grids.size():
		grids[i].restore(before[i])
	return false
