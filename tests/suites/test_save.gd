extends TestSuite
## Saving and loading: the file itself, the session in it, the rules and the menu.

const FIXTURE := "res://tests/data/save_v1.json"
const FIXTURE_2 := "res://tests/data/save_v2.json"
const FIXTURE_3 := "res://tests/data/save_v3.json"
const IDS := "res://tests/data/entity_ids.txt"
## In a new world with normal rules, and with the most.
const ZOMBIES := 12
const ZOMBIES_MANY := 21
const WALKER := "res://entities/zombie/walker.tres"


func after_each() -> void:
	SandboxSettings.active = SandboxSettings.new()
	for file in DirAccess.get_files_at(SaveFile.directory):
		DirAccess.remove_absolute(SaveFile.directory.path_join(file))
	await super()


## The least that counts as a sound save.
func _minimal(marker: String) -> Dictionary:
	var data := {}
	for section in SaveFile.SECTIONS:
		data[section] = {}
	data.marker = marker
	return data


func _overwrite(text: String, suffix := "") -> void:
	if not SaveFile.file_path().begins_with("user://test_saves/"):
		check(false, "tests must not write to " + SaveFile.file_path())
		return
	DirAccess.make_dir_recursive_absolute(SaveFile.directory)
	var file := FileAccess.open(SaveFile.file_path() + suffix, FileAccess.WRITE)
	file.store_string(text)
	file.close()


## What ends up on disk and comes back: numbers become doubles, keys become strings.
func _through_json(data: Dictionary) -> Dictionary:
	return JSON.parse_string(JSON.stringify(data))


func _door(main: Main, tile: Vector2) -> Door:
	for door: Door in get_tree().get_nodes_in_group(&"doors"):
		if Iso.distance(door.get_centre(), Iso.tile_to_screen(tile)) < 1.0:
			return door
	assert(main != null)
	return null


func _window(id: StringName) -> WindowPane:
	for window: WindowPane in get_tree().get_nodes_in_group(&"windows"):
		if window.entity_id == id:
			return window
	return null


func _zombie(id: StringName) -> Zombie:
	for zombie: Zombie in get_tree().get_nodes_in_group(&"zombies"):
		if zombie.entity_id == id:
			return zombie
	return null


func _press(button: Button) -> void:
	check(button.is_visible_in_tree() and not button.disabled, "%s can be pressed" % button.name)
	var at := button.get_global_rect().get_center()
	touch(0, at, true)
	await get_tree().process_frame
	touch(0, at, false)
	await get_tree().physics_frame
	await get_tree().process_frame


func _button(main: Main, button_name: String) -> Button:
	return main.menu.get_node("%" + button_name) as Button


## Leaves traces of every kind in the world.
func _play(main: Main) -> void:
	var player := main.player
	put(player, Vector2(9.5, 10.8))
	player.inventory.load_dict({})
	for id: StringName in [&"rucksack", &"axe", &"winter_deel"]:
		player.inventory.grid.add(ItemDatabase.make(id, 1, 0.6))
		player.inventory.equip(player.inventory.grid.stacks[0])
	player.inventory.grid.add(ItemDatabase.make(&"bandage", 3))
	player.inventory.grid.add(ItemDatabase.make(&"crowbar", 1, 0.3))
	player.health.take_damage(35.0)
	player.stamina.spend(40.0)
	player.needs.set_values(61.5, 42.25)
	var fridge: LootContainer = null
	for container: LootContainer in get_tree().get_nodes_in_group(&"containers"):
		if "fridge" in EntityId.of(container):
			fridge = container
			break
	fridge.get_grid().stacks.clear()
	fridge.get_grid().add(ItemDatabase.make(&"canned_beef", 2))
	main.item_drops.drop(ItemDatabase.make(&"hammer", 1, 0.5), Iso.tile_to_screen(Vector2(12.0, 14.0)))
	_door(main, Vector2(9.5, 10.0)).set_open(true)
	_door(main, Vector2(4.5, 7.0)).receive_hit(1000.0, player)
	_window(&"window_n@3.00,6.00").receive_hit(10.0, player)
	var victim := _zombie(&"walker@14.50,20.60")
	put(victim, Vector2(14.5, 14.0))
	victim.face(Vector2.UP)
	victim.receive_hit(500.0, Vector2.ZERO, 0.5, player)
	var hunter := main.spawn_zombie(Iso.tile_to_screen(Vector2(16.0, 13.0)), load(WALKER) as ZombieConfig)
	hunter.health.take_damage(33.0)
	hunter.perception.alert(player.global_position)
	hunter.change_state(&"chase")
	var table := get_tree().get_nodes_in_group(&"furniture").filter(func(node: Node) -> bool: return "table" in EntityId.of(node))[0] as Breakable
	table.receive_hit(1000.0, player)
	main.clock.advance(95.0)
	main.weather.set_type(WeatherType.find(&"snowstorm"), 5.0)
	var stove := _fire("ger_a@5.60,32.40/ger_stove")
	stove.add_fuel(200.0)
	stove.ignite()
	_fire("fire_barrel@12.90,17.40").add_fuel(45.0)           # laid but not lit
	main.clock.advance(40.0)
	player.rest.set_value(48.5)
	player.body_temperature.set_value(34.5)
	var walker := _zombie(&"walker@24.60,33.00")
	put(walker, Vector2(25.0, 30.0))
	walker.face(Vector2(-1.0, 0.4))
	walker.change_state(&"roam")
	await get_tree().physics_frame


func _fire(id: String) -> HeatSource:
	for fire: HeatSource in get_tree().get_nodes_in_group(&"heat_sources"):
		if EntityId.of(fire).begins_with(id):
			return fire
	check(false, "no fire " + id)
	return null


# --- the file ---------------------------------------------------------------------------------

func test_a_file_comes_back_as_it_was_written() -> void:
	check(not SaveFile.exists() and SaveFile.read().data.is_empty() and SaveFile.read().problem == "", "nothing there at first")
	check(SaveFile.write(_minimal("one")) == OK, "written")
	var result := SaveFile.read()
	check(result.data.get("marker") == "one" and result.problem == "", "read")
	check(int(result.data.version) == SaveFile.VERSION and result.data.has("saved_at") and result.data.has("game"), "stamped")
	check(not FileAccess.file_exists(SaveFile.file_path() + ".tmp"), "no temporary file is left")


func test_a_damaged_file_falls_back_to_the_one_before() -> void:
	SaveFile.write(_minimal("one"))
	SaveFile.write(_minimal("two"))
	check(SaveFile.read().data.marker == "two", "the latest counts")
	var text := FileAccess.get_file_as_string(SaveFile.file_path())
	for broken: String in ["", "{", text.left(text.length() / 2), "[1, 2]", "{\"version\": %d}" % SaveFile.VERSION, "{\"version\": \"x\"}"]:
		_overwrite(broken)
		var result := SaveFile.read()
		check(result.data.get("marker") == "one" and result.problem == "damaged", "fell back from '%s'" % broken.left(12))
	SaveFile.write(_minimal("three"))
	check(SaveFile.read().data.marker == "three", "saving works again")
	var kept := Array(DirAccess.get_files_at(SaveFile.directory)).filter(func(file: String) -> bool: return "damaged" in file)
	check(kept.size() == 1, "the damaged file is kept: %s" % [kept])
	_overwrite("{")
	check(SaveFile.read().data.get("marker") == "one", "and did not replace the backup")
	_overwrite("{", ".bak")
	check(SaveFile.read().data.is_empty() and SaveFile.read().problem == "damaged", "both broken")


func test_a_crash_while_saving_loses_nothing() -> void:
	SaveFile.write(_minimal("one"))
	_overwrite("{\"version\": 1, \"mark", ".tmp")          # power cut while writing
	check(SaveFile.read().data.marker == "one", "a half-written file is ignored")
	DirAccess.rename_absolute(SaveFile.file_path(), SaveFile.file_path() + ".bak")      # ...or between the renames
	check(SaveFile.exists() and SaveFile.read().data.marker == "one", "the backup is found")


func test_a_save_from_a_newer_version_is_left_alone() -> void:
	SaveFile.write(_minimal("old"))
	SaveFile.write(_minimal("x"))
	var future := _minimal("future")
	future.version = SaveFile.VERSION + 1
	_overwrite(JSON.stringify(future))
	var result := SaveFile.read()
	check(result.data.is_empty() and result.problem == "newer", "not loaded")
	SaveFile.write(_minimal("new"))
	var kept := Array(DirAccess.get_files_at(SaveFile.directory)).filter(func(file: String) -> bool: return "newer" in file)
	check(kept.size() == 1 and "future" in FileAccess.get_file_as_string(SaveFile.directory.path_join(kept[0])), "but kept: %s" % [kept])


func test_old_versions_are_brought_up_to_date() -> void:
	var steps: Dictionary[int, Callable] = {
		1: func(data: Dictionary) -> void: data.player.thirst = 100.0 - data.player.hydration,
		2: func(data: Dictionary) -> void: data.player.erase("hydration")}
	var data := {version = 1.0, player = {hydration = 30.0}}
	check(SaveFile.migrate(data, 3, steps) and data == {version = 3, player = {thirst = 70.0}}, "two steps in order: %s" % data)
	data = {version = 2.0, player = {hydration = 30.0}}
	check(SaveFile.migrate(data, 3, steps) and data.player.is_empty(), "only the step that is missing")
	check(not SaveFile.migrate({version = 0.0}, 3, steps), "no way up from version 0")
	for version in range(1, SaveFile.VERSION):
		check(SaveFile._steps().has(version), "a step from version %d exists" % version)


# --- stable IDs -------------------------------------------------------------------------------------

func test_every_persistent_thing_has_its_known_id() -> void:
	SandboxSettings.active.zombie_amount = 2.0
	var main := await start_game()
	var found := {}
	for group: StringName in [&"doors", &"windows", &"containers", &"zombies", &"heat_sources"]:
		for node in get_tree().get_nodes_in_group(group):
			var id := EntityId.of(node)
			check(not id.is_empty() and not found.has(id), "%s has an ID of its own: '%s'" % [node.get_path(), id])
			found[id] = true
	var furniture := {}
	for node in get_tree().get_nodes_in_group(&"furniture"):       # shares its ID with what is inside
		var id := EntityId.of(node)
		check(not id.is_empty() and not furniture.has(id), "%s has an ID of its own: '%s'" % [node.get_path(), id])
		furniture[id] = true
	found.merge(furniture)
	check(main.district.get_spawn_points().filter(func(point: SpawnPoint) -> bool: return point.is_start).size() == get_tree().get_node_count_in_group(&"zombies"), "every spawn point is used at most")
	var known := FileAccess.get_file_as_string(IDS).split("\n", false)
	for id in known:
		check(found.has(id), "'%s' is gone. Players would lose what they did to it. If that is intended, update entity_ids.txt" % id)
	for id: String in found:
		check(id in known, "'%s' is new, add it to entity_ids.txt" % id)


# --- the session ------------------------------------------------------------------------------------------

func test_a_loaded_session_is_the_saved_one() -> void:
	var main := await start_game()
	await _play(main)
	await _wait_for_her(main)
	var before := _through_json(SessionState.capture(main))
	check(main.save_game(), "saved")
	main.start_session(SandboxSettings.new())                # something else entirely
	await seconds(0.5)
	check(main.load_game(), "loaded")
	var after := _through_json(SessionState.capture(main))
	for section: String in before:
		if before[section] is Dictionary:
			for key: String in before[section]:
				check(after[section].get(key) == before[section][key], "%s.%s: %s became %s" % [section, key, before[section][key], after[section].get(key)])
			check(after[section].size() == before[section].size(), "%s has %d entries, had %d" % [section, after[section].size(), before[section].size()])
		else:
			check(after[section] == before[section], "%s: %s became %s" % [section, before[section], after[section]])


## Sitting down takes a moment. In a save from the middle of it she is on her way to the chair, and
## after loading she sits on it.
func _wait_for_her(main: Main) -> void:
	while main.sister._seat != null and main.sister._seat.is_running():
		await get_tree().process_frame


func test_saving_while_she_sits_down() -> void:
	var main := await start_game()
	main.sister.mind.begin(&"read", 60.0)
	var spot := main.sister.mind.spot
	main.sister.global_position = spot.global_position + Vector2(9.0, 4.0)
	main.sister.mind._arrive()
	await get_tree().process_frame
	var state := _through_json(SessionState.capture(main))
	check(Iso.distance(main.sister.global_position, spot.global_position) > 0.05, "she is not on it yet")
	main.start_session(SandboxSettings.from_dict(state.settings), state)
	await _wait_for_her(main)
	check(Iso.distance(main.sister.global_position, main.sister.mind.spot.global_position) < 0.01, "now she is")
	check(main.sister.mind.activity != null and main.sister.mind.activity.id == &"read", "with her book")


func test_the_loaded_world_looks_and_works_the_same() -> void:
	var main := await start_game()
	await _play(main)
	main.save_game()
	main.start_session(SandboxSettings.new())
	main.load_game()
	var player := main.player
	check(Iso.distance(player.global_position, Iso.tile_to_screen(Vector2(9.5, 10.8))) < 0.01, "player is where they were")
	check_near(player.health.current, 65.0, 0.1, "health")
	check_near(player.stamina.current, 60.0, 0.5, "stamina")
	check_near(player.needs.satiety, 61.5, 0.1, "satiety")
	check(player.inventory.get_equipped(ItemDefinition.Slot.HAND).item.id == &"axe", "axe in hand")
	check_near(player.inventory.get_equipped(ItemDefinition.Slot.HAND).get_condition(), 0.6, 0.01, "as worn as before")
	check((player.get_node(^"Animator/HeldItem") as CanvasItem).visible, "and drawn")
	check((main.hud.get_node(^"%Weapon") as Control).visible, "and on the HUD")
	check(player.inventory.grid.count_of(&"bandage") == 3, "bandages")
	check(_door(main, Vector2(9.5, 10.0)).is_open and _door(main, Vector2(4.5, 7.0)).is_broken, "doors")
	check(_window(&"window_n@3.00,6.00").is_broken and not _window(&"window_n@4.00,6.00").is_broken, "windows")
	var zombies := get_tree().get_nodes_in_group(&"zombies")
	check(zombies.size() == ZOMBIES and _zombie(&"walker@14.50,20.60") == null, "the dead stay dead")
	check(Iso.distance(_zombie(&"walker@24.60,33.00").global_position, Iso.tile_to_screen(Vector2(25.0, 30.0))) < 0.1, "the others are where they were")
	var hunter := zombies.filter(func(zombie: Zombie) -> bool: return zombie.entity_id.begins_with("zombie#"))[0] as Zombie
	check_near(hunter.health.current, hunter.health.maximum - 33.0, 0.02, "the wounded stay wounded")
	check(hunter.state_id == &"chase", "the hunter still hunts: %s" % hunter.state_id)
	var corpses := get_tree().get_nodes_in_group(&"corpses")
	check(corpses.size() == 1 and (corpses[0] as Corpse).animator.frame == 5, "one corpse, lying down")
	check(get_tree().get_node_count_in_group(&"ground_piles") == 2, "the hammer and the wood")
	var from := hunter.global_position
	player.health.current = 100.0
	await seconds(2.0)
	check(Iso.distance(hunter.global_position, player.global_position) < Iso.distance(from, player.global_position) - 1.0, "and comes closer")
	put(player, Vector2(12.0, 14.4))
	hunter.free()
	await seconds(0.3)
	check(player.interactor.focus != null and player.interactor.focus.get_parent() is GroundPile, "the pile can be used")
	var pile := player.interactor.focus.get_parent() as GroundPile
	check(pile.container.get_grid().count_of(&"hammer") == 1, "and holds the hammer")
	pile.container.get_grid().remove(pile.container.get_grid().stacks[0])
	await get_tree().process_frame
	await get_tree().process_frame
	check(not is_instance_valid(pile), "an emptied pile goes away")
	main.item_drops.drop(ItemDatabase.make(&"rag"), Iso.tile_to_screen(Vector2(20, 20)))
	check(get_tree().get_node_count_in_group(&"ground_piles") == 2, "a new pile gets a new number")


func test_untouched_containers_keep_their_loot() -> void:
	SandboxSettings.active.world_seed = 77
	var main := await start_game()
	main.save_game()
	var seen := {}
	for container: LootContainer in get_tree().get_nodes_in_group(&"containers"):
		seen[EntityId.of(container)] = container.get_grid().to_array()
	main.start_session(SandboxSettings.new())
	main.load_game()
	check(SandboxSettings.active.world_seed == 77, "same world")
	for container: LootContainer in get_tree().get_nodes_in_group(&"containers"):
		if not main.sister.home.building.is_ancestor_of(container):      # they know what they have at home
			check(not container.is_opened(), "%s: still closed" % EntityId.of(container))
		check(container.get_grid().to_array() == seen[EntityId.of(container)], "%s holds the same" % EntityId.of(container))


func test_changing_games_leaves_nothing_behind() -> void:
	var main := await start_game()
	main.save_game()
	for i in 4:
		if i % 2 == 0:
			main.load_game()
		else:
			main.start_session(SandboxSettings.new())
		await seconds(0.2)
		check(get_tree().get_node_count_in_group(&"player") == 1, "one player")
		check(get_tree().get_node_count_in_group(&"zombies") == ZOMBIES, "as many zombies as in a new world, not %d" % get_tree().get_node_count_in_group(&"zombies"))
		check(NoiseBus.noise_made.get_connections().size() == ZOMBIES + 2, "only they, the sister and those over the stairs listen")
	key(KEY_D, true)
	var from := main.player.global_position
	await seconds(0.5)
	key(KEY_D, false)
	check(main.player.global_position != from and main.camera.target == main.player and main.debug.player == main.player, "still playable")


func test_the_world_can_grow_between_versions() -> void:
	var main := await start_game()
	var data := _through_json(SessionState.capture(main))
	data.zombies.erase("walker@14.50,20.60")                 # a spawn point the save does not know
	data.world.population.points.erase("walker@14.50,20.60")
	data.doors.clear()
	data.containers["old_cupboard@1.00,1.00"] = {items = []}      # furniture that no longer exists
	data.player.inventory.items.append({id = "bandage", count = 1.0, x = 0.0, y = 0.0})        # overlapping
	main.start_session(SandboxSettings.from_dict(data.settings), data)
	check(get_tree().get_node_count_in_group(&"zombies") == ZOMBIES, "the new zombie is there")
	check(main.player.inventory.grid.count_of(&"bandage") == 2, "nothing is lost when items overlap")


func test_items_that_no_longer_fit_land_on_the_ground() -> void:
	var main := await start_game()
	var data := _through_json(SessionState.capture(main))
	data.player.inventory.items = range(5).map(func(i: int) -> Dictionary: return {id = "steel_pipe", count = 1.0, x = 0.0, y = float(i)})
	main.start_session(SandboxSettings.from_dict(data.settings), data)
	var lying := 0
	for pile: GroundPile in get_tree().get_nodes_in_group(&"ground_piles"):
		lying += pile.container.get_grid().count_of(&"steel_pipe")
	check(main.player.inventory.grid.count_of(&"steel_pipe") + lying == 5 and lying > 0, "%d on the ground" % lying)


func test_a_real_save_from_version_1_loads() -> void:
	_overwrite(FileAccess.get_file_as_string(FIXTURE))
	var main := await start_game()
	main.set_paused(false)
	var player := main.player
	check(player.inventory.get_equipped(ItemDefinition.Slot.HAND).item.id == &"axe", "axe")
	check(player.inventory.get_equipped(ItemDefinition.Slot.BACK).item.id == &"rucksack", "rucksack")
	check(player.inventory.grid.count_of(&"bandage") == 3 and player.inventory.grid.count_of(&"crowbar") == 1, "bag")
	check_near(player.health.current, 65.0, 0.1, "health")
	check_near(player.needs.hydration, 42.25, 0.1, "hydration")
	check(_door(main, Vector2(9.5, 10.0)).is_open and _door(main, Vector2(4.5, 7.0)).is_broken, "doors")
	check(get_tree().get_node_count_in_group(&"corpses") == 1 and get_tree().get_node_count_in_group(&"ground_piles") == 1, "corpse and pile")
	check(get_tree().get_node_count_in_group(&"zombies") == ZOMBIES and _zombie(&"walker@14.50,20.60") == null, "zombies")
	var fridges := get_tree().get_nodes_in_group(&"containers").filter(func(node: LootContainer) -> bool: return node.is_opened() and "fridge" in EntityId.of(node))
	check(fridges.size() == 1 and (fridges[0] as LootContainer).get_grid().count_of(&"canned_beef") == 2, "fridge")
	# What version 1 knew nothing about
	check(main.clock.day == 1 and main.clock.hour < 10.1, "the first morning: day %d %s" % [main.clock.day, main.clock.get_time_text()])
	check(player.body_temperature.stage == BodyTemperatureComponent.Stage.WARM, "warm")
	check(main.weather.type.wind < 0.5, "calm weather")
	check(get_tree().get_nodes_in_group(&"heat_sources").all(func(fire: HeatSource) -> bool: return fire.is_burning == (fire is HomeStove)), "no fires but the one at home")
	check(get_tree().get_nodes_in_group(&"windows").all(func(window: WindowPane) -> bool: return not window.is_broken), "whole windows")


func test_a_real_save_from_version_2_loads() -> void:
	_overwrite(FileAccess.get_file_as_string(FIXTURE_2))
	var main := await start_game()
	check(main.weather.type.id == &"snowstorm" and main.weather.wind == 1.0, "a storm")
	check(main.clock.day == 1 and main.clock.get_time_text() == "12:15", "a quarter past twelve: %s" % main.clock.get_time_text())
	check_near(main.player.body_temperature.value, 34.5, 0.1, "a cold survivor")
	var stove := _fire("ger_a@5.60,32.40/ger_stove")
	check_near(stove.fuel_minutes, 164.0, 1.0, "fuel in the stove")
	check(stove.is_burning and Sounds.has_loop(stove), "it burns")
	var barrel := _fire("fire_barrel@12.90,17.40")
	check(not barrel.is_burning and barrel.fuel_minutes == 45.0, "the barrel waits for a flame")
	var ger := District.building_at(stove).get_climate()
	check(ger.temperatures[0] > main.weather.outdoor_temperature + 15.0, "warm in the ger: %.1f" % ger.temperatures[0])
	check(_window(&"window_n@3.00,6.00").is_broken, "a broken window")
	check(main.player.inventory.get_equipped(ItemDefinition.Slot.BODY).item.id == &"winter_deel", "a deel")


func test_a_real_save_from_version_3_loads() -> void:
	_overwrite(FileAccess.get_file_as_string(FIXTURE_3))
	var main := await start_game()
	check_near(main.player.rest.value, 48.5, 0.5, "half tired")
	var broken := get_tree().get_nodes_in_group(&"furniture").filter(func(node: Breakable) -> bool: return node.is_broken)
	check(broken.size() == 1 and "table" in EntityId.of(broken[0]), "one table less")
	check(get_tree().get_node_count_in_group(&"ground_piles") == 2, "the hammer and the wood")
	check(_door(main, Vector2(9.5, 10.0)).is_open and _door(main, Vector2(4.5, 7.0)).is_broken, "doors")
	check(get_tree().get_nodes_in_group(&"doors").any(func(door: Door) -> bool: return door.is_locked), "some doors are still locked")
	check(_window(&"window_n@3.00,6.00").is_broken, "a broken window")
	check(_fire("ger_a@5.60,32.40/ger_stove").is_burning, "a burning stove")
	check(main.player.inventory.get_equipped(ItemDefinition.Slot.HAND).item.id == &"axe", "axe")


## Both older versions: rested, whole furniture, nobody locked in.
func test_old_saves_know_nothing_of_the_new() -> void:
	for fixture: String in [FIXTURE, FIXTURE_2]:
		_overwrite(FileAccess.get_file_as_string(fixture))
		var main := await start_game()
		check(main.player.rest.value > 99.0, "rested")
		check(get_tree().get_nodes_in_group(&"furniture").all(func(node: Breakable) -> bool: return not node.is_broken), "furnished")
		var known: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(fixture)).doors
		check(known.size() >= 8, "%s knows %d doors" % [fixture, known.size()])
		check(get_tree().get_nodes_in_group(&"doors").all(func(door: Door) -> bool: return not door.is_locked or not known.has(EntityId.of(door))), "doors they knew are not locked")
		main.free()
		await get_tree().physics_frame


## New furniture may stand where somebody was standing when an older version saved.
func test_nobody_wakes_up_inside_new_furniture() -> void:
	var data := JSON.parse_string(FileAccess.get_file_as_string(FIXTURE_2)) as Dictionary
	var inside := Vector2(29.76, 3.95)                       # the red car in the garage
	var free := Vector2(20.0, 20.6)
	data.game = "an older one"
	data.player.position = [inside.x, inside.y]
	var ids: Array = data.zombies.keys()
	data.zombies[ids[0]].position = [inside.x, inside.y]
	data.zombies[ids[1]].position = [free.x, free.y]
	_overwrite(JSON.stringify(data))
	var main := await start_game()
	main.get_tree().paused = true                             # nobody walks away in the meantime
	await wait_for(func() -> bool: return Iso.distance(main.player.global_position, Iso.tile_to_screen(inside)) > 0.3, 1.0)
	var map := main.player.get_world_2d().navigation_map
	for body: Node2D in [main.player, _zombie(StringName(ids[0]))]:
		check(Iso.distance(body.global_position, NavigationServer2D.map_get_closest_point(map, body.global_position)) < 0.1, "%s stands on free ground" % body.name)
		check(Iso.distance(body.global_position, Iso.tile_to_screen(inside)) < 2.5, "%s is still close by" % body.name)
	check(Iso.distance(_zombie(StringName(ids[1])).global_position, Iso.tile_to_screen(free)) < 0.8, "who was not stuck stays")


# --- rules ------------------------------------------------------------------------------------------------------

func test_the_rules_shape_the_world() -> void:
	var main := await start_game()
	var counts := []
	for amount: float in [0.0, 0.5, 1.0, 2.0]:
		var rules := SandboxSettings.new()
		rules.zombie_amount = amount
		rules.zombie_toughness = 1.5
		rules.needs_rate = amount
		main.start_session(rules)
		counts.append(get_tree().get_node_count_in_group(&"zombies"))
		check(main.player.needs.rate == amount, "hunger runs at %.1f" % amount)
	check(counts == [0, 5, ZOMBIES, ZOMBIES_MANY], "zombies: %s" % [counts])
	var zombie := get_tree().get_first_node_in_group(&"zombies") as Zombie
	check_near(zombie.health.current, zombie.config.max_health * 1.5, 0.01, "tougher")
	main.player.needs.rate = 0.0
	main.player.needs.advance(600.0)
	check(main.player.needs.satiety == 100.0, "hunger can be switched off")


func test_rules_survive_saving_and_nonsense() -> void:
	var rules := SandboxSettings.new()
	rules.world_seed = 4294967295
	rules.loot_amount = 1.5
	rules.zombie_toughness = 0.7
	check(SandboxSettings.from_dict(_through_json(rules.to_dict())).to_dict() == rules.to_dict(), "the same rules come back")
	check(SandboxSettings.from_dict({loot_amount = 900.0, needs_rate = -4.0}).loot_amount == 2.0, "limits are kept")
	check(rules.with_new_seed().loot_amount == 1.5, "a new world keeps the rules")
	for property: String in SandboxSettings.CHOICES:
		check(rules.get(property) != null, property + " exists")
		check(SandboxSettings.new().get(property) in SandboxSettings.CHOICES[property].values(), property + " offers the normal level")
		for level: String in SandboxSettings.CHOICES[property]:
			var before: float = SandboxSettings.CHOICES[property][level]
			check(SandboxSettings.from_dict({property: before}).get(property) == before, "%s %s is within the limits" % [property, level])


# --- menu and automatic saving ------------------------------------------------------------------------------------

func test_the_first_start_goes_straight_into_the_game() -> void:
	var main := await start_game()
	check(not get_tree().paused and not main.menu.visible, "no menu without a save")


func test_with_a_save_the_game_starts_in_the_menu() -> void:
	var first := await start_game()
	put(first.player, Vector2(12.0, 14.0))
	first.save_game()
	first.free()
	var main := await start_game()
	check(get_tree().paused and main.menu.visible and not main.hud.visible, "menu")
	check(Iso.distance(main.player.global_position, Iso.tile_to_screen(Vector2(12.0, 14.0))) < 0.01, "the saved game waits behind it")
	check(not _button(main, "Save").visible and not _button(main, "Load").visible, "nothing to save or load yet")
	await _press(_button(main, "Continue"))
	check(not get_tree().paused and not main.menu.visible, "continues")


func test_a_damaged_save_starts_a_new_game_and_says_so() -> void:
	_overwrite("{ this is not a save")
	var main := await start_game()
	check(main.player.is_alive() and not get_tree().paused, "a new game runs")
	check(main.notices.get_toast() == tr("NOTICE_SAVE_LOST"), "toast: " + main.notices.get_toast())


func test_save_and_load_from_the_pause_menu() -> void:
	for with_touch: bool in [false, true]:
		var main := await start_game()
		await remove_zombies(main)
		main.set_touch_mode(with_touch)
		put(main.player, Vector2(12.0, 14.0))
		await tap_key(KEY_ESCAPE)
		check(main.menu.visible and not _button(main, "Load").visible, "nothing to load yet")
		await _press(_button(main, "Save"))
		check(get_tree().paused, "pressing a button does not end the pause")
		check(_button(main, "Save").text == "MENU_SAVED" and SaveFile.exists(), "saved")
		main.set_paused(false)
		put(main.player, Vector2(20.0, 20.0))
		await tap_key(KEY_ESCAPE)
		await _press(_button(main, "Load"))
		check(get_tree().paused and _button(main, "Load").text == "MENU_LOAD_SURE", "asks once more: what came after is lost")
		await _press(_button(main, "Load"))
		check(not get_tree().paused, "goes on at once")
		check(Iso.distance(main.player.global_position, Iso.tile_to_screen(Vector2(12.0, 14.0))) < 0.05, "back where it was saved")
		main.free()
		SaveFile.delete()


func test_a_new_game_with_other_rules() -> void:
	var main := await start_game()
	var seed_before := SandboxSettings.active.world_seed
	main.save_game()
	await tap_key(KEY_ESCAPE)
	await _press(_button(main, "NewGame"))
	check(main.menu.is_in_panel() and _button(main, "Start").is_visible_in_tree(), "rules")
	check((main.menu.get_node(^"%Warning") as Control).visible, "warns about the save")
	var amount := main.menu.get_node(^"%Choices").get_child(1) as Button
	check(amount.text == tr("LEVEL_NORMAL"), "shows the current level: %s" % amount.text)
	await _press(amount)
	check(amount.text == tr("LEVEL_MANY"), "next level: %s" % amount.text)
	await tap_key(KEY_ESCAPE)
	check(get_tree().paused and not main.menu.is_in_panel(), "Esc goes one step back")
	await _press(_button(main, "NewGame"))
	await _press(_button(main, "Start"))
	check(not get_tree().paused, "runs")
	check(get_tree().get_node_count_in_group(&"zombies") == ZOMBIES_MANY, "many zombies")
	check(SandboxSettings.active.world_seed != seed_before, "another world")
	check(main.player.inventory.grid.count_of(&"boortsog") == 2, "with the starting kit")


func test_the_menu_fits_every_screen() -> void:
	var main := await start_game()
	main.save_game()
	for touch_mode: bool in [false, true]:
		main.set_touch_mode(touch_mode)
		for window: Vector2i in [Vector2i(1280, 720), Vector2i(1600, 720), Vector2i(1024, 768), Vector2i(2400, 1080), Vector2i(1920, 1200)]:
			get_window().size = window
			main.set_paused(true)
			await get_tree().process_frame
			await get_tree().process_frame
			var screen := main.get_viewport().get_visible_rect()
			for button_name: String in ["Continue", "Save", "Load", "NewGame", "Quit"]:
				var rect := _button(main, button_name).get_global_rect()
				check(screen.encloses(rect), "%s at %s, %s: %s in %s" % [button_name, window, touch_mode, rect, screen])
				check(not rect.intersects((main.menu.get_node(^"%Title") as Control).get_global_rect()), "%s covers the title at %s" % [button_name, window])
			_button(main, "NewGame").pressed.emit()
			await get_tree().process_frame
			await get_tree().process_frame
			check(not (main.menu.get_node(^"%Logo") as Control).visible, "the logo stands on the title screen only")
			var rules := (main.menu.get_node(^"%Rules") as Control).get_global_rect()
			for button: Button in main.menu.get_node(^"%Choices").find_children("*", "Button", false, false):
				check(button.get_theme_font(&"font").get_string_size(button.text, HORIZONTAL_ALIGNMENT_LEFT, -1, button.get_theme_font_size(&"font_size")).x < button.size.x - 6.0, "'%s' fits its button" % button.text)
			check(screen.encloses(rules), "rules at %s, %s: %s in %s" % [window, touch_mode, rules, screen])
			main.set_paused(false)
	get_window().size = Vector2i(1280, 720)


func test_the_logo_on_the_title_screen() -> void:
	var main := await start_game()
	main.save_game()
	var logo := main.menu.get_node(^"%Logo") as TextureRect
	var tagline := main.menu.get_node(^"%Title") as Label
	for language: String in ["en", "mn"]:
		TranslationServer.set_locale(language)
		for touch_mode: bool in [false, true]:
			main.set_touch_mode(touch_mode)
			for window: Vector2i in [Vector2i(1280, 720), Vector2i(1600, 720), Vector2i(1024, 768), Vector2i(2400, 1080)]:
				get_window().size = window
				main.set_paused(true, GameMenu.Mode.START)
				await get_tree().process_frame
				await get_tree().process_frame
				var where := "%s, %s, %s" % [language, window, touch_mode]
				var screen := main.get_viewport().get_visible_rect()
				var rect := logo.get_global_rect()
				check(logo.is_visible_in_tree() and screen.grow(-4.0).encloses(rect), "all of it can be seen at %s: %s in %s" % [where, rect, screen])
				check_near(rect.size.x / rect.size.y, float(logo.texture.get_width()) / logo.texture.get_height(), 0.02, "as wide as the buttons, not smaller, at %s" % where)
				check(rect.end.y <= tagline.get_global_rect().position.y + 0.5 and tagline.text == tr("GAME_TAGLINE"), "the line stands below it at %s" % where)
				for button_name: String in ["Continue", "NewGame", "Settings", "Quit"]:
					var button := _button(main, button_name).get_global_rect()
					check(screen.encloses(button) and not button.intersects(rect), "%s at %s: %s" % [button_name, where, button])
				main.set_paused(false)
	TranslationServer.set_locale("en")
	get_window().size = Vector2i(1280, 720)


func test_leaving_the_app_saves() -> void:
	var main := await start_game()
	main.notification(NOTIFICATION_APPLICATION_PAUSED)
	check(SaveFile.exists() and get_tree().paused, "phone: another app comes to the front")
	SaveFile.delete()
	main.notification(NOTIFICATION_WM_CLOSE_REQUEST)
	check(SaveFile.exists(), "PC: the window is closed")
	SaveFile.delete()
	main.set_paused(false)
	(main.get_node(^"Autosave") as Timer).start(0.2)
	await seconds(0.4)
	check(SaveFile.exists(), "and every few minutes")


func test_after_death_the_last_save_comes_back() -> void:
	var main := await start_game()
	await remove_zombies(main)
	put(main.player, Vector2(12.0, 14.0))
	main.save_game()
	var written := FileAccess.get_file_as_string(SaveFile.file_path())
	main.player.health.take_damage(500.0)
	main.notification(NOTIFICATION_WM_CLOSE_REQUEST)
	check(FileAccess.get_file_as_string(SaveFile.file_path()) == written, "death is not saved")
	await seconds(1.6)
	check(main.menu.visible and not _button(main, "Continue").visible and _button(main, "Load").visible, "menu for the dead")
	check((main.menu.get_node(^"%Subtitle") as Label).text.begins_with(tr("DEATH_BY_WOUNDS")), "which says why")
	await tap_key(KEY_E)
	check(not main.player.is_alive(), "whoever is still hammering on the keys changes nothing")
	await seconds(1.0)
	await tap_key(KEY_E)
	check(main.player.is_alive() and not main.menu.visible, "E brings the save back")
	check(Iso.distance(main.player.global_position, Iso.tile_to_screen(Vector2(12.0, 14.0))) < 0.05, "to where it was")


func test_after_death_without_a_save_a_new_game_starts() -> void:
	var main := await start_game()
	await remove_zombies(main)
	main.player.health.take_damage(500.0)
	await seconds(0.5)
	main.restart()                       # before the message had time to appear
	await seconds(2.0)
	check(main.player.is_alive() and not main.menu.visible and main.hud.visible, "the old death does not interrupt the new game")
	check(get_tree().get_node_count_in_group(&"zombies") == ZOMBIES, "a full new world")
