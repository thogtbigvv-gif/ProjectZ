extends TestSuite
## Containers, what is in them, and things on the ground.

const REQUIRED := ["refrigerator", "kitchen_cabinet", "wardrobe", "storage_box", "shop_shelf", "medical_cabinet"]


func after_each() -> void:
	SandboxSettings.active = SandboxSettings.new()
	await super()


func _type(id: String) -> LootContainerType:
	return load("res://data/containers/%s.tres" % id) as LootContainerType


## What a kind of container holds on average over many worlds: item ID -> count.
func _tally(id: String, worlds := 400, amount := 1.0) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	var result := {}
	for i in worlds:
		rng.seed = hash("%s %d" % [id, i])
		for stack in _type(id).loot.roll(rng, amount):
			result[stack.item.id] = result.get(stack.item.id, 0) + stack.count
	return result


## What somebody finds who opens `container` in the world of the active settings.
func _look_into(container: LootContainer) -> Array[ItemStack]:
	container._grid = null
	return container.get_grid().stacks


func _get_containers() -> Array[LootContainer]:
	var result: Array[LootContainer] = []
	result.assign(get_tree().get_nodes_in_group(&"containers"))
	return result


# --- tables -----------------------------------------------------------------------------------

func test_every_table_is_sound() -> void:
	for file in ResourceLoader.list_directory("res://data/containers/"):
		var type := load("res://data/containers/" + file) as LootContainerType
		check(String(type.id) == file.get_basename(), "%s has the ID %s" % [file, type.id])
		check(tr(type.name_key) != type.name_key, "%s has no name" % file)
		if type.id in [&"ground", &"branches", &"big_chest", &"wood_rack", &"weapon_rack", &"basket", &"jar_rack", &"medicine_chest", &"parts_cabinet"]:       # empty until somebody puts something in
			check(type.loot == null or type.loot.rolls_max == 0, "%s has loot" % file)
			continue
		check(type.loot.rolls_min >= 1 and type.loot.rolls_max >= type.loot.rolls_min, "%s: rolls" % file)
		for entry in type.loot.entries:
			check(entry.item != null and entry.weight > 0.0, "%s: broken entry" % file)
			check(entry.count_min >= 1 and entry.count_max >= entry.count_min and entry.count_max <= entry.item.max_stack * 2, "%s: %s count" % [file, entry.item.id])
			var fits := InventoryGrid.new(type.columns, type.rows, type.capacity_kg)
			check(fits.add(ItemStack.create(entry.item, 1)), "%s is too small for %s" % [file, entry.item.id])


func test_six_kinds_with_different_contents() -> void:
	var seen := {}
	for id: String in REQUIRED:
		var entries := _type(id).loot.entries.map(func(entry: LootEntry) -> StringName: return entry.item.id)
		entries.sort()
		check(str(entries) not in seen, "%s has the same table as %s" % [id, seen.get(str(entries), "")])
		seen[str(entries)] = id


func test_contents_suit_the_container() -> void:
	var expected := {
		refrigerator = [ItemDefinition.Category.FOOD, ItemDefinition.Category.DRINK],
		shop_shelf = [ItemDefinition.Category.FOOD, ItemDefinition.Category.DRINK, ItemDefinition.Category.TOOL],
		medical_cabinet = [ItemDefinition.Category.MEDICAL],
		wardrobe = [ItemDefinition.Category.CLOTHING, ItemDefinition.Category.BAG, ItemDefinition.Category.MEDICAL, ItemDefinition.Category.MATERIAL, ItemDefinition.Category.TOY],
	}
	for id: String in expected:
		for item_id: StringName in _tally(id):
			check(ItemDatabase.get_item(item_id).category in expected[id], "%s in a %s" % [item_id, id])
	var weapons := func(id: String) -> int:
		var tally := _tally(id)
		return tally.keys().reduce(func(sum: int, item_id: StringName) -> int:
			return sum + (tally[item_id] if ItemDatabase.get_item(item_id).category == ItemDefinition.Category.WEAPON else 0), 0)
	for id: String in REQUIRED:
		check(id == "storage_box" or weapons.call(id) < weapons.call("storage_box"), "boxes are where weapons are: %d, %s has %d" % [weapons.call("storage_box"), id, weapons.call(id)])


func test_rarity_belongs_to_the_item() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var table := LootTable.new()
	table.empty_chance = 0.0
	table.rolls_min = 1
	table.rolls_max = 1
	for id: StringName in [&"rag", &"bandage", &"antiseptic", &"first_aid_kit"]:
		var entry := LootEntry.new()
		entry.item = ItemDatabase.get_item(id)
		table.entries.append(entry)
	var found := {}
	for _i in 4000:
		var id := table.roll(rng)[0].item.id
		found[id] = found.get(id, 0) + 1
	check(found[&"rag"] > found[&"bandage"] * 1.6 and found[&"bandage"] > found[&"antiseptic"] * 2 and found[&"antiseptic"] > found[&"first_aid_kit"] * 1.8,
			"suited to the place alike, but not equally common: %s" % found)


func test_a_place_can_have_its_own_loot() -> void:
	var main := await start_game()
	var kinds := {}
	for container: LootContainer in get_tree().get_nodes_in_group(&"containers"):
		check(container.get_loot() != null, "%s has loot" % EntityId.of(container))
		kinds.get_or_add(container.type.id, {})[container.get_loot().resource_path] = true
	check(kinds[&"shop_shelf"].size() >= 3, "the shop has shelves for different things: %s" % kinds[&"shop_shelf"])
	check(kinds[&"wardrobe"].size() >= 2, "people wore different things")
	# The same container in the same world: less stock, less in it.
	var shelf := (load("res://world/props/baked/shelf_x.tscn") as PackedScene).instantiate() as Prop
	shelf.stock = 0.2
	main.district.sorted.add_child(shelf)
	var container := shelf.get_node(^"Container") as LootContainer
	var sums := {}
	for stock: float in [0.2, 1.0]:
		var sum := 0
		for i in 300:
			var rng := RandomNumberGenerator.new()
			rng.seed = i
			sum += container.get_loot().roll(rng, stock).size()
		sums[stock] = sum
	check(is_equal_approx(container.stock, 0.2) and sums[0.2] < sums[1.0] * 0.35, "a plundered shelf holds little: %s" % sums)


## Water and food for how many days? Averages over many worlds.
func test_the_district_is_worth_a_few_days() -> void:
	var main := await start_game()
	var containers := _get_containers()
	const WORLDS := 60
	var total := {}
	var weapons := 0.0
	var first := {}
	for world in WORLDS:
		SandboxSettings.active.world_seed = world
		for container in containers:
			for stack in _look_into(container):
				total[stack.item.id] = total.get(stack.item.id, 0.0) + float(stack.count) / WORLDS
				weapons += float(stack.item.category == ItemDefinition.Category.WEAPON and stack.item.id != &"wooden_plank") / WORLDS   # those are for building
				first[stack.item.id] = true
	var food := 0.0
	var water := 0.0
	var gained := {}                                   # first ingredient -> what the best dish makes of one of it
	for recipe in HomeStove.get_recipes():             # what a fire and a pot add to it
		var raw := 0.0
		for id in recipe.costs:
			var eaten := ItemDatabase.get_item(id).find(ConsumableProperties) as ConsumableProperties
			raw += eaten.satiety * recipe.costs[id] if eaten != null else 0.0
		if ItemDatabase.get_item(recipe.makes).find(ConsumableProperties) == null:
			continue
		var more: float = ((ItemDatabase.get_item(recipe.makes).find(ConsumableProperties) as ConsumableProperties).satiety * recipe.count - raw) / recipe.costs.values()[0]
		gained[recipe.costs.keys()[0]] = maxf(gained.get(recipe.costs.keys()[0], 0.0), more)
	var cooked: float = gained.keys().reduce(func(sum: float, id: StringName) -> float: return sum + gained[id] * total.get(id, 0.0), 0.0)
	for id: StringName in total:
		var item := ItemDatabase.get_item(id)
		var eaten := item.find(ConsumableProperties) as ConsumableProperties
		if eaten == null and item.find(TransformProperties) != null and item.category == ItemDefinition.Category.FOOD:
			eaten = ItemDatabase.get_item((item.find(TransformProperties) as TransformProperties).becomes).find(ConsumableProperties) as ConsumableProperties
		if eaten != null:
			food += eaten.satiety * total[id]
			water += eaten.hydration * total[id]
	# A day of 60 minutes with a night's sleep takes about 125 points of food and 200 of water,
	# and a child needs half as much food.
	food /= 185.0
	cooked /= 185.0
	water /= 200.0
	var medicine: float = total[&"bandage"] + total[&"painkillers"] + total[&"antiseptic"] + total[&"first_aid_kit"]
	print("        the district holds food for %.1f days, cooked %.1f, water for %.1f; medicine %.1f (first aid kits %.2f), weapons %.1f (axes %.2f), planks %.0f, firewood %.0f" % [
			food, food + cooked, water, medicine, total[&"first_aid_kit"], weapons, total.get(&"axe", 0.0), total[&"wooden_plank"], total[&"firewood"]])
	check(food > 6.0 and food < 11.0, "food for %.1f days for two" % food)
	check(food + cooked > 10.0 and food + cooked < 18.0, "%.1f if one cooks" % (food + cooked))
	check(water > 1.0 and water < 4.0, "water for %.1f days" % water)
	check(water < food, "water runs out first, and then snow has to be melted")
	check(medicine > 4.0 and medicine < 10.0 and total[&"first_aid_kit"] < 1.0, "medicine is precious: %.1f" % medicine)
	check(weapons > 6.0 and weapons < 12.0 and total.get(&"axe", 0.0) < 1.0, "weapons can be found, good ones rarely: %.1f, %.2f axes" % [weapons, total.get(&"axe", 0.0)])
	var made := {}
	for recipe in Recipe.get_all([Recipe.Place.STOVE, Recipe.Place.BENCH, Recipe.Place.ANYWHERE]):
		made[recipe.makes] = true
		made.merge(recipe.leaves)
	var missing := ItemDatabase.get_all().keys().filter(func(id: StringName) -> bool: return not first.has(id) and not made.has(id))
	check(main.district != null and missing.size() <= 4, "almost everything can be found somewhere or made: %s" % [missing])


func test_weights_and_amount_matter() -> void:
	var normal := _tally("medical_cabinet")
	check(normal[&"bandage"] > normal[&"first_aid_kit"] * 2, "common things are common: %s" % normal)
	var sum := func(tally: Dictionary) -> int: return tally.values().reduce(func(a: int, b: int) -> int: return a + b, 0)
	var ratio: float = float(sum.call(_tally("storage_box", 600, 0.5))) / sum.call(_tally("storage_box", 600, 1.0))
	check(ratio > 0.3 and ratio < 0.6, "half the loot setting finds about half: %.2f" % ratio)


# --- containers in the world ------------------------------------------------------------------------

func test_the_district_has_every_kind() -> void:
	var main := await start_game()
	var kinds := {}
	var ids := {}
	for container: LootContainer in get_tree().get_nodes_in_group(&"containers"):
		var id := EntityId.of(container)
		kinds[String(container.type.id)] = kinds.get(String(container.type.id), 0) + 1
		check("@" in id and id not in ids, "container ID is missing or used twice: '%s'" % id)
		ids[id] = true
	for kind: String in REQUIRED:
		check(kinds.get(kind, 0) >= 1, "no %s in the district" % kind)
	check(main.district != null and ids.size() >= 20, "%d containers" % ids.size())


func test_every_container_can_be_reached() -> void:
	var main := await start_game()
	await remove_zombies(main)
	var map := main.player.get_world_2d().navigation_map
	for door: Door in main.district.find_children("*", "Door", true, false):
		door.unlock()
		door.set_open(true)
	get_tree().call_group(&"mementos", &"set", &"enabled", false)        # one of them hangs above a chest and comes first
	for container: LootContainer in get_tree().get_nodes_in_group(&"containers"):
		var stand := stand_before(container)
		var path := NavigationServer2D.map_get_path(map, main.district.player_start.global_position, stand, true)
		check(not path.is_empty() and path[-1].distance_to(stand) < 2.0, "no way to %s" % EntityId.of(container))
		main.player.global_position = stand
		main.player.interactor.look = Iso.direction(stand, container.global_position)
		await get_tree().physics_frame
		await get_tree().physics_frame
		await get_tree().physics_frame
		main.player.interactor.refresh()
		check(main.player.interactor.focus == container, "standing in front of %s, but the focus is %s" % [EntityId.of(container), main.player.interactor.focus])


func test_the_same_seed_gives_the_same_loot() -> void:
	var look := func() -> Dictionary:
		var main := await start_game()
		var found := {}
		for container: LootContainer in get_tree().get_nodes_in_group(&"containers"):
			found[EntityId.of(container)] = JSON.stringify(container.get_grid().to_array())
		main.free()
		return found
	SandboxSettings.active.world_seed = 7
	var first: Dictionary = await look.call()
	var second: Dictionary = await look.call()
	SandboxSettings.active.world_seed = 8
	var third: Dictionary = await look.call()
	check(first == second, "seed 7 twice")
	check(first != third, "seed 8 is different")
	var different := {}
	for contents: String in first.values():
		different[contents] = true
	check(different.size() > first.size() * 0.6, "containers do not all hold the same")


func test_opening_with_the_keyboard() -> void:
	get_window().size = Vector2i(1280, 720)
	var main := await start_game()
	await remove_zombies(main)
	put(main.player, Vector2(3.35, 5.05))     # in front of the left flat's fridge
	main.camera.snap_to_target()
	key(KEY_W, true)                          # look at it
	key(KEY_A, true)
	await seconds(0.1)
	key(KEY_W, false)
	key(KEY_A, false)
	await seconds(0.3)
	var prompt := main.hud.get_node(^"%Prompt") as InteractionPrompt
	var fridge := main.player.interactor.focus as LootContainer
	var words := prompt.find_children("*", "Label", true, false).map(func(label: Label) -> String: return label.text)
	check(prompt.visible and words == ["E", "Search", "Refrigerator"], "prompt: %s" % [words])
	var above := prompt.get_global_rect().get_center() - fridge.get_viewport().get_canvas_transform() * fridge.get_label_point()
	check(absf(above.x) < 2.0 and above.y < 0.0 and above.y > -24.0, "it hangs above the fridge: %s" % above)
	check(not fridge.is_opened(), "nobody looked inside yet")
	await tap_key(KEY_E)
	await seconds(0.4)
	check(main.player.task.is_busy() and not fridge.is_opened() and not main.inventory_screen.visible, "it takes a moment to look through")
	var took := await wait_for(func() -> bool: return main.inventory_screen.visible, 5.0)
	check_near(took + 0.4, fridge.type.search_seconds, 0.4, "as long as such a thing needs")
	check(main.inventory_screen.visible and main.inventory_screen.other == fridge.get_grid(), "E opens it")
	check((main.inventory_screen.get_node(^"%OtherTitle") as Label).text == "Refrigerator", "title")
	var before := JSON.stringify(fridge.get_grid().to_array())
	await tap_key(KEY_E)
	check(not main.inventory_screen.visible, "E closes it")
	await tap_key(KEY_E)
	await seconds(0.4)
	check(main.inventory_screen.visible, "and opens it again, without searching it twice")
	check(JSON.stringify(fridge.get_grid().to_array()) == before, "contents stay the same")
	check(fridge.get_prompt() == "Open  Refrigerator (searched)", "it remembers the visit: " + fridge.get_prompt())
	key(KEY_S, true)
	key(KEY_D, true)
	await seconds(1.6)
	key(KEY_S, false)
	key(KEY_D, false)
	check(not main.inventory_screen.visible, "walking away closes it")
	fridge.get_grid().stacks.clear()
	check(fridge.get_prompt() == "Open  Refrigerator (empty)" and fridge.is_spent(), "an emptied one says so: " + fridge.get_prompt())


func test_nothing_is_reached_through_walls() -> void:
	var main := await start_game()
	await remove_zombies(main)
	# Behind the block, the fridge is only a wall away.
	put(main.player, Vector2(3.4, 3.6))
	main.player.interactor.look = Vector2(0, 1)
	await seconds(0.3)
	check(main.player.interactor.focus == null, "found %s through the wall" % main.player.interactor.focus)


# --- on the ground ----------------------------------------------------------------------------------

func test_dropping_and_picking_up() -> void:
	var main := await start_game()
	await remove_zombies(main)
	put(main.player, Vector2(20, 20.6))
	main.player.inventory.load_dict({})
	var grid := main.player.inventory.grid
	grid.add(ItemDatabase.make(&"hammer", 1, 0.5))
	grid.add(ItemDatabase.make(&"bandage", 4))
	main.inventory_screen.open()
	main.drop_item(grid.stacks[0], grid)
	main.drop_item(grid.stacks[0], grid)
	await seconds(0.3)
	var piles := get_tree().get_nodes_in_group(&"ground_piles")
	check(piles.size() == 1 and grid.is_empty(), "both on one pile")
	main.inventory_screen.close()
	check(main.player.interactor.focus == (piles[0] as GroundPile).container, "the pile can be used")
	await tap_key(KEY_E)
	await seconds(0.5)
	check(main.inventory_screen.other != null, "opens like any container")
	(main.inventory_screen.get_node(^"%TakeAll") as Button).pressed.emit()
	await get_tree().process_frame
	await get_tree().process_frame
	check(get_tree().get_node_count_in_group(&"ground_piles") == 0, "the empty pile is gone")
	check(grid.count_of(&"hammer") == 1 and grid.count_of(&"bandage") == 4, "all picked up")
	check(main.inventory_screen.visible and main.inventory_screen.other == null, "the backpack stays open")
	await seconds(0.2)
	check(main.player.interactor.focus == null, "nothing left to use")


func test_dropping_worn_things() -> void:
	var main := await start_game()
	await remove_zombies(main)
	put(main.player, Vector2(20, 20.6))
	var carried := main.player.inventory
	carried.load_dict({})
	for id: StringName in [&"rucksack", &"crowbar"]:
		carried.grid.add(ItemDatabase.make(id))
		carried.equip(carried.grid.stacks[0])
	for _i in 4:
		carried.grid.add(ItemDatabase.make(&"canned_beef", 4))
		carried.grid.add(ItemDatabase.make(&"hammer"))
	for _i in 12:
		carried.grid.add(ItemDatabase.make(&"painkillers", 4))
	main.drop_item(carried.get_equipped(ItemDefinition.Slot.HAND), null)
	check(carried.get_equipped(ItemDefinition.Slot.HAND) == null, "crowbar dropped from the hand")
	main.drop_item(carried.get_equipped(ItemDefinition.Slot.BACK), null)
	check(carried.get_equipped(ItemDefinition.Slot.BACK) != null, "a bag that is needed stays on")
	check(main.notices.get_toast() == tr("NOTICE_BAG_IN_USE"), "and says why")


func test_a_new_survivor_has_a_few_things() -> void:
	var main := await start_game()
	check(main.player.inventory.grid.count_of(&"water_bottle") == 1 and main.player.inventory.grid.count_of(&"boortsog") == 2, "starting kit")
	check(main.player.inventory.equipment.is_empty(), "but no weapon")


func test_no_signs_over_a_fight() -> void:
	var main := await start_game()
	await remove_zombies(main)
	put(main.player, Vector2(20.0, 20.0))
	main.item_drops.drop(ItemDatabase.make(&"bandage"), main.player.global_position + Iso.to_screen(Vector2(0.4, 0.0)))
	var prompt := main.hud.get_node(^"%Prompt") as InteractionPrompt
	check(await wait_for(func() -> bool: return prompt.visible, 2.0) >= 0.0, "something to pick up")
	var zombie := main.spawn_zombie(main.player.global_position + Iso.to_screen(Vector2(-2.0, 0.0)), ZombieConfig.find(&"walker"))
	zombie.change_state(&"chase")
	zombie.set_physics_process(false)
	await seconds(0.5)
	check(not prompt.visible, "not with somebody at one's throat")
	zombie.queue_free()
	await seconds(0.5)
	check(prompt.visible, "but afterwards")


## Luck decides what one finds first, never whether the house can be made to hold.
func test_every_world_has_what_the_house_needs() -> void:
	await start_game()
	const WORLDS := 60
	var all := 0
	for world in WORLDS:
		SandboxSettings.active.world_seed = 100 + world
		var there: Dictionary[StringName, int] = {}
		for container in _get_containers():
			for stack in _look_into(container):
				there[stack.item.id] = there.get(stack.item.id, 0) + stack.count
		check(there.get(&"felt", 0) >= 4 and there.get(&"sheet_metal", 0) >= 2, "world %d: %s felt, %s metal" % [world, there.get(&"felt", 0), there.get(&"sheet_metal", 0)])
		all += int(there.get(&"felt", 0) >= 6 and there.get(&"sheet_metal", 0) >= 4)
	check(all > WORLDS * 0.65 and all < WORLDS, "everything in most of them, not in all: %d of %d" % [all, WORLDS])
