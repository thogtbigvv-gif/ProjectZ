extends TestSuite
## Which place holds what: loot by building, rarity, variation, and what saves make of it.


func after_each() -> void:
	SandboxSettings.active = SandboxSettings.new()
	await super()


func _get_containers() -> Array[LootContainer]:
	var result: Array[LootContainer] = []
	result.assign(get_tree().get_nodes_in_group(&"containers"))
	return result


## What somebody finds who opens `container` in the world of the active settings.
func _look_into(container: LootContainer) -> Array[ItemStack]:
	container._grid = null
	return container.get_grid().stacks


## Name of the place a container belongs to, such as "corner_shop/back" or "/street".
func _place_name(container: LootContainer) -> String:
	var place := LootPlace.of(container)
	return "%s/%s" % [EntityId.of(place.get_parent()).get_slice("@", 0), place.id] if place != null else ""


func test_every_container_belongs_somewhere() -> void:
	await start_game()
	var kinds := {}
	for container in _get_containers():
		var building := District.building_at(container)
		var place := LootPlace.of(container)
		if building != null and Home.find(self).building == building:
			check(place == null, "the family knows what is in %s" % EntityId.of(container))
			continue
		check(place != null, "%s belongs nowhere" % EntityId.of(container))
		if place != null:
			check((place.get_parent() == building) == (building != null), "%s belongs to %s" % [EntityId.of(container), _place_name(container)])
			kinds[place.kind.id] = kinds.get(place.kind.id, 0) + 1
	for kind: StringName in [&"house", &"shop", &"clinic", &"warehouse", &"workshop", &"cache", &"street", &"own"]:
		check(kinds.get(kind, 0) >= 2, "places of every kind: %s" % kinds)


## Houses, shops, the clinic and the warehouse are worth a visit for different reasons.
func test_every_kind_of_building_has_its_own_loot() -> void:
	const C := ItemDefinition.Category
	await start_game()
	var found := {}                      # kind of place -> category -> finds
	const WORLDS := 40
	for world in WORLDS:
		SandboxSettings.active.world_seed = 300 + world
		for container in _get_containers():
			var place := LootPlace.of(container)
			if place != null:
				var here: Dictionary = found.get_or_add(place.kind.id, {})
				for stack in _look_into(container):
					# A plank is a weapon for want of a better one, and coal and tape are tools.
					var category := C.MATERIAL if stack.item.id == &"wooden_plank" else stack.item.category
					here[category] = here.get(category, 0) + 1
					here[&"all"] = here.get(&"all", 0) + 1
					here[stack.item.id] = here.get(stack.item.id, 0) + stack.count
	var share := func(kind: StringName, categories: Array) -> float:
		return categories.reduce(func(sum: float, category: C) -> float: return sum + found[kind].get(category, 0), 0.0) / found[kind][&"all"]
	for kind: StringName in found:
		print("        %-10s %4.1f finds a world: food and drink %2.0f %%, medical %2.0f %%, tools and weapons %2.0f %%, clothing %2.0f %%, material %2.0f %%" % [kind, found[kind][&"all"] / float(WORLDS),
				share.call(kind, [C.FOOD, C.DRINK]) * 100.0, share.call(kind, [C.MEDICAL]) * 100.0, share.call(kind, [C.TOOL, C.WEAPON]) * 100.0, share.call(kind, [C.CLOTHING, C.BAG]) * 100.0, share.call(kind, [C.MATERIAL]) * 100.0])
	for category: C in [C.FOOD, C.DRINK, C.CLOTHING, C.TOOL, C.WEAPON, C.TOY]:
		check(found[&"house"].get(category, 0) > 0, "houses hold %s" % C.find_key(category))
	check(share.call(&"house", [C.FOOD, C.DRINK]) > 0.3 and share.call(&"house", [C.CLOTHING, C.BAG]) > share.call(&"shop", [C.CLOTHING, C.BAG]), "houses: food, and what people wear")
	check(share.call(&"shop", [C.FOOD, C.DRINK]) > 0.5, "the shop: food and drinks")
	check(share.call(&"clinic", [C.MEDICAL]) > 0.6, "the clinic: medical supplies")
	check(share.call(&"warehouse", [C.MATERIAL, C.TOOL, C.WEAPON]) > 0.5 and share.call(&"warehouse", [C.MATERIAL]) > share.call(&"house", [C.MATERIAL]) * 2.0, "the warehouse: material and tools")
	check(share.call(&"warehouse", [C.FOOD, C.DRINK]) < 0.2 and share.call(&"workshop", [C.FOOD, C.DRINK]) < 0.2, "and no larder, nor are the garages")
	check(share.call(&"workshop", [C.MATERIAL, C.TOOL, C.WEAPON]) > 0.7, "garages: tools and what one mends things with")
	var medicine := func(kind: StringName) -> float:
		return [&"bandage", &"painkillers", &"antiseptic", &"first_aid_kit"].reduce(func(sum: float, id: StringName) -> float: return sum + found[kind].get(id, 0), 0.0) / WORLDS
	for kind: StringName in found:
		check(kind == &"clinic" or medicine.call(kind) < medicine.call(&"clinic"), "whoever needs medicine goes to the clinic: %.1f there, %.1f in %s" % [medicine.call(&"clinic"), medicine.call(kind), kind])


func test_nothing_comes_twice() -> void:
	await start_game()
	for world in 25:
		SandboxSettings.active.world_seed = 700 + world
		var in_place := {}
		for container in _get_containers():
			var place := LootPlace.of(container)
			if place == null:
				continue
			var seen := {}
			for stack in place.get_contents(container):
				var id := stack.item.id
				seen[id] = seen.get(id, 0) + stack.count
				var may := container.get_loot().certain.any(func(entry: LootEntry) -> bool: return entry.item == stack.item) \
						or container.get_loot().entries.any(func(entry: LootEntry) -> bool: return entry.item == stack.item and (entry.may_repeat or seen[id] <= entry.count_max))
				check(may, "world %d: %d x %s in %s" % [world, seen[id], id, EntityId.of(container)])
				var here: Dictionary = in_place.get_or_add(place, {})
				here[stack.item] = here.get(stack.item, 0) + 1
		for place: LootPlace in in_place:
			for item: ItemDefinition in in_place[place]:
				var count: int = in_place[place][item]
				check(not LootOdds.is_lasting(item) or count <= place.kind.most_lasting, "world %d: %d x %s in %s" % [world, count, item.id, place.id])
				check(item.rarity < ItemDefinition.Rarity.RARE or count <= place.kind.most_rare, "world %d: %d x %s in %s" % [world, count, item.id, place.id])


## The same flat is worth a lot in one world and nothing in the next, and one cannot tell from outside.
func test_places_are_not_equally_rewarding() -> void:
	await start_game()
	const WORLDS := 80
	var finds := {}                      # place -> finds, one entry for each world
	var orders := {}
	for world in WORLDS:
		SandboxSettings.active.world_seed = 1100 + world
		var here := {}
		for container in _get_containers():
			var place_name := _place_name(container)
			here[place_name] = here.get(place_name, 0) + _look_into(container).size()
		for place_name: String in here:
			(finds.get_or_add(place_name, []) as Array).append(here[place_name])
		orders[here["apartment_block/west"] > here["apartment_block/east"]] = true
	check(orders.size() == 2, "which flat is the better one changes")
	for place_name: String in ["apartment_block/west", "apartment_block/east", "corner_shop/sales", "clinic/clinic", "garages/workshop"]:
		var sorted: Array = finds[place_name]
		sorted.sort()
		check(sorted[WORLDS * 9 / 10] >= sorted[WORLDS / 10] * 2 + 2, "%s: from %d to %d finds" % [place_name, sorted[WORLDS / 10], sorted[WORLDS * 9 / 10]])
	# What costs a tool or a lot of noise to get at has not been emptied by others.
	for place_name: String in ["corner_shop/back", "garages/store", "apartment_block/caretaker", "warehouse/hall"]:
		check(finds[place_name].min() >= 3, "%s: %d at worst" % [place_name, finds[place_name].min()])


func test_others_took_the_best() -> void:
	await start_game()
	var good := {}
	var all := {}
	for world in 150:
		SandboxSettings.active.world_seed = 1700 + world
		for container in _get_containers():
			var place := LootPlace.of(container)
			if place == null or place.kind.id not in [&"house", &"workshop"] or not container.get_loot().certain.is_empty():
				continue                          # what certainly lies there says nothing about who was there before
			var state := place.get_state(container)
			for stack in _look_into(container):
				all[state] = all.get(state, 0) + 1
				good[state] = good.get(state, 0) + int(stack.item.rarity >= ItemDefinition.Rarity.RARE)
	var share := func(state: LootPlace.State) -> float: return good.get(state, 0) / float(all[state])
	print("        rare finds: untouched %.1f %%, searched %.1f %%, plundered %.1f %%" % [share.call(LootPlace.State.UNTOUCHED) * 100.0, share.call(LootPlace.State.SEARCHED) * 100.0, share.call(LootPlace.State.PLUNDERED) * 100.0])
	check(share.call(LootPlace.State.UNTOUCHED) > share.call(LootPlace.State.SEARCHED) * 1.2 and share.call(LootPlace.State.SEARCHED) > share.call(LootPlace.State.PLUNDERED) * 1.5, "the best is gone first")


func test_rare_finds_are_worth_it() -> void:
	await start_game()
	const WORLDS := 40
	var by_rarity := {}
	for world in WORLDS:
		SandboxSettings.active.world_seed = 2300 + world
		for container in _get_containers():
			for stack in _look_into(container):
				by_rarity[stack.item.rarity] = by_rarity.get(stack.item.rarity, 0.0) + 1.0 / WORLDS
				check(stack.item.rarity < ItemDefinition.Rarity.RARE or stack.item.max_durability == 0 or stack.get_condition() >= 0.69, "%s in poor condition: %.2f" % [stack.item.id, stack.get_condition()])
	print("        finds in a world: common %.0f, uncommon %.0f, rare %.1f, exceptional %.1f" % [by_rarity[0], by_rarity[1], by_rarity[2], by_rarity[3]])
	check(by_rarity[0] > by_rarity[1] and by_rarity[1] > by_rarity[2] * 5.0 and by_rarity[2] > by_rarity[3] * 1.5, "each step is rarer than the last")
	# Six of them are books that lie for certain where he is told to look.
	check(by_rarity[2] + by_rarity[3] > 3.0 and by_rarity[2] + by_rarity[3] < 14.0, "a handful of rare things in the whole settlement")


## The order in which somebody opens things decides nothing, nor does what is broken up meanwhile.
func test_contents_do_not_depend_on_the_order() -> void:
	SandboxSettings.active.world_seed = 77
	var main := await start_game()
	var before := {}
	for container in _get_containers():
		if LootPlace.of(container) != null:
			before[EntityId.of(container)] = JSON.stringify(container.get_grid().to_array())
	main.free()
	main = await start_game()
	var containers := _get_containers()
	containers.reverse()
	for container in containers:
		if before.has(EntityId.of(container)):
			check(JSON.stringify(container.get_grid().to_array()) == before[EntityId.of(container)], "%s" % EntityId.of(container))


func test_unopened_places_are_the_same_after_loading() -> void:
	SandboxSettings.active.world_seed = 78
	SandboxSettings.active.zombie_amount = 0.0
	var main := await start_game()
	var place := (get_tree().get_nodes_in_group(&"loot_places") as Array).filter(func(one: LootPlace) -> bool: return one.id == &"west")[0] as LootPlace
	var opened: LootContainer = null
	var expected := {}
	for container in _get_containers():
		if LootPlace.of(container) == place:
			expected[EntityId.of(container)] = place.get_contents(container).map(func(stack: ItemStack) -> String: return "%s %d" % [stack.item.id, stack.count])
			if opened == null and not expected[EntityId.of(container)].is_empty():
				opened = container
	opened.get_grid().restore([])                   # taken out
	var opened_id := EntityId.of(opened)
	var data: Dictionary = JSON.parse_string(JSON.stringify(SessionState.capture(main)))
	main.start_session(SandboxSettings.from_dict(data.settings), data)
	for container in _get_containers():
		var id := EntityId.of(container)
		if id == opened_id:
			check(container.is_spent(), "what was taken stays taken")
		elif expected.has(id):
			check(not container.is_opened(), "%s was never opened" % id)
			check(LootPlace.of(container).get_contents(container).map(func(stack: ItemStack) -> String: return "%s %d" % [stack.item.id, stack.count]) == expected[id], "%s holds the same" % id)


## A cupboard that was broken up is gone after loading. Its neighbours must not hold more for it.
func test_broken_furniture_changes_nothing_next_door() -> void:
	SandboxSettings.active.world_seed = 79
	SandboxSettings.active.zombie_amount = 0.0
	var main := await start_game()
	var expected := {}
	for container in _get_containers():
		expected[EntityId.of(container)] = JSON.stringify(container.get_grid().to_array())
	main.free()
	main = await start_game()
	var gone := 0
	for piece: Breakable in get_tree().get_nodes_in_group(&"furniture"):
		var building := District.building_at(piece.get_parent() as Node2D)
		if building != null and building != Home.find(self).building and piece.get_parent().get_node_or_null(^"Container") != null and gone < 12:
			piece.receive_hit(1000.0, main.player)
			gone += 1
	var data: Dictionary = JSON.parse_string(JSON.stringify(SessionState.capture(main)))
	main.start_session(SandboxSettings.from_dict(data.settings), data)
	await get_tree().process_frame
	var compared := 0
	for container in _get_containers():
		if LootPlace.of(container) != null and not container.is_opened():
			compared += 1
			check(JSON.stringify(container.get_grid().to_array()) == expected[EntityId.of(container)], "%s holds something else" % EntityId.of(container))
	check(gone == 12 and compared > 70, "%d broken, %d compared" % [gone, compared])


func test_deciding_is_quick() -> void:
	await start_game()
	SandboxSettings.active.world_seed = 80
	var began := Time.get_ticks_usec()
	LootPlace.decide_all(get_tree())
	var took := (Time.get_ticks_usec() - began) / 1000.0
	print("        the contents of the whole settlement: %.0f ms, once, while it is loaded" % took)
	check(took < 150.0, "%.0f ms" % took)


func test_the_settings_count_everywhere() -> void:
	await start_game()
	var sums := {}
	for amount: float in [0.5, 1.0, 1.5]:
		SandboxSettings.active.loot_amount = amount
		for world in 15:
			SandboxSettings.active.world_seed = 2900 + world
			for container in _get_containers():
				if LootPlace.of(container) != null:
					sums[amount] = sums.get(amount, 0) + _look_into(container).size()
	check(sums[0.5] < sums[1.0] * 0.7 and sums[1.5] > sums[1.0] * 1.25, "scarce and plenty: %s" % sums)
