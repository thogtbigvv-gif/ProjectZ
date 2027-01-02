extends TestSuite
## What is in the bag and the cupboards, what the body has, what every screen shows and what is
## saved are always the same thing.

const NEEDS: Array[StringName] = [&"Satiety", &"Hydration", &"Warmth", &"Rest"]


func after_each() -> void:
	for file in DirAccess.get_files_at(SaveFile.directory):
		DirAccess.remove_absolute(SaveFile.directory.path_join(file))
	await super()


# --- what is used up --------------------------------------------------------------------------------

## Exactly as much as it says, one piece, and what is left of it. On every screen in the same moment.
func test_all_food_does_what_it_says() -> void:
	var main := await _calm_story()
	var player := main.player
	var screen := main.inventory_screen
	player.needs.rate = 0.0
	player.rest.rate = 0.0
	player.body_temperature.set_physics_process(false)
	for id in ItemDatabase.get_all():
		var item := ItemDatabase.get_item(id)
		var food := item.find(UsableProperties) as ConsumableProperties
		if food == null:
			continue
		_empty(main)
		player.inventory.grid.add(ItemDatabase.make(item.id, mini(2, item.max_stack)))
		var stack := player.inventory.grid.stacks[0]
		var number := stack.count
		player.needs.set_values(40.0, 40.0)
		player.health.current = 50.0
		player.rest.set_value(40.0)
		player.body_temperature.set_value(35.0)
		var warmth := player.body_temperature.get_ratio() * 100.0
		screen.open()
		screen._select(stack, player.inventory.grid)
		await get_tree().process_frame
		var gauges := screen.get_node(^"%Gauges") as NeedGauges
		for pair: Array in [[&"Satiety", 40.0 + food.satiety], [&"Hydration", 40.0 + food.hydration]]:
			var bar := gauges.get_node(NodePath(pair[0])) as StatBar
			check(is_equal_approx(bar.preview if bar.preview >= 0.0 else 0.4, clampf(pair[1], 0.0, 100.0) / 100.0), "%s: %s shows beforehand what it brings" % [item.id, pair[0]])
		screen._use_selected()
		check(player.item_use.is_busy() and player.needs.satiety == 40.0, "%s: nothing until it is eaten" % item.id)
		await wait_for(func() -> bool: return not player.item_use.is_busy(), 20.0)
		check_near(player.needs.satiety, clampf(40.0 + food.satiety, 0.0, 100.0), 0.01, "%s: food" % item.id)
		check_near(player.needs.hydration, clampf(40.0 + food.hydration, 0.0, 100.0), 0.01, "%s: water" % item.id)
		check_near(player.health.current, clampf(50.0 + food.health, 0.0, 100.0), 0.01, "%s: health" % item.id)
		check_near(player.rest.value, clampf(40.0 + food.rest, 0.0, 100.0), 0.01, "%s: rest" % item.id)
		check(player.body_temperature.get_ratio() * 100.0 > warmth if food.warmth > 0.0 else is_equal_approx(player.body_temperature.get_ratio() * 100.0, warmth), "%s: warmth" % item.id)
		check(player.inventory.grid.count_of(item.id) == number - 1, "%s: one is gone" % item.id)
		if not food.leaves.is_empty():
			check(player.inventory.grid.count_of(food.leaves) == 1, "%s: leaves %s" % [item.id, food.leaves])
		await get_tree().process_frame
		await get_tree().process_frame
		_check_screens(main, item.id)
	screen.close()


## Every dish and everything that can be built: what it costs is gone, what it makes is there, and
## nothing else has changed anywhere in the house.
func test_making_things_costs_what_it_says() -> void:
	var main := await _calm_story()
	var home := main.sister.home
	var stove := home.get_stove()
	read_all_books(main)
	var toolbox := home.building.find_children("*", "Toolbox", true, false)[0] as Toolbox
	for place: Node2D in [stove, toolbox]:
		_stand_at(main, place)
		_empty(main)
		var grids := Stores.around(main.player).grids
		check(grids.size() > 3, "bag and cupboards")
		if place == toolbox:
			for door in home.get_doors():
				door.repair()
		stove.load_state({fuel = 300.0})
		stove.ignite(main.player)
		var works: Array[Work] = stove.get_cooking(main.player) if place == stove else home.get_work() + Crafting.get_making(main.player, true)
		for skill in Skill.get_all():
			main.player.deeds.add(StringName("taught_" + skill.id), Skill.POINTS[-1] * 2)
		for work in works:
			if work.is_done:
				continue
			_empty(main)
			if not work.tool.is_empty():
				main.player.inventory.grid.add(ItemDatabase.make(Tools.KINDS[work.tool][0]))
			var given := work.costs.duplicate()
			for id: StringName in given:         # half of it here, half there, and one too many
				given[id] += 1
				for i in given[id]:
					var is_in := grids[i % 2].add(ItemDatabase.make(id)) or grids.any(func(grid: InventoryGrid) -> bool: return grid.add(ItemDatabase.make(id)))
					check(is_in, "%s: room for %s" % [work.id, id])
			var before := _count_all(main)
			var fuel := stove.get_minutes_left()
			var recipe: Recipe = null
			for other in Recipe.get_all([Recipe.Place.STOVE, Recipe.Place.BENCH, Recipe.Place.ANYWHERE]):
				if work.id in ["cook_" + other.id, "make_" + other.id]:
					recipe = other
					var asked := Work.new()
					other.demand(asked, main.player)
					work.problem = asked.problem
					check(work.problem.is_empty(), "%s: a master can" % work.id)
			main.player.task.cancel()
			check(work.begin(main.player, "TASK_BUILD"), "%s: begins" % work.id)
			check(not work.begin(main.player, "TASK_BUILD"), "%s: and not a second time" % work.id)
			check(_count_all(main) == before, "%s: nothing is taken yet" % work.id)
			await wait_for(func() -> bool: return not main.player.task.is_busy(), work.seconds + 2.0)
			var expected := before.duplicate()
			for id in work.costs:
				expected[id] -= work.costs[id]
			if recipe != null:
				var one_more := int(recipe.count > 1 and _count_all(main)[recipe.makes] == recipe.count + 1)
				expected[recipe.makes] = expected.get(recipe.makes, 0) + recipe.count + one_more
				for id in recipe.leaves:
					expected[id] = expected.get(id, 0) + recipe.leaves[id]
				check_near(stove.get_minutes_left(), fuel - recipe.fuel_minutes, 5.0, "%s: from the fire" % work.id)
			for id: StringName in expected.keys():
				if expected[id] == 0:
					expected.erase(id)
			check(_count_all(main) == expected, "%s: %s, expected %s" % [work.id, _count_all(main), expected])


## A full bag and full cupboards: what comes out of the pot lies on the floor, and he says so.
func test_nothing_is_lost_when_there_is_no_room() -> void:
	var main := await _calm_story()
	var stove := main.sister.home.get_stove()
	_stand_at(main, stove)
	_empty(main)
	stove.load_state({fuel = 300.0})
	stove.ignite(main.player)
	for id: StringName in [&"flour", &"water_bottle"]:                # two of each: no place gets free
		main.player.inventory.grid.add(ItemDatabase.make(id, 2))
	for grid in Stores.around(main.player).grids:
		while grid.add(ItemDatabase.make(&"bandage", 5)):
			pass
	main.notices.clear()
	for work in stove.get_cooking(main.player):
		if work.id == "cook_boortsog":
			check(work.begin(main.player, "TASK_COOK"), "flour and water")
	await wait_for(func() -> bool: return not main.player.task.is_busy(), 9.0)
	await get_tree().process_frame
	var lying := {}
	for pile: GroundPile in get_tree().get_nodes_in_group(&"ground_piles"):
		for stack in pile.container.get_grid().stacks:
			lying[stack.item.id] = lying.get(stack.item.id, 0) + stack.count
	var there := Stores.around(main.player)
	check(there.count(&"boortsog") + lying.get(&"boortsog", 0) == 6 and there.count(&"empty_bottle") + lying.get(&"empty_bottle", 0) == 1, "all of it is somewhere, on the floor: %s" % lying)
	var made := [&"boortsog", &"empty_bottle"].filter(func(id: StringName) -> bool: return lying.has(id))
	check(not made.is_empty(), "and not all of it had room")
	for id: StringName in made:
		var words := tr("NOTICE_AT_YOUR_FEET") % tr(ItemDatabase.get_item(id).name_key)
		check(main.notices.find_children("*", "Label", true, false).any(func(label: Label) -> bool: return label.is_visible_in_tree() and label.text == words), "he says so: " + words)


## Food from a cupboard: it goes there and nowhere else.
func test_eating_from_a_cupboard() -> void:
	var main := await _calm_story()
	var home := main.sister.home
	_stand_at(main, home.get_stove())
	_empty(main)
	var cupboard := home.building.find_children("*", "LootContainer", true, false).filter(func(one: LootContainer) -> bool: return one.get_grid() in home.get_stores().grids)[0] as LootContainer
	_stand_at(main, cupboard)
	cupboard.get_grid().add(ItemDatabase.make(&"canned_beef", 2))
	main.player.inventory.grid.add(ItemDatabase.make(&"canned_beef", 1))
	main.player.needs.set_values(30.0, 30.0)
	main.inventory_screen.open_container(cupboard)
	main.inventory_screen._select(cupboard.get_grid().stacks[0], cupboard.get_grid())
	main.inventory_screen._use_selected()
	await wait_for(func() -> bool: return not main.player.item_use.is_busy(), 9.0)
	check(cupboard.get_grid().count_of(&"canned_beef") == 1 and main.player.inventory.grid.count_of(&"canned_beef") == 1, "one of the two in the cupboard")
	check(main.player.needs.satiety > 40.0, "and he is less hungry: %.0f" % main.player.needs.satiety)
	await get_tree().process_frame
	_check_screens(main, "from a cupboard")


# --- what is saved ----------------------------------------------------------------------------------

## Everything that this chapter of polishing has touched comes back exactly as it was.
func test_supplies_and_condition_come_back() -> void:
	var main := await _calm_story()
	var player := main.player
	var home := main.sister.home
	_stand_at(main, home.get_stove())
	_empty(main)
	var grid := player.inventory.grid
	for id: StringName in [&"rucksack", &"axe"]:
		grid.add(ItemDatabase.make(id))
		check(player.inventory.equip(grid.stacks[-1]), "puts on: %s" % id)
	player.inventory.get_equipped(ItemDefinition.Slot.HAND).durability *= 0.4
	for pair: Array in [[&"canned_beef", 2], [&"bandage", 3], [&"nails", 5], [&"wooden_plank", 1]]:
		grid.add(ItemDatabase.make(pair[0], pair[1]))
	home.get_stores().grids[0].add(ItemDatabase.make(&"flour", 2))
	home.get_stores().grids[1].add(ItemDatabase.make(&"water_bottle", 2))
	home.build(Home.get_upgrades().filter(func(upgrade: HomeUpgrade) -> bool: return upgrade.id == &"insulation")[0])
	home.get_stove().load_state({fuel = 77.0})
	player.needs.set_values(37.0, 8.0)
	player.rest.set_value(22.0)
	player.health.current = 44.0
	player.body_temperature.set_value(34.6)
	var bag := grid.to_array()
	var stores := _count_all(main)
	var wear := player.inventory.get_equipped(ItemDefinition.Slot.HAND).get_condition()
	check(main.save_game(), "saved")
	_empty(main)
	player.needs.set_values(100.0, 100.0)
	check(main.load_game(), "loaded")
	player = main.player
	home = main.sister.home
	check(player.inventory.grid.to_array() == bag, "the bag, every piece in its place: %s, %s" % [player.inventory.grid.to_array(), bag])
	check(_count_all(main) == stores, "the cupboards: %s, %s" % [_count_all(main), stores])
	check(is_equal_approx(player.inventory.get_equipped(ItemDefinition.Slot.HAND).get_condition(), wear), "the worn axe")
	check(home.get_level(&"insulation") == 1, "what was built")
	check_near(home.get_stove().fuel_minutes, 77.0, 1.0, "the wood in the stove")
	check_near(player.needs.satiety, 37.0, 0.2, "hunger")
	check_near(player.needs.hydration, 8.0, 0.2, "thirst")
	check_near(player.rest.value, 22.0, 0.2, "rest")
	check_near(player.health.current, 44.0, 0.2, "health")
	check_near(player.body_temperature.value, 34.6, 0.2, "warmth")
	# At once, without a frame in between: the HUD of the new session, not of the old one.
	main.hud.refresh()
	var gauges := main.hud.get_node(^"%Needs") as NeedGauges
	check_near((gauges.get_node(^"Satiety") as StatBar).get_ratio(), 0.37, 0.01, "the HUD shows it")
	check((gauges.get_node(^"Hydration") as StatBar).level == Condition.Level.DANGER, "in red")
	main.set_paused(false)
	main.inventory_screen.open()
	await get_tree().process_frame
	_check_screens(main, "after loading")


## Saved while he cooks: the material is still there, and the dish is not.
func test_saving_in_the_middle_of_cooking() -> void:
	var main := await _calm_story()
	var stove := main.sister.home.get_stove()
	_stand_at(main, stove)
	_empty(main)
	stove.load_state({fuel = 300.0})
	stove.ignite(main.player)
	main.player.inventory.grid.add(ItemDatabase.make(&"borts"))
	main.player.inventory.grid.add(ItemDatabase.make(&"water_bottle"))
	for work in stove.get_cooking(main.player):
		if work.id == "cook_soup_borts":
			work.begin(main.player, "TASK_COOK")
	await seconds(1.0)
	check(main.player.task.is_busy() and main.save_game(), "saved over the pot")
	await wait_for(func() -> bool: return not main.player.task.is_busy(), 9.0)
	check(_count_all(main).get(&"hot_soup") == 2, "it gets done")
	check(main.load_game(), "back again")
	check(_count_all(main) == {&"borts": 1, &"water_bottle": 1}, "as if he had not begun: %s" % _count_all(main))
	check(not main.player.task.is_busy(), "and nothing goes on")


# --- helpers ----------------------------------------------------------------------------------------

func _calm_story() -> Main:
	var main := await start_story()
	main.story.is_paused = true
	return main


func _stand_at(main: Main, thing: Node2D) -> void:
	main.player.global_position = PathFollower.nearest_walkable(main.player, thing.global_position)
	main.player.reset_physics_interpolation()


func _empty(main: Main) -> void:
	main.player.inventory.grid.restore([])
	for grid in main.sister.home.get_stores().grids:
		grid.restore([])


func _count_all(main: Main) -> Dictionary:
	var result := {}
	var grids := main.sister.home.get_stores().grids
	grids.append(main.player.inventory.grid)
	for grid in grids:
		for stack in grid.stacks:
			result[stack.item.id] = result.get(stack.item.id, 0) + stack.count
	return result


## The bars of the HUD and of the bag, the load, and what the open grids draw.
func _check_screens(main: Main, about: String) -> void:
	var player := main.player
	main.hud.refresh()
	var truth := {&"Satiety": player.needs.satiety / 100.0, &"Hydration": player.needs.hydration / 100.0, &"Warmth": player.body_temperature.get_ratio(), &"Rest": player.rest.value / 100.0}
	for id in NEEDS:
		for gauges: Node in [main.hud.get_node(^"%Needs"), main.inventory_screen.get_node(^"%Gauges")]:
			check_near((gauges.get_node(NodePath(id)) as StatBar).get_ratio(), clampf(truth[id], 0.0, 1.0), 0.005, "%s: %s in %s" % [about, id, gauges.get_path()])
	var grid := player.inventory.grid
	check((main.inventory_screen.get_node(^"%Weight") as Label).text.contains("%.1f" % grid.get_weight()), "%s: the weight, %s" % [about, (main.inventory_screen.get_node(^"%Weight") as Label).text])
	check(main.inventory_screen.player.inventory.grid == grid, "%s: the same bag" % about)
