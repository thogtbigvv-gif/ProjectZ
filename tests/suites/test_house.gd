extends TestSuite
## The steps of the house (0.8.1): what they do, how they look, what the panel says about them, and
## that showing something changes nothing.

const FULL := 57


func test_every_step_is_complete() -> void:
	var steps := 0
	for upgrade in Home.get_upgrades():
		check(upgrade.levels >= upgrade.steps.size() and not upgrade.steps.is_empty(), "%s: %d levels, %d steps" % [upgrade.id, upgrade.levels, upgrade.steps.size()])
		steps += upgrade.levels
		for step in upgrade.steps:
			check(not step.costs.is_empty() and step.seconds > 0.0 and step.icon != null and step.icon.get_size() == Vector2(24, 24), "%s: costs, time, picture" % upgrade.id)
	check(steps == FULL, "%d steps in all" % steps)


## Every step shows somewhere: a thing, a tile, a roof, or something on the doors and windows.
func test_every_step_can_be_seen() -> void:
	var main := await start_story()
	var home := main.sister.home
	for upgrade in Home.get_upgrades():
		for level in range(1, upgrade.levels + 1):
			var before := _look(home)
			home.build(upgrade)
			home.site.finish()
			var after := _look(home)
			check(after != before, "%s %d" % [upgrade.id, level])
	home.build(Home.find_upgrade(&"door"))
	check(home.get_level(&"door") == 3, "than there are steps")


func test_each_step_is_better_than_the_last() -> void:
	var main := await start_story()
	var home := main.sister.home
	var measure := {
		door = func() -> float: return home.get_front_door().health.maximum,
		windows = func() -> float: return home.get_windows()[0].get_boards_health() if home.get_windows()[0].is_boarded else 0.0,
		insulation = func() -> float: return home.building.get_climate().insulation,
		shell = func() -> float: return home.building.get_climate().insulation,
		stove = func() -> float: return home.get_stove().type.room_warmth / home.get_stove().type.burn_rate,
		beds = func() -> float: return (home.building.find_children("*", "RestSpot", true, false)[0] as RestSpot).extra_bedding,
		fence = func() -> float: return -home.get_exposure(),
		cosy = func() -> float: return home.get_value(&"joy"),
		bench = func() -> float: return Crafting.get_quality(main.player),
	}
	for id: String in measure:
		var upgrade := Home.find_upgrade(StringName(id))
		var last: float = measure[id].call()
		for level in range(1, upgrade.levels + 1):
			home.build(upgrade)
			var now: float = measure[id].call()
			check(now > last, "%s %d: %.3f, before it %.3f" % [id, level, now, last])
			last = now
	check_near(home.building.get_climate().insulation, 1.0 + 0.9 + 0.45 + 0.3 + 0.3, 0.001, "panels, walls, pipes and shutters add up")
	check(home.get_worry() >= -Home.MOST_CALM, "%.1f of fear" % home.get_worry())


func test_she_is_happier_in_a_homely_house() -> void:
	var main := await start_story()
	var needs := main.sister.needs
	var middle := []
	for is_homely: bool in [false, true]:
		if is_homely:
			for _i in 3:
				main.sister.home.build(Home.find_upgrade(&"cosy"))
		main.sister.call(&"_feel_the_air")
		needs.joy = 50.0
		needs.bond = 40.0                       # it grows with every work that is done
		needs.fear = 0.0
		needs.satiety = 90.0
		needs.warmth = 90.0
		for _i in 40:
			needs.call(&"_brood", 1.0)
		middle.append(needs.joy)
	check_near(middle[1] - middle[0], 13.0, 0.1, "where her mood settles: %.1f, with curtains and flags %.1f" % middle)


## What the panel promises is what one gets.
func test_the_numbers_are_true() -> void:
	var main := await start_story()
	var home := main.sister.home
	var toolbox := _open(main)
	check(toolbox != null, "the toolbox")
	for upgrade in Home.get_upgrades():
		for level in range(1, upgrade.levels + 1):
			var promised := _get_gains(main, upgrade)
			home.build(upgrade)
			home.site.finish()
			main.work_panel.call(&"_refresh")
			var there := _get_gains(main, upgrade)
			for name: String in promised:
				if not there.has(name) and (level < upgrade.levels or name in [tr("HOUSE_CURRENT"), tr("HOUSE_WATER")]):
					continue                        # the next step does not change it any more, or it is no number
				var wanted: String = (promised[name] as String).get_slice(" › ", 1)
				var got: String = (there.get(name, "nothing") as String).get_slice(" › ", 0)
				check(got == wanted, "%s %d, %s: promised %s, is %s" % [upgrade.id, level, name, wanted, got])


## Looking at what could be built builds nothing.
func test_a_preview_leaves_nothing_behind() -> void:
	var main := await start_story()
	var home := main.sister.home
	_open(main)
	await seconds(0.2)
	var before := _look(home)
	var nodes := home.building.get_parent().find_children("*", "", true, false).size()
	var groups := [&"containers", &"traps", &"snares", &"doors", &"windows", &"upgrade_parts", &"ripeners"].map(func(group: StringName) -> int: return get_tree().get_node_count_in_group(group))
	for upgrade in Home.get_upgrades():
		main.work_panel.choose("build_" + upgrade.id)
		await get_tree().process_frame
		check(home.site.upgrade == upgrade, "%s is shown" % upgrade.id)
		check(not home.site.get(&"_ghosts").is_empty(), "%s: as a ghost" % upgrade.id)
		check(home.building.is_seen_from_outside == (upgrade.id == &"shell"), "%s: from the right side" % upgrade.id)
		check(_look(home) == before, "%s: but it is not there" % upgrade.id)
		check([&"containers", &"traps", &"snares", &"doors", &"windows", &"upgrade_parts", &"ripeners"].map(func(group: StringName) -> int: return get_tree().get_node_count_in_group(group)) == groups, "%s: nobody takes it for real" % upgrade.id)
	main.work_panel.close()
	await seconds(0.1)
	check(home.site.upgrade == null and not home.building.is_seen_from_outside, "nothing is shown any more")
	var left := home.building.get_parent().find_children("*", "", true, false).size()
	check(absi(left - nodes) <= 4, "no nodes are left over: %d, %d" % [nodes, left])


func test_building_is_shown() -> void:
	var main := await start_story()
	var home := main.sister.home
	_open(main)
	for id: StringName in [&"shell", &"fence", &"insulation"]:
		var upgrade := Home.find_upgrade(id)
		home.build(upgrade)
		check(home.site.is_revealing() and home.site.get_time_left() < 3.5, "%s: %.1f s" % [id, home.site.get_time_left()])
		check(home.building.is_seen_from_outside == (id == &"shell"), "%s: from the right side" % id)
		await seconds(3.6)
		check(not home.site.is_revealing() and not home.building.is_seen_from_outside, "%s: over" % id)
	var fence := _find_part(&"fence") as UpgradeTiles
	var layer := fence.get_node(fence.layer) as TileMapLayer
	for cell in fence.north:
		check(Building.get_wall(layer, "n", cell) == fence.wall_row, "the fence at %s" % cell)
	var camera := main.get_viewport().get_camera_2d() as IsoCamera
	check(camera.glance == Vector2.ZERO, "and he looks where he goes")


## Whoever walks on, or is hunted, is not kept.
func test_nobody_has_to_watch() -> void:
	var main := await start_story()
	var home := main.sister.home
	_open(main)
	home.build(Home.find_upgrade(&"fence"))
	check(home.site.is_revealing(), "it is shown")
	key(KEY_D, true)
	await seconds(0.2)
	key(KEY_D, false)
	check(not home.site.is_revealing(), "he goes, and it is finished")
	var fence := _find_part(&"fence") as UpgradeTiles
	check(Building.get_wall(fence.get_node(fence.layer) as TileMapLayer, "n", fence.north[-1]) == fence.wall_row, "to the last plank")


func test_steps_are_saved() -> void:
	var main := await start_story()
	var home := main.sister.home
	for upgrade in Home.get_upgrades():
		for _level in upgrade.levels:
			home.build(upgrade)
	home.site.finish()
	home.get_windows()[0].receive_hit(20.0, null)
	var before := _look(home)
	var boards: Dictionary = home.get_windows()[0].save_state()
	check(main.save_game() and main.load_game(), "saved and loaded")
	await seconds(0.1)
	home = main.sister.home
	check(_look(home) == before, "it looks the same")
	check_near(home.get_windows()[0].save_state().boards, boards.boards, 0.1, "the dent in the shutter")
	check(not home.site.is_revealing(), "and is not built again")
	for upgrade in Home.get_upgrades():
		check(home.get_level(upgrade.id) == upgrade.levels, "%s: %d" % [upgrade.id, home.get_level(upgrade.id)])


## Games from before 0.8.1 know one step of everything, and nothing of the new parts.
func test_old_houses_open() -> void:
	var main := await start_story()
	var home := main.sister.home
	home.load_state({levels = {door = 1, windows = 1, insulation = 1, stove = 1, beds = 1, chest = 1, nails = 2, snares = 3, bench = 1}, drawings = 2})
	check(home.get_level(&"door") == 1 and home.get_level(&"shell") == 0 and home.get_level(&"snares") == 3, "what was there is there")
	check_near(home.building.get_climate().insulation, 1.5, 0.001, "as warm as before, and the boards keep out some of the wind")
	check_near(home.get_front_door().health.maximum, 300.0, 0.1, "as strong as before")
	check(home.get_work().any(func(work: Work) -> bool: return work.id == "build_door" and not work.is_done and work.aside == "1/3"), "and there is more to do")


func test_a_window_keeps_its_state_in_a_clad_wall() -> void:
	var main := await start_story()
	var home := main.sister.home
	var panes := home.get_windows().filter(func(window: WindowPane) -> bool: return window.clad_upgrade == &"shell")
	check(panes.size() == 3, "three to the yard: %d" % panes.size())
	(panes[0] as WindowPane).receive_hit(1000.0, null)
	(panes[1] as WindowPane).board_up()
	home.build(Home.find_upgrade(&"shell"))
	for look in 2:
		home.build(Home.find_upgrade(&"shell"))
		for i in 3:
			var pane: WindowPane = panes[i]
			check(pane.get_row() == pane.clad_rows[look * WindowPane.STATES + [1, 2, 0][i]], "window %d, look %d" % [i, look])
	for _i in 2:
		home.build(Home.find_upgrade(&"windows"))
	check(panes.all(func(pane: WindowPane) -> bool: return pane.get_row() == pane.clad_rows[WindowPane.STATES + 3]), "shutters on all of them")


# --- what stands in books ---------------------------------------------------------------------------

func test_the_finest_has_to_be_read_about() -> void:
	var main := await start_story()
	var home := main.sister.home
	var stores := home.get_stores()
	var books := Home.get_books()
	teach(main, &"craft", 2)
	check(books.size() == 8, "%d books" % books.size())
	for upgrade in Home.get_upgrades():
		for level in range(1, upgrade.levels + 1):
			var step := upgrade.get_step(level)
			if not step.book.is_empty():
				var work := _find_work(home, upgrade)
				check(work.is_unknown and not work.is_possible(stores) and work.problem.contains(tr(ItemDatabase.get_item(step.book).name_key)), "%s %d: not without the book" % [upgrade.id, level])
				check(not work.hint.is_empty() and work.hint != (ItemDatabase.get_item(step.book).find(LessonProperties) as LessonProperties).where_key, "%s: and where it might be" % step.book)
				main.player.deeds.lessons.append(step.book)
				check(not _find_work(home, upgrade).is_unknown, "%s %d: now he knows" % [upgrade.id, level])
				main.player.deeds.lessons.erase(step.book)
			home.build(upgrade)
	for book in books:
		for name in home.get_opened_by(book):
			check(Recipe.get_everything().any(func(recipe: Recipe) -> bool: return tr(recipe.get_name_key()) == name), "%s: %s is left" % [book, name])


func test_reading_tells_what_can_be_built() -> void:
	var main := await start_story()
	var book := ItemDatabase.make(&"book_smith")
	main.player.inventory.grid.add(book)
	var opened := main.sister.home.get_opened_by(&"book_smith")
	check(opened.size() == 9 and opened.has(tr("UPGRADE_DOOR_3")), "%s" % opened)
	var first := main.sister.home.get_opened_by(&"book_smith", 1)
	check(first.size() == 3 and not first.has(tr("UPGRADE_DOOR_3")), "the first chapter: %s" % first)
	check(main.sister.home.get_uses(&"book_smith").has(opened[0]), "it says so in the bag")
	check(main.player.item_use.start(book, main.player.inventory.grid), "he reads")
	await wait_for(func() -> bool: return not main.player.sleep.is_active(), 20.0)
	check(main.sister.home.has_read(&"book_smith", 1) and not main.sister.home.has_read(&"book_smith", 2), "he knows the first chapter")
	check(main.notices.get_toast() == tr("NOTICE_BOOK_OPENS") % ", ".join(first), "and is told: " + main.notices.get_toast())


func test_what_is_added_to_the_stove_helps_at_the_stove() -> void:
	var main := await start_story()
	var home := main.sister.home
	var times: Array[float] = []
	for level in 5:
		times.append(home.get_stove().get_cooking(main.player)[0].seconds)
		home.build(Home.find_upgrade(&"stove"))
	check(is_equal_approx(times[0], times[1]) and times[1] > times[2] and times[2] > times[3] and times[3] > times[4], "pans, a wider top, hot water: %s" % [times])


func test_the_sun_feeds_the_radio() -> void:
	var main := await start_story()
	var radio := get_tree().get_nodes_in_group(&"mementos").filter(func(one: Memento) -> bool: return one.id == &"radio")[0] as Memento
	var story := main.find_children("*", "Story", true, false)[0] as Story
	while Stores.around(main.player).take(&"battery") or main.sister.home.get_stores().take(&"battery"):
		pass
	story.look_at(radio, main.player)
	check(story.get_count(&"radio_heard") == 0, "silence")
	for _i in 2:
		main.sister.home.build(Home.find_upgrade(&"power"))
	for _i in 6:
		main.talk_panel.close()
		story.look_at(radio, main.player)
	check(story.get_count(&"radio_heard") == 6 and story.get_count(&"radio_power") == 0, "it plays, without any")


## Strips of long things are internal children, and they stood in the dark beside a lamp.
func test_lamps_shine_on_everything_in_the_room() -> void:
	var main := await start_story()
	for upgrade in Home.get_upgrades():
		for _i in upgrade.levels:
			main.sister.home.build(upgrade)
	await get_tree().process_frame
	var dark: Array[String] = []
	var waiting: Array[Node] = [main.sister.home.building.get_node(^"Furniture")]
	while not waiting.is_empty():
		var node: Node = waiting.pop_back()
		waiting.append_array(node.get_children(true))
		if node is Sprite2D and (node as Sprite2D).light_mask & WorldLight.INDOORS == 0:
			dark.append(String(node.get_path()))
	check(dark.is_empty(), "%d in the dark: %s" % [dark.size(), dark.slice(0, 3)])


func test_the_bell_tells_who_is_coming() -> void:
	var main := await start_story()
	var home := main.sister.home
	main.home_watch.is_paused = true
	for zombie: Zombie in get_tree().get_nodes_in_group(&"zombies"):
		zombie.queue_free()
	await get_tree().process_frame
	main.player.global_position = home.get_centre()
	var rung: Array[StringName] = []
	main.home_watch.approached.connect(func(_zombie: Zombie, side: StringName) -> void: rung.append(side))
	var zombie := (load("res://entities/zombie/zombie.tscn") as PackedScene).instantiate() as Zombie
	zombie.position = Iso.tile_to_screen(Vector2(48.0, 22.0))
	main.player.get_parent().add_child(zombie)
	zombie.set_physics_process(false)
	main.home_watch._listen()
	check(rung.is_empty(), "no bell yet")
	home.build(Home.find_upgrade(&"watch"))
	main.home_watch._listen()
	check(rung.is_empty(), "one that only stands about does not ring it")
	zombie.perception.set_lead(home.get_centre())
	zombie.change_state(&"search")
	main.home_watch._listen()
	check(rung == ([&"north"] as Array[StringName]), "one that looks for them does: %s" % [rung])
	check(main.notices.get_toast().contains(tr("BELL_NORTH")), "he is told from where: " + main.notices.get_toast())
	main.home_watch._quiet_left = 0.0
	zombie.global_position = Iso.tile_to_screen(Vector2(48.0, 15.0))
	main.home_watch._listen()
	check(rung.size() == 1, "too far for the first")
	home.build(Home.find_upgrade(&"watch"))
	main.home_watch._listen()
	check(rung.size() == 2, "not for the second")


func test_the_finest_defences() -> void:
	var main := await start_story()
	var home := main.sister.home
	for _i in 2:
		home.build(Home.find_upgrade(&"spikes"))
	var kinds := func() -> Array: return get_tree().get_nodes_in_group(&"traps").filter(func(trap: Trap) -> bool: return not trap.is_queued_for_deletion()).map(func(trap: Trap) -> StringName: return trap.kind)
	check(kinds.call().count(&"spikes") == 2, "wood before both gates")
	home.build(Home.find_upgrade(&"spikes"))
	check(kinds.call().count(&"spikes") == 0 and kinds.call().count(&"stakes") == 2, "and then iron in its place: %s" % [kinds.call()])
	for _i in 3:
		home.build(Home.find_upgrade(&"power"))
		home.build(Home.find_upgrade(&"windows"))
	check(kinds.call().count(&"current") == 2, "and wire behind both")
	for window in home.get_windows():
		check(window.get_row() == window.armoured_row and window.armoured_row >= 0, "steel before every window")
		check(is_equal_approx(window.strength, 3.5), "as strong as it looks: %.1f" % window.strength)
	var wire := get_tree().get_nodes_in_group(&"traps").filter(func(trap: Trap) -> bool: return trap.kind == &"current")[0] as Trap
	var zombie := (load("res://entities/zombie/zombie.tscn") as PackedScene).instantiate() as Zombie
	zombie.position = Iso.tile_to_screen(Vector2(48.0, 22.0))
	main.player.get_parent().add_child(zombie)
	var health := zombie.health.current
	wire._on_body_entered(zombie)
	check(zombie.health.current < health and not wire.is_worn_out(), "it strikes, and stays")
	wire._on_body_entered(main.player)
	check(main.player.health.current == main.player.health.maximum, "but not him")


## In every world, whoever goes where he is told to finds it.
func test_every_book_can_be_found() -> void:
	for number in 3:
		SandboxSettings.active.world_seed = 100 + number * 77
		SandboxSettings.active.loot_amount = [1.0, 0.4, 1.0][number]
		var main := await start_story()
		var found: Array[StringName] = []
		for container: LootContainer in get_tree().get_nodes_in_group(&"containers"):
			if container.type.id == &"book_pile":
				check(container.get_grid().stacks.size() == 1, "one in each")
				found.append(container.get_grid().stacks[0].item.id)
				check(PathFollower.nearest_walkable(main.player, container.global_position).distance_to(container.global_position) < 48.0, "one gets there")
		for book in Home.get_books():
			if book in [&"book_electric", &"book_patterns"]:
				continue                          # in the block, see below
			if book == Home.NOTEBOOK:
				check(main.sister.home.get_stores().count(book) == 1, "mother's lies at home")
				continue
			check(book in found, "%s in world %d: %s" % [book, number, found])
		main.queue_free()
		await get_tree().process_frame
	var above := {}
	for file: String in DirAccess.get_files_at("res://world/buildings/baked/"):
		if file.begins_with("apartment_floor_") and file.ends_with(".tscn"):
			var storey := (load("res://world/buildings/baked/" + file) as PackedScene).instantiate()
			for prop: Prop in storey.find_children("*", "Prop", true, false):
				if prop.loot != null and prop.loot.entries.is_empty() and not prop.loot.certain.is_empty():
					above[prop.loot.certain[0].item.id] = file
			storey.free()
	check(above.size() == 2 and above.has(&"book_electric") and above.has(&"book_patterns"), "%s" % above)


# --- helpers ----------------------------------------------------------------------------------------

func _open(main: Main) -> Toolbox:
	var toolbox := main.sister.home.building.find_children("*", "Toolbox", true, false)[0] as Toolbox
	main.player.global_position = PathFollower.nearest_walkable(main.player, toolbox.global_position)
	main.player.reset_physics_interpolation()
	toolbox.interact(main.player)
	return toolbox


## Everything about the house that is for the eye.
func _look(home: Home) -> Array:
	var result := []
	for part: UpgradePart in get_tree().get_nodes_in_group(&"upgrade_parts"):
		result.append(part.is_there())
	for door in home.get_outer_doors():
		var iron := door.get(&"_iron") as Node2D
		result.append(iron.scene_file_path if iron != null else "")
	for window in home.get_windows():
		result.append(window.get_row())
	return result


func _find_part(id: StringName) -> UpgradePart:
	return get_tree().get_nodes_in_group(&"upgrade_parts").filter(func(part: UpgradePart) -> bool: return part.upgrade == id)[0]


func _find_work(home: Home, upgrade: HomeUpgrade) -> Work:
	return home.get_work().filter(func(work: Work) -> bool: return work.upgrade == upgrade)[0]


## What stands beside the list about it: name -> "now › then".
func _get_gains(main: Main, upgrade: HomeUpgrade) -> Dictionary:
	var result := {}
	for entry in main.work_panel.call(&"_get_entries") as Array[ListPanel.Entry]:
		if entry.id == "build_" + upgrade.id:
			for line in entry.lines:
				if line.is_gain:
					result[line.text] = line.aside
	return result
