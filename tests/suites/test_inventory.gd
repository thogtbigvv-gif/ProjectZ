extends TestSuite
## The inventory model, without any UI.


func _grid(columns := 6, rows := 4, capacity := 100.0) -> InventoryGrid:
	return InventoryGrid.new(columns, rows, capacity)


## Nothing overlaps, nothing sticks out, no stack is empty or too big.
func _is_sound(grid: InventoryGrid) -> bool:
	for a in grid.stacks.size():
		var stack := grid.stacks[a]
		if stack.count < 1 or stack.count > stack.item.max_stack or not Rect2i(0, 0, grid.columns, grid.rows).encloses(stack.get_rect()):
			return false
		for b in range(a + 1, grid.stacks.size()):
			if stack.get_rect().intersects(grid.stacks[b].get_rect()):
				return false
	return true


func test_adding_fills_stacks_first() -> void:
	var grid := _grid()
	check(grid.add(ItemDatabase.make(&"canned_beef", 3)), "first three")
	check(grid.add(ItemDatabase.make(&"canned_beef", 3)), "three more")
	check(grid.count_of(&"canned_beef") == 6, "six cans in total")
	check(grid.stacks.size() == 2 and grid.stacks[0].count == 4 and grid.stacks[1].count == 2, "one full stack of four and a rest of two")
	check_near(grid.get_weight(), 2.4, 0.0001, "weight adds up")


func test_large_items_take_their_cells() -> void:
	var grid := _grid(4, 3)
	check(grid.add(ItemDatabase.make(&"axe")), "2x3 fits")
	check(grid.stack_at(Vector2i(1, 2)) != null and grid.stack_at(Vector2i(2, 0)) == null, "covers exactly its cells")
	check(grid.add(ItemDatabase.make(&"crowbar")) and grid.add(ItemDatabase.make(&"steel_pipe")), "two 1x3 beside it")
	var extra := ItemDatabase.make(&"aaruul")
	check(not grid.add(extra) and extra.count == 1, "a full grid refuses and leaves the item alone")
	check(_is_sound(grid), "no overlaps")


func test_items_are_turned_to_fit() -> void:
	var grid := _grid(3, 1)
	check(grid.add(ItemDatabase.make(&"crowbar")), "1x3 fits lying down")
	check(grid.stacks[0].rotated and grid.stacks[0].get_size() == Vector2i(3, 1), "it is turned")


func test_weight_limit_is_hard() -> void:
	var grid := _grid(6, 4, 1.0)
	var cans := ItemDatabase.make(&"canned_beef", 4)
	check(not grid.add(cans), "1.6 kg do not fit into 1 kg")
	check(grid.count_of(&"canned_beef") == 2 and cans.count == 2, "two fit, two are left over")
	var light := _grid(6, 4, 1.0)
	check(light.add(ItemDatabase.make(&"rag", 10)) and light.add(ItemDatabase.make(&"rag", 10)), "20 x 0.05 kg is exactly 1 kg")
	var source := _grid()
	source.add(ItemDatabase.make(&"chocolate"))
	check(not source.move(source.stacks[0], light, Vector2i(5, 3), false), "dropping by hand obeys the limit too")
	check(source.count_of(&"chocolate") == 1 and light.count_of(&"chocolate") == 0, "nothing moved")


func test_moving_by_hand() -> void:
	var grid := _grid()
	grid.add(ItemDatabase.make(&"axe"))
	var axe := grid.stacks[0]
	check(grid.move(axe, grid, Vector2i(1, 0), false), "may overlap its own old place")
	check(axe.cell == Vector2i(1, 0), "moved one cell")
	check(not grid.move(axe, grid, Vector2i(5, 0), false) and axe.cell == Vector2i(1, 0), "not over the edge")
	grid.add(ItemDatabase.make(&"canned_peas"))
	check(not grid.move(axe, grid, Vector2i(0, 0), false), "not onto something else")
	var other := _grid(3, 2)
	check(grid.move(axe, other, Vector2i(0, 0), false) and axe.rotated, "turned when only that fits")
	check(axe not in grid.stacks and axe in other.stacks, "changes owner")


func test_dropping_on_an_equal_stack_merges() -> void:
	var a := _grid()
	var b := _grid()
	a.add(ItemDatabase.make(&"canned_beef", 3))
	b.add(ItemDatabase.make(&"canned_beef", 2))
	check(a.move(a.stacks[0], b, b.stacks[0].cell, false), "merges")
	check(b.stacks[0].count == 4 and a.stacks[0].count == 1, "up to the limit, the rest stays")


func test_split_and_consume() -> void:
	var grid := _grid()
	grid.add(ItemDatabase.make(&"bandage", 5))
	check(grid.split(grid.stacks[0]), "splits")
	check(grid.stacks.size() == 2 and grid.count_of(&"bandage") == 5, "nothing is lost")
	grid.consume(grid.stacks[1], 2)
	check(grid.stacks.size() == 1 and grid.count_of(&"bandage") == 3, "an empty stack disappears")
	var full := _grid(1, 1)
	full.add(ItemDatabase.make(&"bandage", 4))
	check(not full.split(full.stacks[0]) and full.stacks[0].count == 4, "no room to split")


func test_transfer_moves_what_fits() -> void:
	var from := _grid()
	var to := _grid(1, 1)
	from.add(ItemDatabase.make(&"canned_beef", 4))
	from.add(ItemDatabase.make(&"canned_peas", 4))
	check(not from.transfer_all(to), "one cell cannot take both")
	check(to.count_of(&"canned_beef") == 4 and from.count_of(&"canned_peas") == 4, "the first went over, the second stayed")


func test_random_operations_never_lose_or_overlap() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	var ids := ItemDatabase.get_all().keys()
	var grids: Array[InventoryGrid] = [_grid(8, 5, 60.0), _grid(6, 5, 40.0), _grid(4, 4, 1000.0)]
	for grid in grids:
		for _i in 14:
			grid.add(ItemDatabase.make(ids[rng.randi() % ids.size()], rng.randi_range(1, 6)))
	var tally := func() -> Dictionary:
		var result := {}
		for grid in grids:
			for stack in grid.stacks:
				result[stack.item.id] = result.get(stack.item.id, 0) + stack.count
		return result
	var expected: Dictionary = tally.call()
	var broken := 0
	for step in 3000:
		var from := grids[rng.randi() % 3]
		var to := grids[rng.randi() % 3]
		if from.stacks.is_empty():
			continue
		var stack := from.stacks[rng.randi() % from.stacks.size()]
		match rng.randi() % 5:
			0, 1: from.move(stack, to, Vector2i(rng.randi() % to.columns, rng.randi() % to.rows), rng.randi() % 2 == 0)
			2: from.transfer(stack, to)
			3: from.split(stack)
			4: from.sort()
		if tally.call() != expected or not grids.all(_is_sound) or grids.any(func(g: InventoryGrid) -> bool: return g.get_weight() > g.capacity_kg + 0.001):
			broken += 1
	check(broken == 0, "%d of 3000 random operations broke something" % broken)


func test_sort_tidies_up() -> void:
	var grid := _grid(6, 4)
	for id: StringName in [&"rag", &"axe", &"rag", &"canned_beef", &"rucksack"]:
		var stack := ItemDatabase.make(id)
		stack.cell = Vector2i(-9, -9)
		grid.add(stack)
	grid.sort()
	check(grid.stacks[0].item.id == &"axe" and grid.stacks[0].cell == Vector2i.ZERO, "large things first")
	check(grid.count_of(&"rag") == 2 and grid.count_of(&"canned_beef") == 1 and _is_sound(grid), "complete and sound")


func test_grid_survives_saving() -> void:
	var grid := _grid()
	grid.add(ItemDatabase.make(&"crowbar", 1, 0.3))
	grid.add(ItemDatabase.make(&"bandage", 3))
	grid.move(grid.stacks[1], grid, Vector2i(4, 2), false)
	var data: Array = JSON.parse_string(JSON.stringify(grid.to_array()))
	var copy := _grid()
	check(copy.load_array(data).is_empty(), "everything found its place")
	check(JSON.stringify(copy.to_array()) == JSON.stringify(grid.to_array()), "identical afterwards")
	var small := _grid(1, 3)
	var lost := small.load_array(data)
	check(small.count_of(&"crowbar") + lost.size() >= 1 and _is_sound(small), "a smaller container still loads")


# --- equipment --------------------------------------------------------------------------

func _carrier() -> InventoryComponent:
	var carrier := InventoryComponent.new()
	add_child(carrier)
	return carrier


func test_a_bag_gives_room_and_capacity() -> void:
	var carrier := _carrier()
	check(carrier.grid.rows == 2, "only pockets")
	carrier.grid.add(ItemDatabase.make(&"rucksack"))
	check(carrier.equip(carrier.grid.stacks[0]), "puts it on")
	check(carrier.grid.rows == 5 and carrier.grid.is_empty(), "three more rows, and the bag is not inside itself")
	check_near(carrier.grid.capacity_kg, 20.0, 0.01, "capacity")
	check_near(carrier.grid.get_weight(), 0.8, 0.001, "worn things still weigh something")


func test_a_full_bag_cannot_be_taken_off() -> void:
	var carrier := _carrier()
	carrier.grid.add(ItemDatabase.make(&"rucksack"))
	carrier.equip(carrier.grid.stacks[0])
	for _i in 5:
		carrier.grid.add(ItemDatabase.make(&"hammer"))
	carrier.grid.add(ItemDatabase.make(&"axe"))
	var before := JSON.stringify(carrier.to_dict())
	check(not carrier.unequip(ItemDefinition.Slot.BACK), "contents would not fit")
	check(JSON.stringify(carrier.to_dict()) == before, "and nothing changed")
	check(carrier.grid.rows == 5, "still five rows")


func test_swapping_weapons() -> void:
	var carrier := _carrier()
	carrier.grid.add(ItemDatabase.make(&"hammer"))
	carrier.grid.add(ItemDatabase.make(&"kitchen_knife"))
	check(carrier.equip(carrier.grid.stacks[0]), "hammer in hand")
	check(carrier.equip(carrier.grid.stacks[0]), "knife in hand")
	check(carrier.get_equipped(ItemDefinition.Slot.HAND).item.id == &"kitchen_knife", "the knife is held")
	check(carrier.grid.count_of(&"hammer") == 1 and carrier.grid.stacks.size() == 1, "the hammer went back")
	check(not carrier.equip(ItemDatabase.make(&"chocolate")), "chocolate is not wearable")


func test_equipping_straight_from_a_container() -> void:
	var carrier := _carrier()
	var box := _grid(4, 4)
	box.add(ItemDatabase.make(&"winter_deel"))
	check(carrier.equip(box.stacks[0], box), "from the box")
	check(box.is_empty() and carrier.get_equipped(ItemDefinition.Slot.BODY) != null, "worn, box empty")
	check_near(carrier.get_protection(), 0.22, 0.001, "protects")
	box.add(ItemDatabase.make(&"leather_jacket"))
	check(carrier.equip(box.stacks[0], box), "exchange")
	check(box.count_of(&"winter_deel") == 1, "the old one lies in the box")
	check(carrier.unequip(ItemDefinition.Slot.BODY, box, Vector2i(2, 0)), "back into the box, at a chosen place")
	check(box.stack_at(Vector2i(3, 1)).item.id == &"leather_jacket" and carrier.equipment.is_empty(), "lies there")


func test_overloading_is_refused() -> void:
	var carrier := _carrier()
	carrier.base_capacity_kg = 3.0
	carrier.load_dict({})
	carrier.grid.add(ItemDatabase.make(&"water_bottle"))
	carrier.grid.add(ItemDatabase.make(&"water_bottle"))
	var box := _grid(4, 4)
	box.add(ItemDatabase.make(&"winter_deel"))
	check(not carrier.equip(box.stacks[0], box), "2.4 kg more are too much")
	check(box.count_of(&"winter_deel") == 1 and carrier.equipment.is_empty() and carrier.grid.count_of(&"water_bottle") == 2, "nothing changed")


func test_carried_things_survive_saving() -> void:
	var carrier := _carrier()
	carrier.grid.add(ItemDatabase.make(&"hiking_pack"))
	carrier.equip(carrier.grid.stacks[0])
	carrier.grid.add(ItemDatabase.make(&"axe", 1, 0.4))
	carrier.equip(carrier.grid.stacks[0])
	for _i in 9:
		carrier.grid.add(ItemDatabase.make(&"canned_peas", 4))
	var text := JSON.stringify(carrier.to_dict())
	var copy := _carrier()
	check(copy.load_dict(JSON.parse_string(text)).is_empty(), "everything found its place")
	check(JSON.stringify(copy.to_dict()) == text, "identical afterwards")
	check(copy.grid.rows == 6, "the bag counts again")
