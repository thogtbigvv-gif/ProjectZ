extends TestSuite
## The house of the siblings: the stove and what is cooked on it, what one can build and what
## it changes, traps and snares, and who finds the way there.

const WALKER := "res://entities/zombie/walker.tres"
const WINDOWS: Array[Vector2i] = [Vector2i(1280, 720), Vector2i(1024, 768), Vector2i(2400, 1080)]


func before_each() -> void:
	SandboxSettings.active = SandboxSettings.new()


func after_each() -> void:
	SandboxSettings.active = SandboxSettings.new()
	TranslationServer.set_locale("en")
	await super()


# --- the house ------------------------------------------------------------------------------------

func test_the_house_has_everything() -> void:
	var main := await start_story()
	var home := main.sister.home
	check(home.get_stove() != null and home.get_front_door() != null, "a stove and a front door")
	check(home.get_outer_doors().size() == 3 and home.get_windows().size() >= 5, "two gates; windows: %d" % home.get_windows().size())
	var names := home.get_doors().map(func(door: Door) -> String: return home.get_door_name(door))
	for name: String in ["DOOR_GATE", "DOOR_BACK_GATE", "DOOR_FRONT", "DOOR_INNER"]:
		check(name in names, "%s is missing: %s" % [name, names])
	check(home.building.find_children("*", "RestSpot", true, false).size() >= 3, "a bed for him, one for her, somewhere to sit")
	check(home.building.find_children("*", "Memento", true, false).size() >= 5, "things to remember by")
	check(home.get_stores().grids.size() >= 7, "cupboards: %d" % home.get_stores().grids.size())
	var stores := home.get_stores()
	check(Facts.get_food_days(stores) > 0.5 and Facts.get_food_days(stores) < 4.0, "food for a while, not for the winter: %.1f days" % Facts.get_food_days(stores))
	check(stores.count(&"axe") == 1, "father's axe")
	check(home.is_inside(main.player.global_position) and home.is_in_yard(main.player.global_position), "he is at home")
	put(main.player, Vector2(10.0, 12.6))
	check(not home.is_inside(main.player.global_position) and not home.is_in_yard(main.player.global_position), "and now he is not")


func test_the_cupboards_are_known() -> void:
	var main := await start_story()
	var home := main.sister.home
	for container: LootContainer in home.building.find_children("*", "LootContainer", true, false):
		check(container.get_work_seconds() == 0.0 and container.get_action() == tr("ACTION_OPEN"), "he knows what is in it: " + container.get_prompt())
		check(not container.get_subject().contains(tr("CONTAINER_EMPTY")) or container.is_familiar, "nobody searches his own cupboard")
	check(Stores.around(main.player).grids.size() == home.get_stores().grids.size() + 1, "at home he reaches everything")
	put(main.player, Vector2(10.0, 12.6))
	check(Stores.around(main.player).grids.size() == 1, "elsewhere only his bag")


# --- the stove ------------------------------------------------------------------------------------

func test_the_stove_panel() -> void:
	var main := await start_story()
	var stove := main.sister.home.get_stove()
	_stand_at(main, stove)
	stove.interact(main.player)
	check(main.stove_panel.is_open(), "it opens")
	var wood := Stores.around(main.player).count(&"firewood")
	var left := stove.get_minutes_left()
	check(wood >= 4, "there is wood: %d" % wood)
	main.stove_panel.press("fuel_firewood")
	check(stove.get_minutes_left() > left + 5.0 and Stores.around(main.player).count(&"firewood") == wood - 1, "one log more")
	for _i in 60:
		if not stove.has_room():
			break
		main.player.inventory.grid.add(ItemDatabase.make(&"firewood"))
		main.stove_panel.press("fuel_firewood")
	check(not stove.has_room(), "until it is full")
	wood = Stores.around(main.player).count(&"firewood")
	main.stove_panel.press("fuel_firewood")
	check(Stores.around(main.player).count(&"firewood") == wood, "then nothing is wasted")
	check("fuel_wooden_plank" not in main.stove_panel.get_entry_ids(), "nobody burns the planks for the windows")


func test_a_fire_that_went_out() -> void:
	var main := await start_story()
	var home := main.sister.home
	var stove := home.get_stove()
	_stand_at(main, stove)
	main.clock.advance(stove.get_minutes_left() + 1.0)
	check(not stove.is_burning, "it goes out")
	var warm := home.get_temperature()
	main.clock.advance(120.0)
	check(home.get_temperature() < warm - 2.0, "the house gets cold: %.1f, %.1f" % [warm, home.get_temperature()])
	stove.interact(main.player)
	check("light" not in main.stove_panel.get_entry_ids(), "no wood, no fire")
	main.stove_panel.press("fuel_firewood")
	check("light" in main.stove_panel.get_entry_ids() and not stove.is_burning, "now it can be lit")
	for grid in Stores.around(main.player).grids:
		grid.restore(grid.snapshot().filter(func(entry: Array) -> bool: return entry[0].item.find(IgniterProperties) == null))
	main.stove_panel.press("light")
	check(not stove.is_burning, "not without a flame")
	main.player.inventory.grid.add(ItemDatabase.make(&"lighter"))
	main.stove_panel.press("light")
	check(stove.is_burning, "it burns again")
	stove.add_fuel(300.0)
	var cold := home.get_temperature()
	main.clock.advance(60.0)
	check(home.get_temperature() > cold + 3.0, "and warms: %.1f, %.1f" % [cold, home.get_temperature()])


## In winter nights everything depends on this.
func test_a_night_with_and_without_a_fire() -> void:
	var results := {}
	for has_fire: bool in [true, false]:
		var main := await start_story()
		main.story.is_paused = true              # no nightmares
		var sister := main.sister
		var home := sister.home
		for door in home.get_doors():
			door.set_open(false)
		main.clock.minutes = 21.5 * 60.0
		home.building.get_climate().temperatures.fill(14.0)
		home.get_stove().load_state({fuel = 600.0 if has_fire else 0.0, is_burning = has_fire})
		sister.needs.load_state({satiety = 90.0, warmth = 90.0, energy = 20.0, bond = 40.0, fear = 5.0, joy = 60.0})
		sister.mind.begin(&"sleep")
		await _until_asleep(sister)
		for _i in 9 * 12:
			main.clock.advance(5.0)
			sister.needs.satiety = 80.0
		var climate := home.building.get_climate()
		results[has_fire] = [sister.needs.warmth, climate.get_temperature_at(sister.global_position), climate.temperatures[4], main.weather.outdoor_temperature]
		main.free()
		await get_tree().physics_frame
	var warm: Array = results[true]
	var cold: Array = results[false]
	check(warm[0] > cold[0] + 40.0, "her warmth in the morning: %.0f with a fire, %.0f without" % [warm[0], cold[0]])
	check(warm[1] > cold[1] + 10.0, "the stove warms the room behind it: %.0f, %.0f" % [warm[1], cold[1]])
	check(warm[2] < cold[2] + 3.0, "but not the store room: %.0f, %.0f" % [warm[2], cold[2]])


func test_nobody_melts() -> void:
	var main := await start_story()
	var home := main.sister.home
	for id: StringName in [&"insulation", &"stove"]:
		_build(home, id)
	for _i in 48:
		home.get_stove().add_fuel(60.0)
		main.clock.advance(30.0)
	check(home.get_temperature() > 18.0 and home.get_temperature() < 30.0, "a day of fire in a well kept house: %.0f" % home.get_temperature())


func test_every_recipe() -> void:
	var main := await start_story()
	var stove := main.sister.home.get_stove()
	_stand_at(main, stove)
	stove.add_fuel(500.0)
	for recipe in HomeStove.get_recipes():
		if recipe.level > 0 and main.player.skills.get_level(recipe.skill) < recipe.level:
			main.stove_panel.close()
			stove.interact(main.player)
			var locked := stove.get_cooking(main.player).filter(func(work: Work) -> bool: return work.id == "cook_" + recipe.id)[0] as Work
			check(not locked.problem.is_empty(), "%s has to be learned" % recipe.id)
			teach(main, recipe.skill, recipe.level)
		if not main.sister.home.has_read(recipe.book):
			main.stove_panel.close()
			stove.interact(main.player)
			var closed := stove.get_cooking(main.player).filter(func(work: Work) -> bool: return work.id == "cook_" + recipe.id)[0] as Work
			check(closed.is_unknown, "%s stands in a book" % recipe.id)
			main.player.deeds.lessons.append(recipe.book)
		if not recipe.upgrade.is_empty():
			main.sister.home.levels[recipe.upgrade] = 1
		main.player.inventory.grid.restore([])
		for grid in main.sister.home.get_stores().grids:
			grid.restore([])
		main.stove_panel.close()                 # it came back after the last dish
		stove.interact(main.player)
		_do(main.stove_panel, "cook_" + recipe.id)
		check(not main.player.task.is_busy(), "%s out of nothing" % recipe.id)
		for id in recipe.costs:
			for _i in recipe.costs[id]:
				main.player.inventory.grid.add(ItemDatabase.make(id))
		var fuel := stove.get_minutes_left()
		main.stove_panel.close()
		stove.interact(main.player)
		_do(main.stove_panel, "cook_" + recipe.id)
		check(main.player.task.is_busy() and not main.stove_panel.is_open(), "%s: he cooks (%s)" % [recipe.id, stove.get_cooking(main.player).filter(func(work: Work) -> bool: return work.id == "cook_" + recipe.id)[0].problem])
		await seconds(recipe.seconds + 0.2)
		var there := Stores.around(main.player)
		check(there.count(recipe.makes) - recipe.count in [0, 1], "%s: %d" % [recipe.id, there.count(recipe.makes)])   # one more if he is good at it or has the kitchen for it
		for id in recipe.costs:
			check(there.count(id) == 0, "%s: %s is used up" % [recipe.id, id])
		for id in recipe.leaves:
			check(there.count(id) == recipe.leaves[id], "%s leaves something" % recipe.id)
		check(stove.get_minutes_left() < fuel - recipe.fuel_minutes + 1.0, "%s: it takes fire" % recipe.id)


## What can be done stands first, and what cannot says why: in the list, beside it and on the button.
func test_what_can_be_made_and_what_is_missing() -> void:
	var main := await start_story()
	var stove := main.sister.home.building.find_children("*", "HomeStove", true, false)[0] as HomeStove
	_stand_at(main, stove)
	_empty_stores(main)
	stove.load_state({fuel = 200.0})
	stove.ignite(main.player)
	_fill_stores(main, {&"borts": 1, &"water_bottle": 2, &"firewood": 1})
	stove.interact(main.player)
	var panel := main.stove_panel
	var ids := panel.get_entry_ids()
	check(ids.find("cook_soup_borts") < ids.find("cook_soup_beef"), "possible before impossible: %s" % [ids])
	var soup := panel._find("cook_soup_borts")
	var beef := panel._find("cook_soup_beef")
	check(not soup.is_dim and soup.note.is_empty() and soup.section == tr("LIST_POSSIBLE") + "  1", "one dish: " + soup.section)
	check(beef.is_dim and beef.note == tr("COST_MISSING") % tr("ITEM_CANNED_BEEF"), "the other says what is missing: " + beef.note)
	panel.choose("cook_soup_beef")
	var button := panel.get_node(^"%Action") as Button
	check(button.disabled and button.text == tr("LIST_MISSING"), "and so does the button: " + button.text)
	var lines := beef.lines.filter(func(line: Condition.Line) -> bool: return not line.icon.is_empty())
	check(lines.size() == 2 and lines[0].icon == &"missing" and lines[0].aside == tr("COST_THERE") % 0 and lines[1].icon == &"check" and lines[1].aside == tr("COST_THERE") % 2, "one of the two is there")
	panel.choose("cook_soup_borts")
	check(not button.disabled and button.text == tr("ACTION_COOK"), "this one can be cooked")
	check(soup.lines[0].text.contains(tr("RECIPE_PORTIONS") % 2), "for how many: " + soup.lines[0].text)
	check(soup.lines.any(func(line: Condition.Line) -> bool: return line.text == tr("COST_FIRE") % 20), "and what it takes from the fire")
	# Somebody else is quicker. The panel notices by itself.
	Stores.around(main.player).take(&"borts")
	panel._action.pressed.emit()
	check(not main.player.task.is_busy(), "nothing begins without material")
	await wait_for(func() -> bool: return button.disabled, 2.0)
	check(button.disabled and panel._find("cook_soup_borts").is_dim, "and it says so")
	stove.load_state({fuel = 0.0})
	panel._refresh()
	check(panel._find("cook_boortsog").note == tr("COST_MISSING") % tr("ITEM_FLOUR"), "what is missing is said before that there is no fire")
	_fill_stores(main, {&"borts": 1})
	panel._refresh()
	check(panel._find("cook_soup_borts").note == tr("STOVE_NEEDS_FIRE"), "everything there but the fire")


## A click too many on "Cook" must not stop the cooking and swing a weapon through the kitchen.
func test_a_double_click_cooks_once() -> void:
	var main := await start_story()
	await remove_zombies(main)
	var stove := main.sister.home.building.find_children("*", "HomeStove", true, false)[0] as HomeStove
	_stand_at(main, stove)
	await seconds(0.1)
	for is_touch: bool in [false, true]:
		main.set_touch_mode(is_touch)
		_empty_stores(main)
		_fill_stores(main, {&"borts": 2, &"water_bottle": 2})
		stove.load_state({fuel = 200.0})
		stove.ignite(main.player)
		await get_tree().process_frame
		stove.interact(main.player)
		main.stove_panel.choose("cook_soup_borts")
		await get_tree().process_frame
		await get_tree().process_frame
		var button := main.stove_panel.get_node(^"%Action") as Button
		var at := button.get_global_rect().get_center()
		for i in 3:
			if is_touch:
				touch(0, at, true)
				touch(0, at, false)
				if i > 0:                    # where the thumb is just now
					main.player.try_attack()
			else:
				_mouse(get_viewport().get_stretch_transform() * at, true, i == 1)
				_mouse(get_viewport().get_stretch_transform() * at, false, false)
			await seconds(0.1)
		check(main.player.task.is_busy() and main.player.state == Player.State.MOVE, "touch %s: still cooking" % is_touch)
		await wait_for(func() -> bool: return not main.player.task.is_busy(), 8.0)
		check(Stores.around(main.player).count(&"hot_soup") == 2, "one pot: %d" % Stores.around(main.player).count(&"hot_soup"))
		check(Stores.around(main.player).count(&"borts") == 1 and Stores.around(main.player).count(&"water_bottle") == 1 and Stores.around(main.player).count(&"empty_bottle") == 1, "paid for once")
		main.stove_panel.close()
		await seconds(0.5)
		check(main.player.try_attack(), "afterwards he can strike again")
		await wait_for(func() -> bool: return main.player.state == Player.State.MOVE, 3.0)
		await seconds(0.3)
	main.set_touch_mode(false)


## Unless somebody is after him: then every click counts.
func test_a_second_click_in_danger_is_a_blow() -> void:
	var main := await start_story()
	await remove_zombies(main)
	main.player.ignore_second_click()
	check(not main.player.try_attack(), "no danger, no blow")
	await seconds(0.5)
	var zombie := main.spawn_zombie(main.player.global_position + Vector2(60, 0), ZombieConfig.find(&"walker"))
	zombie.set_physics_process(false)
	zombie.change_state(&"chase")
	main.player.ignore_second_click()
	check(main.player.try_attack(), "hunted, he strikes")


func test_what_is_gone_when_the_work_is_done() -> void:
	var main := await start_story()
	await remove_zombies(main)
	var stove := main.sister.home.building.find_children("*", "HomeStove", true, false)[0] as HomeStove
	_stand_at(main, stove)
	_empty_stores(main)
	_fill_stores(main, {&"borts": 1, &"water_bottle": 1})
	stove.load_state({fuel = 200.0})
	stove.ignite(main.player)
	stove.interact(main.player)
	_do(main.stove_panel, "cook_soup_borts")
	await seconds(0.3)
	Stores.around(main.player).take(&"borts")
	main.notices.clear()
	await wait_for(func() -> bool: return not main.player.task.is_busy(), 8.0)
	check(main.notices.get_toast() == tr("NOTICE_WORK_NO_MATERIAL"), "he says so: " + main.notices.get_toast())
	check(Stores.around(main.player).count(&"water_bottle") == 1 and Stores.around(main.player).count(&"hot_soup") == 0, "nothing taken, nothing made")


func test_whoever_is_interrupted_has_lost_nothing() -> void:
	var main := await start_story()
	var stove := main.sister.home.get_stove()
	_stand_at(main, stove)
	main.player.inventory.grid.add(ItemDatabase.make(&"raw_hare"))
	stove.interact(main.player)
	_do(main.stove_panel, "cook_roast_hare")
	await seconds(1.0)
	main.player.receive_hit(5.0, null)
	await seconds(6.0)
	var stores := Stores.around(main.player)
	check(stores.count(&"raw_hare") == 1 and stores.count(&"roast_hare") == 0, "the hare is still raw")
	stove.load_state({fuel = 0.0})
	stove.interact(main.player)
	_do(main.stove_panel, "cook_roast_hare")
	check(not main.player.task.is_busy(), "no cooking without a fire")


# --- building -------------------------------------------------------------------------------------

func test_everything_can_be_built() -> void:
	var main := await start_story()
	var home := main.sister.home
	var toolbox := home.building.find_children("*", "Toolbox", true, false)[0] as Toolbox
	_stand_at(main, toolbox)
	read_all_books(main)
	for upgrade in Home.get_upgrades():
		for level in upgrade.levels:
			main.work_panel.close()
			toolbox.interact(main.player)
			check(main.work_panel.is_open(), "%s: the panel opens" % upgrade.id)
			var costs := upgrade.get_step(level + 1).costs
			for id in costs:
				while Stores.around(main.player).take(id):
					pass
			_do(main.work_panel, "build_" + upgrade.id)
			check(not main.player.task.is_busy(), "%s: not without material" % upgrade.id)
			for id in costs:
				check(ItemDatabase.get_item(id) != null, "%s: %s does not exist" % [upgrade.id, id])
				var left := costs[id]
				while left > 0:
					var stack := ItemDatabase.make(id, left)
					left -= stack.count
					Stores.around(main.player).put(stack)
			main.work_panel.close()
			toolbox.interact(main.player)
			var parts := _get_parts(upgrade.id)
			_do(main.work_panel, "build_" + upgrade.id)
			check(main.player.task.is_busy(), "%s: he works" % upgrade.id)
			await seconds(upgrade.get_step(level + 1).seconds + 0.2)
			check(home.get_level(upgrade.id) == level + 1, "%s: level %d" % [upgrade.id, home.get_level(upgrade.id)])
			if upgrade.id not in [&"door", &"windows"]:      # these put braces and boards on
				check(_get_parts(upgrade.id).any(func(part: UpgradePart) -> bool: return part not in parts), "%s %d: one can see it" % [upgrade.id, level + 1])
			home.site.finish()
			for id in costs:
				check(Stores.around(main.player).count(id) == 0, "%s: %s is used up" % [upgrade.id, id])
			main.player.health.current = 100.0
	main.work_panel.close()
	toolbox.interact(main.player)
	if not main.work_panel.is_open():
		toolbox.interact(main.player)
	_do(main.work_panel, "build_door")
	check(not main.player.task.is_busy(), "once is enough")


func test_what_the_upgrades_do() -> void:
	var main := await start_story()
	var home := main.sister.home
	var front := home.get_front_door()
	var hits := front.health.maximum
	_build(home, &"door")
	check(front.health.maximum > hits * 2.0 and front.health.current == front.health.maximum, "a door that holds")
	check(home.get_windows().all(func(window: WindowPane) -> bool: return not window.is_boarded), "nothing on the windows yet")
	_build(home, &"windows")
	check(home.get_windows().all(func(window: WindowPane) -> bool: return window.is_boarded), "boards on all of them")
	var stove := home.get_stove()
	var output: float = stove.type.room_warmth
	_build(home, &"stove")
	check(stove.type.room_warmth > output, "a better stove: %.1f, %.1f" % [output, stove.type.room_warmth])
	var spots := home.building.find_children("*", "RestSpot", true, false)
	_build(home, &"beds")
	check(spots.all(func(spot: RestSpot) -> bool: return spot.extra_bedding > 0.0), "warmer beds")
	var needs := main.sister.needs
	needs.is_asleep = true
	var lost := []
	for has_blankets: bool in [false, true]:
		home.levels.erase(&"beds")
		if has_blankets:
			home.levels[&"beds"] = 1
		main.clock.advance(0.5)
		needs.air = -12.0
		needs.warmth = 80.0
		needs.advance(0.5, 0.4)
		lost.append(80.0 - needs.warmth)
	check(lost[1] < lost[0] * 0.75, "hers too: she loses %.3f, %.3f" % lost)
	var cupboards := home.get_stores().grids.size()
	_build(home, &"chest")
	await seconds(0.1)
	check(home.get_stores().grids.size() == cupboards + 1, "room for more")


func test_felt_keeps_the_warmth() -> void:
	var after := []
	for has_felt: bool in [false, true]:
		var main := await start_story()
		var home := main.sister.home
		if has_felt:
			_build(home, &"insulation")
		home.get_stove().load_state({fuel = 0.0})
		home.building.get_climate().temperatures.fill(18.0)
		for _i in 12:
			main.clock.advance(15.0)
		after.append(home.get_temperature())
		main.free()
		await get_tree().physics_frame
	check(after[1] > after[0] + 1.5, "after three hours without a fire: %.1f, with felt %.1f" % after)


func test_repairs() -> void:
	var main := await start_story()
	var home := main.sister.home
	home.levels.clear()
	var damaged := func() -> Array: return home.get_work().filter(func(work: Work) -> bool: return work.id.begins_with("repair_") or work.id == "window")
	var open := damaged.call().size() as int
	check(open == 1, "the back gate has hung loose since autumn: %d" % open)
	var front := home.get_front_door()
	front.receive_hit(20.0, null)
	home.get_windows()[0].receive_hit(1000.0, null)
	check(damaged.call().size() == open + 2, "a door and a window more")
	for work: Work in damaged.call():
		for id in work.costs:
			main.player.inventory.grid.add(ItemDatabase.make(id, work.costs[id]))
		_stand_at(main, home.building.find_children("*", "Toolbox", true, false)[0])
		check(work.begin(main.player, "TASK_BUILD"), "%s: he can" % work.title)
		await seconds(work.seconds + 0.2)
	check(damaged.call().is_empty() and front.health.current == front.health.maximum, "all whole again")
	check(home.get_windows()[0].is_boarded, "boards instead of glass")
	check(home.is_yard_closed(), "the yard can be shut")


func test_building_is_saved() -> void:
	var main := await start_story()
	var home := main.sister.home
	for upgrade in Home.get_upgrades():
		_build(home, upgrade.id)
	await seconds(0.1)
	var chest := _part(&"chest").find_children("*", "LootContainer", true, false)[0] as LootContainer
	chest.get_grid().restore([])
	chest.get_grid().add(ItemDatabase.make(&"boortsog", 3))
	home.get_front_door().receive_hit(30.0, null)
	var strength := home.get_front_door().health.current
	var trap := get_tree().get_nodes_in_group(&"traps").filter(func(one: Trap) -> bool: return one.kind == &"nails")[0] as Trap
	trap.load_state({uses = 1})
	var snare := get_tree().get_first_node_in_group(&"snares") as Snare
	snare.load_state({catch = true})
	home.add_drawing()
	home.add_drawing()
	home.add_drawing()
	home.get_stove().add_fuel(200.0)
	var fuel := home.get_stove().fuel_minutes
	check(main.save_game() and main.load_game(), "saved and loaded")
	await seconds(0.1)
	home = main.sister.home
	for upgrade in Home.get_upgrades():
		check(home.get_level(upgrade.id) == 1, "%s is still there" % upgrade.id)
	chest = _part(&"chest").find_children("*", "LootContainer", true, false)[0] as LootContainer
	check(chest.get_grid().count_of(&"boortsog") == 3 and chest.get_grid().stacks.size() == 1, "and what is in the chest")
	check_near(home.get_front_door().health.current, strength, 0.1, "the dent in the door")
	check(home.get_front_door().health.maximum > 100.0, "which is still the strong one")
	check(get_tree().get_nodes_in_group(&"traps").any(func(one: Trap) -> bool: return one.kind == &"nails" and one.uses_left == 1), "the bent nails")
	check((get_tree().get_first_node_in_group(&"snares") as Snare).has_catch, "the hare in the snare")
	check(home.drawings == 3 and (home.building.get_node(^"Hangings/DrawingsN2") as CanvasItem).visible, "her pictures")
	check_near(home.get_stove().fuel_minutes, fuel, 0.6, "the wood in the stove")


# --- uninvited -------------------------------------------------------------------------------------

func test_nails_and_tins() -> void:
	var main := await start_story()
	var home := main.sister.home
	_build(home, &"nails")
	_build(home, &"tins")
	await seconds(0.1)
	var told: Array[StringName] = []
	for trap: Trap in get_tree().get_nodes_in_group(&"traps"):
		trap.sprung.connect(func(which: Trap, _zombie: Zombie) -> void: told.append(which.kind))
		var zombie := main.spawn_zombie(trap.global_position + Iso.to_screen(Vector2(3.0, 0.0)), load(WALKER))
		await seconds(0.1)
		check(told.is_empty(), "%s: not before" % trap.kind)
		var health := zombie.health.current
		zombie.global_position = trap.global_position
		await seconds(0.3)
		check(told == ([trap.kind] as Array[StringName]), "%s: once: %s" % [trap.kind, told])
		check((zombie.health.current < health) == (trap.kind == &"nails"), "%s: %.0f of %.0f" % [trap.kind, zombie.health.current, health])
		if trap.kind == &"nails":
			check(zombie.is_down() or zombie.state_id == &"stagger", "it stumbles: %s" % zombie.state_id)
			check(trap.uses_left == trap.uses - 1, "it wears out")
		else:
			var notices := main.notices.find_children("*", "Label", true, false)
			check(notices.any(func(label: Label) -> bool: return label.text.contains(tr("NOTICE_TINS"))), "he hears it")
		zombie.free()
		told.clear()
		main.player.global_position = trap.global_position
		await seconds(0.2)
		check(told.is_empty(), "%s: he knows where it is" % trap.kind)
		main.player.global_position = home.get_centre()


func test_worn_nails_can_be_mended() -> void:
	var main := await start_story()
	var home := main.sister.home
	_build(home, &"nails")
	await seconds(0.1)
	var trap := get_tree().get_first_node_in_group(&"traps") as Trap
	check(not home.get_work().any(func(work: Work) -> bool: return work.id == "trap"), "nothing to do yet")
	trap.load_state({uses = 0})
	check(trap.is_worn_out(), "all bent")
	var zombie := main.spawn_zombie(trap.global_position, load(WALKER))
	await seconds(0.3)
	check(zombie.health.current == zombie.health.maximum, "it does nothing any more")
	home.get_work().filter(func(work: Work) -> bool: return work.id == "trap")[0].finish.call()
	check(trap.uses_left == trap.uses, "as good as new")


func test_a_hare_now_and_then() -> void:
	var main := await start_story()
	var home := main.sister.home
	_build(home, &"snares")
	await seconds(0.1)
	var snare := get_tree().get_first_node_in_group(&"snares") as Snare
	main.clock.advance((23.0 - main.clock.hour) * 60.0)
	check(not snare.has_catch, "nothing before the morning")
	var hares := 0
	for _i in 40:
		main.clock.minutes += 1440.0 - 1.0
		main.clock.advance(1.0)
		main.sister.needs.satiety = 90.0
		main.sister.needs.health = 100.0
		if snare.has_catch:
			hares += 1
			snare.interact(main.player)
			main.player.inventory.grid.restore([])
	check(hares > 8 and hares < 30, "%d hares in 40 nights" % hares)
	snare.load_state({catch = true})
	snare.interact(main.player)
	check(main.player.inventory.grid.count_of(&"raw_hare") == 1 and not snare.has_catch, "into the bag")


func test_a_well_kept_house_is_left_alone() -> void:
	var main := await start_story()
	var home := main.sister.home
	for door in home.get_outer_doors():
		door.repair()
		door.set_open(false)
	var bare := home.get_exposure()
	_build(home, &"windows")
	var boarded := home.get_exposure()
	check(boarded < bare * 0.75, "light behind bare windows: %.2f, %.2f" % [bare, boarded])
	for door in home.get_outer_doors():
		if home.get_door_name(door) == "DOOR_GATE":
			door.receive_hit(10000.0, null)
	check(home.get_exposure() > boarded * 1.4, "an open yard")


## What he does for the house is also done for her.
func test_a_sound_house_lets_her_sleep() -> void:
	var main := await start_story()
	var home := main.sister.home
	for door in home.get_outer_doors():
		door.repair()
	var sound := home.get_worry()
	var unease := main.sister.senses.get_unease()
	check(sound == 0.0, "nothing to worry about: %.0f" % sound)
	home.get_windows()[0].receive_hit(100000.0, null)
	check(home.get_worry() > sound + 5.0 and main.sister.senses.get_unease() > unease + 5.0, "a broken window")
	home.get_front_door().receive_hit(100000.0, null)
	check(home.get_worry() > sound + 20.0, "and no front door: %.0f" % home.get_worry())
	home.get_front_door().repair()
	home.get_windows()[0].board_up()
	check(home.get_worry() <= sound + 3.0, "boards and a door that shuts: %.0f" % home.get_worry())
	home.get_windows()[0].load_state({})
	_build(home, &"door")
	_build(home, &"windows")
	check(home.get_worry() < sound - 4.0 and main.sister.senses.get_unease() < unease - 4.0, "a strong door and shutters")


func test_somebody_comes() -> void:
	var main := await start_story()
	var home := main.sister.home
	for i in 6:
		main.spawn_zombie(PathFollower.nearest_walkable(main.player, home.get_centre() + Iso.to_screen(Vector2(9.0 + i, -9.0))), load(WALKER))
	await seconds(0.2)
	main.clock.minutes = 12.0 * 60.0
	check(main.home_watch.get_risk() == 0.0, "the first day is quiet")
	main.clock.minutes = 36.0 * 60.0
	var risk := main.home_watch.get_risk()
	check(risk > 0.01 and risk <= HomeWatch.MOST_LIKELY, "later it is not: %.3f an hour" % risk)
	put(main.player, Vector2(10.0, 12.6))
	var visited: Array[Zombie] = []
	main.home_watch.visited.connect(func(zombie: Zombie) -> void: visited.append(zombie))
	var visitor := main.home_watch.send()
	check(visitor != null and visited == ([visitor] as Array[Zombie]), "one finds the way")
	if visitor != null:
		var far := Iso.distance(visitor.global_position, home.get_centre())
		check(far > 7.0 and visitor.state_id == &"search", "from outside: %.1f m, %s" % [far, visitor.state_id])
		await seconds(6.0)
		check(Iso.distance(visitor.global_position, home.get_centre()) < far - 1.5, "and comes closer")


func test_nobody_haunts_an_empty_street() -> void:
	var main := await start_story()
	main.clock.minutes = 36.0 * 60.0
	check(main.home_watch.get_risk() == 0.0 and main.home_watch.send() == null, "whoever cleared the neighbourhood has peace")


# --- words and screens ------------------------------------------------------------------------------

func _empty_stores(main: Main) -> void:
	for grid in Stores.around(main.player).grids:
		grid.load_array([])


func _mouse(at: Vector2, down: bool, is_double: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = at
	event.global_position = at
	event.pressed = down
	event.double_click = is_double
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _fill_stores(main: Main, what: Dictionary) -> void:
	for id: StringName in what:
		for _i in what[id]:
			check(Stores.around(main.player).put(ItemDatabase.make(id)), "room for %s" % id)


## Three broken windows: one walk to the bench, three times the same button.
func test_work_goes_on_until_it_is_done() -> void:
	var main := await start_story()
	var home := main.sister.home
	var toolbox := home.building.find_children("*", "Toolbox", true, false)[0] as Toolbox
	_stand_at(main, toolbox)
	_fill_stores(main, {&"wooden_plank": 3, &"nails": 3})
	for i in 3:
		home.get_windows()[i].receive_hit(100.0, main.player)
	toolbox.interact(main.player)
	check(main.work_panel.get_state_text().contains(tr("WORK_WINDOWS") % [home.get_windows().size(), 0, 3]), "how the house holds: " + main.work_panel.get_state_text())
	for left: int in [2, 1, 0]:
		_do(main.work_panel, "window")
		check(not main.work_panel.is_open() and main.player.task.is_busy(), "he works")
		await seconds(4.3)
		check(home.get_windows().filter(func(window: WindowPane) -> bool: return window.is_broken).size() == left, "%d to go" % left)
		check(main.work_panel.is_open(), "and is back at the bench")
		check(main.notices.get_toast() == tr("NOTICE_WORK_DONE") % tr("WORK_BOARD_WINDOW"), "he is told: " + main.notices.get_toast())
	check(not main.work_panel.get_entry_ids().has("window"), "nothing left of it")
	_fill_stores(main, {&"wooden_plank": 1, &"nails": 1})
	home.get_front_door().receive_hit(20.0, main.player)
	main.work_panel._refresh()
	_do(main.work_panel, main.work_panel.get_entry_ids()[0])
	await seconds(1.0)
	main.player.receive_hit(1.0, null)
	await seconds(6.0)
	check(not main.work_panel.is_open(), "whoever is interrupted is not dragged back")


func test_what_things_are_good_for() -> void:
	var main := await start_story()
	var home := main.sister.home
	check(home.get_uses(&"felt").has(tr("UPGRADE_BEDS")) and home.get_uses(&"felt").has(tr("UPGRADE_INSULATION")), "felt: %s" % home.get_uses(&"felt"))
	_build(home, &"insulation")
	check(not home.get_uses(&"felt").has(tr("UPGRADE_INSULATION")) and home.get_uses(&"felt").has(tr("UPGRADE_INSULATION_2")), "that is done, and the next comes")
	check(not home.get_uses(&"flour").is_empty() and home.get_uses(&"wooden_plank").has(tr("WORK_REPAIRS")), "food and planks too")
	check(home.get_uses(&"hammer").is_empty(), "nothing is made from a hammer")
	main.player.inventory.load_dict({})
	main.player.inventory.grid.add(ItemDatabase.make(&"felt"))
	main.inventory_screen.open()
	main.inventory_screen.call(&"_select", main.player.inventory.grid.stacks[0], main.player.inventory.grid)
	var text := (main.inventory_screen.get_node(^"%ItemText") as Label).text
	check(text.contains(tr("ITEM_GOOD_FOR") % tr("UPGRADE_INSULATION_2")) and text.contains(tr("UPGRADE_BEDS")), "one can read it: " + text)


func test_the_stove_says_whether_it_lasts() -> void:
	var main := await start_story()
	var stove := main.sister.home.get_stove()
	_stand_at(main, stove)
	main.clock.minutes = 20.0 * 60.0
	stove.fuel_minutes = 5.0 * 60.0
	stove.interact(main.player)
	check(main.stove_panel.get_state_text().contains(tr("STOVE_NOT_UNTIL_MORNING") % 5), "seven hours and a bit, five logs of ninety minutes: " + main.stove_panel.get_state_text())
	stove.fuel_minutes = 12.4 * 60.0
	main.stove_panel._refresh()
	check(main.stove_panel.get_state_text().contains(tr("STOVE_UNTIL_MORNING")), "now it does")
	main.clock.minutes = 36.0 * 60.0
	main.stove_panel._refresh()
	check(not main.stove_panel.get_state_text().contains(tr("STOVE_UNTIL_MORNING")), "at noon nobody asks")
	stove.type = Home.find_upgrade(&"stove").get_step(1).stove
	check(stove.type.capacity_minutes > (load("res://data/heat/home_stove.tres") as HeatSourceType).capacity_minutes, "the better one has the room it promises")


## It names the pieces that are missing. With them it burns in the morning, with one less it does not.
func test_the_stove_keeps_its_word() -> void:
	var main := await start_story()
	var stove := main.sister.home.get_stove()
	var piece := (ItemDatabase.get_item(&"firewood").find(FuelProperties) as FuelProperties).minutes
	_stand_at(main, stove)
	for less: int in [0, 1]:
		main.clock.minutes = 21.0 * 60.0
		stove.fuel_minutes = 5.0 * 60.0
		stove.ignite()
		stove.interact(main.player)
		var missing := range(1, 9).filter(func(number: int) -> bool: return main.stove_panel.get_state_text().contains(tr("STOVE_NOT_UNTIL_MORNING") % number))
		check(missing.size() == 1, "it names a number: " + main.stove_panel.get_state_text())
		main.stove_panel.close()
		stove.fuel_minutes += piece * (missing[0] - less)
		main.clock.advance(main.player.sleep.get_minutes_until_morning())
		check(stove.is_burning == (less == 0), "%d of %d pieces: burning in the morning: %s" % [missing[0] - less, missing[0], stove.is_burning])


func test_snow_and_frozen_food_on_the_stove() -> void:
	var main := await start_story()
	var stove := main.sister.home.get_stove()
	_stand_at(main, stove)
	stove.add_fuel(200.0)
	main.player.inventory.load_dict({})
	for grid in main.sister.home.get_stores().grids:
		grid.restore([])
	stove.interact(main.player)
	check(not main.stove_panel.get_entry_ids().any(func(id: String) -> bool: return id.begins_with("heat_")), "nothing to melt")
	_fill_stores(main, {&"snow_bottle": 2, &"frozen_buuz": 1})
	main.stove_panel._refresh()
	for pair: Array in [["heat_snow_bottle", &"water_bottle"], ["heat_snow_bottle", &"water_bottle"], ["heat_frozen_buuz", &"buuz"]]:
		var before := Stores.around(main.player).count(pair[1])
		var fuel := stove.fuel_minutes
		_do(main.stove_panel, pair[0])
		await wait_for(func() -> bool: return not main.player.task.is_busy(), 15.0)
		await seconds(0.1)
		check(Stores.around(main.player).count(pair[1]) == before + 1, "%s: done" % pair[0])
		check(stove.fuel_minutes < fuel - 5.0, "it takes fire")
	check(Stores.around(main.player).count(&"snow_bottle") == 0, "all melted")


## Nails in the snow say nothing about who put them there, and stand still with the world.
func test_nails_give_nobody_away() -> void:
	var main := await start_story()
	_build(main.sister.home, &"nails")
	await seconds(0.1)
	var trap := get_tree().get_first_node_in_group(&"traps") as Trap
	put(main.player, Vector2(6.6, 11.0))
	var zombie := main.spawn_zombie(trap.global_position, load(WALKER))
	await seconds(0.3)
	check(zombie.health.current < zombie.health.maximum, "it stepped on them")
	check(not zombie.perception.is_sure and not zombie.perception.has_lead, "and knows nothing of him")
	await wait_for(func() -> bool: return zombie.state_id not in [&"down", &"stagger"], 8.0)
	check(zombie.state_id in [&"idle", &"roam"], "it goes on as before: %s" % zombie.state_id)
	zombie.receive_hit(1.0, Vector2.ZERO, 0.2, main.player)
	check(zombie.perception.is_sure and zombie.state_id not in [&"idle", &"roam"], "a blow is something else")


func test_a_door_that_gives_way() -> void:
	var main := await start_story()
	var door := main.sister.home.get_front_door()
	door.set_open(false)
	check(door._interactable.get_subject().is_empty(), "nothing to say about a whole door")
	var zombie := main.spawn_zombie(Iso.tile_to_screen(Vector2(30.0, 20.5)), load(WALKER))
	main.notices.clear()
	door.receive_hit(door.health.maximum * 0.5, zombie)
	check(door._interactable.get_subject() == tr("DOOR_BATTERED") and main.notices.get_toast().is_empty(), "battered")
	door.receive_hit(door.health.maximum * 0.3, zombie)
	check(main.notices.get_toast() == tr("NOTICE_DOOR_FAILING") % tr("DOOR_FRONT"), "a warning in time: " + main.notices.get_toast())
	door.receive_hit(1000.0, zombie)
	check(main.notices.get_toast() == tr("NOTICE_DOOR_BROKEN") % tr("DOOR_FRONT"), "and when it is too late")
	door.repair()
	main.notices.clear()
	put(main.player, Vector2(20.0, 20.5))
	door.receive_hit(1000.0, zombie)
	check(main.notices.get_toast().is_empty(), "far away nobody hears it")


func test_the_fire_is_missed() -> void:
	var main := await start_story()
	var stove := main.sister.home.get_stove()
	var said: Array[String] = []
	main.story.remarked.connect(func(_who: StringName, key: String) -> void: said.append(key))
	stove.fuel_minutes = (HeatSource.LOW_MINUTES + 0.6) * stove.type.burn_rate
	await wait_for(func() -> bool: return stove.get_minutes_left() < HeatSource.LOW_MINUTES - 2.0, 20.0)
	check(said.filter(func(key: String) -> bool: return key.begins_with("HER_FIRE_LOW")).size() == 1, "she says it, once: %s" % [said])
	stove.fuel_minutes = 0.3
	await wait_for(func() -> bool: return not stove.is_burning, 5.0)
	check(main.notices.get_toast() == tr("NOTICE_FIRE_OUT"), "it is out")
	main.notices.clear()
	put(main.player, Vector2(20.0, 20.5))
	stove.add_fuel(5.0)
	stove.ignite()
	stove.fuel_minutes = 0.3
	await wait_for(func() -> bool: return not stove.is_burning, 5.0)
	check(main.notices.get_toast() != tr("NOTICE_FIRE_OUT"), "far away nobody knows")


## SleepComponent lets them come while he sleeps or waits: nobody comes twice.
func test_waiting_at_home_draws_no_more_visitors() -> void:
	var main := await start_story()
	for i in 8:
		main.spawn_zombie(Iso.tile_to_screen(Vector2(30.0 + i, 20.5)), load(WALKER), StringName("far%d" % i))
	main.clock.minutes = 22.0 * 60.0
	var visits := [0]
	main.home_watch.visited.connect(func(_zombie: Zombie) -> void: visits[0] += 1)
	main.player.sleep.mode = SleepComponent.Mode.WAIT
	main.player.sleep.set_physics_process(false)
	for _i in 20000:
		main.home_watch._on_ticked()
	check(visits[0] == 0, "not while he waits: %d" % visits[0])
	main.player.sleep.mode = SleepComponent.Mode.NONE
	for _i in 20000:
		if visits[0] == 0:
			main.home_watch._on_ticked()
	check(visits[0] > 0, "but otherwise: %d" % visits[0])
	main.player.sleep.set_physics_process(true)


func test_every_work_has_a_picture() -> void:
	var main := await start_story()
	var home := main.sister.home
	for door in home.get_doors():
		door.receive_hit(door.health.maximum * 0.6, null)
	home.get_windows()[0].receive_hit(1000.0, null)
	_build(home, &"nails")
	await seconds(0.1)
	for trap: Trap in get_tree().get_nodes_in_group(&"traps"):
		trap.load_state({uses = 0})
	var pictures := {}
	for work in home.get_work():
		check(work.icon != null and work.icon.get_size() == Vector2(24, 24), "%s has one" % work.id)
		pictures[work.icon] = true
	check(pictures.size() >= Home.get_upgrades().size() + 2, "%d different ones" % pictures.size())


func test_everything_has_words() -> void:
	for locale: String in ["en", "mn"]:
		TranslationServer.set_locale(locale)
		for upgrade in Home.get_upgrades():
			for level in range(1, upgrade.levels + 1):
				for key: String in [upgrade.get_name_key(level), upgrade.get_text_key(level)]:
					check(tr(key) != key, "%s in %s" % [key, locale])
				for effect in upgrade.get_step(level).effects:
					var key := "HOUSE_" + String(effect).to_upper()
					check(tr(key) != key or effect == &"dim", "%s in %s" % [key, locale])
		for recipe in HomeStove.get_recipes():
			check(tr(recipe.get_name_key()) != recipe.get_name_key(), "%s in %s" % [recipe.get_name_key(), locale])
		for key: String in ["DOOR_GATE", "DOOR_BACK_GATE", "DOOR_FRONT", "DOOR_INNER", "WORK_REPAIR_TRAP"]:
			check(tr(key) != key, "%s in %s" % [key, locale])


func test_the_panels_fit_every_screen() -> void:
	var main := await start_story()
	var home := main.sister.home
	home.get_front_door().receive_hit(20.0, null)
	home.get_windows()[0].receive_hit(1000.0, null)
	var toolbox := home.building.find_children("*", "Toolbox", true, false)[0] as Toolbox
	for locale: String in ["en", "mn"]:
		TranslationServer.set_locale(locale)
		for touch_mode: bool in [false, true]:
			main.set_touch_mode(touch_mode)
			for window in WINDOWS:
				get_window().size = window
				for thing: Interactable in [home.get_stove(), toolbox]:
					var panel: ListPanel = main.stove_panel if thing is HomeStove else main.work_panel
					_stand_at(main, thing)
					panel.close()
					thing.interact(main.player)
					for _i in 3:
						await get_tree().process_frame
					var screen := (panel.get_node(^"Safe") as Control).get_global_rect()
					var there := (panel.get_node(^"Safe/Panel") as Control).get_global_rect()
					check(panel.is_open() and screen.encloses(there), "%s touch %s %s %s: %s in %s" % [locale, touch_mode, window, panel.name, there, screen])


# --- helpers ----------------------------------------------------------------------------------------

## Chooses an entry and presses the button beside it.
func _do(panel: ListPanel, id: String) -> void:
	panel.choose(id)
	(panel.get_node(^"%Action") as Button).pressed.emit()


func _build(home: Home, id: StringName) -> void:
	home.build(Home.get_upgrades().filter(func(upgrade: HomeUpgrade) -> bool: return upgrade.id == id)[0])


func _until_asleep(sister: Sister) -> void:
	await wait_for(func() -> bool: return sister.needs.is_asleep, 14.0)
	check(sister.needs.is_asleep, "she is in bed")


func _count_parts(id: StringName) -> int:
	return _get_parts(id).size()


func _get_parts(id: StringName) -> Array[Node]:
	return get_tree().get_nodes_in_group(&"upgrade_parts").filter(func(part: UpgradePart) -> bool: return part.upgrade == id and part.is_there())


func _part(id: StringName) -> Node2D:
	return get_tree().get_nodes_in_group(&"upgrade_parts").filter(func(part: UpgradePart) -> bool: return part.upgrade == id and part.thing != null)[0].thing


func _stand_at(main: Main, thing: Node2D) -> void:
	main.player.global_position = PathFollower.nearest_walkable(main.player, thing.global_position)
	main.player.reset_physics_interpolation()
