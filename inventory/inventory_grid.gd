class_name InventoryGrid
extends RefCounted
## A grid of cells holding item stacks. Used for the backpack, furniture, corpses and
## things on the ground alike. Knows nothing about UI or who owns it.
##
## Items take up `grid_size` cells and may lie turned by 90 degrees. The weight limit
## is hard: what does not fit stays where it was.

signal changed

## Rounding slack, so that ten times 0.1 kg fits into 1 kg.
const EPSILON_KG := 0.0001

var columns: int
var rows: int
var capacity_kg: float
## Weight counted against the capacity but carried elsewhere (worn equipment).
var reserved_kg := 0.0
var stacks: Array[ItemStack] = []


func _init(grid_columns := 6, grid_rows := 4, capacity := 20.0) -> void:
	columns = grid_columns
	rows = grid_rows
	capacity_kg = capacity


# --- questions -----------------------------------------------------------------------

func get_weight() -> float:
	var total := reserved_kg
	for stack in stacks:
		total += stack.get_weight()
	return total


func is_empty() -> bool:
	return stacks.is_empty()


func count_of(id: StringName) -> int:
	var total := 0
	for stack in stacks:
		if stack.item.id == id:
			total += stack.count
	return total


func stack_at(cell: Vector2i) -> ItemStack:
	for stack in stacks:
		if stack.get_rect().has_point(cell):
			return stack
	return null


func units_that_fit_by_weight(item: ItemDefinition) -> int:
	return maxi(floori((capacity_kg - get_weight() + EPSILON_KG) / item.weight_kg), 0)


## Free space only; weight is not considered. `ignored` may be moved out of the way.
func is_free(rect: Rect2i, ignored: ItemStack = null) -> bool:
	if not Rect2i(0, 0, columns, rows).encloses(rect):
		return false
	for stack in stacks:
		if stack != ignored and stack.get_rect().intersects(rect):
			return false
	return true


## Whether add() would take all of `stack`.
func has_room_for(stack: ItemStack) -> bool:
	if units_that_fit_by_weight(stack.item) < stack.count:
		return false
	var left := stack.count
	for other in stacks:
		if other.can_merge(stack):
			left -= other.item.max_stack - other.count
	return left <= 0 or _find_spot(stack.item).z >= 0


## What dropping `stack` on `cell` would do: how many units would be taken.
func units_accepted(stack: ItemStack, cell: Vector2i, rotated: bool) -> int:
	var by_weight := stack.count if stack in stacks else units_that_fit_by_weight(stack.item)
	var there := stack_at(cell)
	if there != null and there.can_merge(stack):
		return mini(mini(stack.count, there.item.max_stack - there.count), by_weight)
	var size := Vector2i(stack.item.grid_size.y, stack.item.grid_size.x) if rotated else stack.item.grid_size
	return mini(stack.count, by_weight) if is_free(Rect2i(cell, size), stack) else 0


# --- changes ---------------------------------------------------------------------------

## Puts away as much as possible: existing stacks first, then the first free place.
## What did not fit is left in `stack`. Returns true if nothing is left.
func add(stack: ItemStack) -> bool:
	var before := stack.count
	var room := mini(stack.count, units_that_fit_by_weight(stack.item))
	for other in stacks:
		if room <= 0:
			break
		if other.can_merge(stack):
			var moved := mini(room, other.item.max_stack - other.count)
			other.count += moved
			stack.count -= moved
			room -= moved
	if room > 0:
		var spot := _find_spot(stack.item)
		if spot.z >= 0:
			var placed := stack if room == stack.count else ItemStack.create(stack.item, room, stack.get_condition())
			if placed != stack:
				stack.count -= room
			placed.cell = Vector2i(spot.x, spot.y)
			placed.rotated = spot.z == 1
			stacks.append(placed)
			if placed == stack:
				changed.emit()
				return true
	if stack.count != before:
		changed.emit()
	return stack.count == 0


func remove(stack: ItemStack) -> void:
	if stack in stacks:
		stacks.erase(stack)
		changed.emit()


## Uses up units of a stack that lies in this grid.
func consume(stack: ItemStack, units := 1) -> void:
	if stack not in stacks:
		return
	stack.count -= units
	if stack.count <= 0:
		stacks.erase(stack)
	changed.emit()


## Moves a stack from this grid to a cell of `target` (which may be this grid). Merges
## with an equal stack there. Tries the other orientation if the wanted one is blocked.
## Returns true if anything moved.
func move(stack: ItemStack, target: InventoryGrid, cell: Vector2i, rotated: bool) -> bool:
	if stack not in stacks:
		return false
	for turn: bool in [rotated, not rotated]:
		var units := target.units_accepted(stack, cell, turn)
		if units <= 0:
			continue
		var there := target.stack_at(cell)
		if there != null and there.can_merge(stack):
			there.count += units
			stack.count -= units
		elif units == stack.count:
			stacks.erase(stack)
			stack.cell = cell
			stack.rotated = turn
			target.stacks.append(stack)
		else:
			var part := ItemStack.create(stack.item, units, stack.get_condition())
			part.cell = cell
			part.rotated = turn
			target.stacks.append(part)
			stack.count -= units
		if stack.count <= 0:
			stacks.erase(stack)
		changed.emit()
		if target != self:
			target.changed.emit()
		return true
	return false


## Moves a stack to wherever `target` has room. Returns true if anything moved.
func transfer(stack: ItemStack, target: InventoryGrid) -> bool:
	if stack not in stacks or target == self:
		return false
	var before := stack.count
	stacks.erase(stack)
	if not target.add(stack):
		stacks.append(stack)            # the rest stays where it was
		if stack.count == before:
			return false
	changed.emit()
	return true


## Moves everything that fits. Returns true if this grid is empty afterwards.
func transfer_all(target: InventoryGrid) -> bool:
	for stack in stacks.duplicate():
		transfer(stack, target)
	return is_empty()


## Stacks of which `target` already holds some.
func get_known_to(target: InventoryGrid) -> Array[ItemStack]:
	return stacks.filter(func(stack: ItemStack) -> bool: return target.count_of(stack.item.id) > 0)


## Puts everything with its kind. Returns true if all of that found room.
func transfer_known(target: InventoryGrid) -> bool:
	for stack in get_known_to(target):
		transfer(stack, target)
	return get_known_to(target).is_empty()


## Halves a stack into a free place of the same grid.
func split(stack: ItemStack) -> bool:
	if stack not in stacks or stack.count < 2:
		return false
	var spot := _find_spot(stack.item)
	if spot.z < 0:
		return false
	var half := ItemStack.create(stack.item, floori(stack.count * 0.5))
	half.cell = Vector2i(spot.x, spot.y)
	half.rotated = spot.z == 1
	stack.count -= half.count
	stacks.append(half)
	changed.emit()
	return true


## Merges equal stacks and packs everything tightly, large things first.
func sort() -> void:
	var old := snapshot()
	var pool := stacks.duplicate()
	pool.sort_custom(func(a: ItemStack, b: ItemStack) -> bool:
		var area_a := a.item.grid_size.x * a.item.grid_size.y
		var area_b := b.item.grid_size.x * b.item.grid_size.y
		if area_a != area_b:
			return area_a > area_b
		return a.item.category < b.item.category if a.item.category != b.item.category else String(a.item.id) < String(b.item.id))
	stacks = []
	var limit := capacity_kg
	capacity_kg = 1e6                   # nothing new comes in, so weight must not interfere
	set_block_signals(true)
	var fits := true
	for stack: ItemStack in pool:
		fits = add(stack) and fits
	set_block_signals(false)
	capacity_kg = limit
	if not fits:
		restore(old)
	changed.emit()


## Changes the number of rows. Fails, changing nothing, if the contents no longer fit.
func set_rows(new_rows: int) -> bool:
	if new_rows == rows:
		return true
	var old := snapshot()
	var old_rows := rows
	rows = new_rows
	var homeless := stacks.filter(func(stack: ItemStack) -> bool: return stack.get_rect().end.y > rows)
	for stack: ItemStack in homeless:
		stacks.erase(stack)
	for stack: ItemStack in homeless:
		var spot := _find_spot(stack.item)
		if spot.z < 0:
			rows = old_rows
			restore(old)
			return false
		stack.cell = Vector2i(spot.x, spot.y)
		stack.rotated = spot.z == 1
		stacks.append(stack)
	changed.emit()
	return true


# --- undo and saving ----------------------------------------------------------------------

## Everything needed to put the grid back as it was with restore().
func snapshot() -> Array:
	return stacks.map(func(stack: ItemStack) -> Array: return [stack, stack.count, stack.cell, stack.rotated, stack.durability])


func restore(old: Array) -> void:
	stacks = []
	for entry: Array in old:
		var stack: ItemStack = entry[0]
		stack.count = entry[1]
		stack.cell = entry[2]
		stack.rotated = entry[3]
		stack.durability = entry[4]
		stacks.append(stack)
	changed.emit()


func to_array() -> Array:
	return stacks.map(func(stack: ItemStack) -> Dictionary: return stack.to_dict())


## Replaces the contents. Stacks that no longer fit (an item grew, a container shrank)
## are packed elsewhere; the ones with no place at all are returned.
func load_array(data: Array) -> Array[ItemStack]:
	stacks = []
	var homeless: Array[ItemStack] = []
	for entry: Dictionary in data:
		var stack := ItemStack.from_dict(entry)
		if stack == null:
			push_warning("Saved item '%s' no longer exists and was dropped" % entry.get("id", "?"))
		elif is_free(stack.get_rect()):
			stacks.append(stack)
		else:
			homeless.append(stack)
	var lost: Array[ItemStack] = []
	for stack in homeless:
		if not add(stack):
			lost.append(stack)
	changed.emit()
	return lost


## First free place as (x, y, turned), or z = -1.
func _find_spot(item: ItemDefinition) -> Vector3i:
	for turn in (1 if item.grid_size.x == item.grid_size.y else 2):
		var size := Vector2i(item.grid_size.y, item.grid_size.x) if turn == 1 else item.grid_size
		for y in rows - size.y + 1:
			for x in columns - size.x + 1:
				if is_free(Rect2i(Vector2i(x, y), size)):
					return Vector3i(x, y, turn)
	return Vector3i(0, 0, -1)
