extends TestSuite
## What he learns from books and what that is good for (0.10.0): chapters that take hours, work that
## needs knowledge and skill, what is left to do once the door is snowed in, water kept in the house,
## and how the panel tells all that.

const HOURS := 60.0


# --- data ---------------------------------------------------------------------------------------

## A book without a use, or a chapter without a name, would be paper.
func test_every_chapter_is_good_for_something() -> void:
	var main := await start_story()
	var home := main.sister.home
	var for_the_house := Home.get_books()
	check(for_the_house.size() == 8, "%d books for the house" % for_the_house.size())
	for locale: String in ["en", "mn"]:
		TranslationServer.set_locale(locale)
		for book in LessonProperties.get_all():
			var lesson := book.find(LessonProperties) as LessonProperties
			for chapter in range(1, lesson.chapters + 1):
				var title := LessonProperties.get_title(book, chapter)
				check(not title.begins_with("ITEM_"), "%s %d in %s: %s" % [book.id, chapter, locale, title])
				if book.id in for_the_house:
					check(not home.get_opened_by(book.id, chapter).is_empty(), "%s %d opens something" % [book.id, chapter])
			check(lesson.points >= 15.0 and lesson.chapter_minutes >= 30.0, "%s teaches and takes time" % book.id)
	TranslationServer.set_locale("en")


func test_every_need_can_be_met() -> void:
	for upgrade in Home.get_upgrades():
		check(upgrade.group in HomeUpgrade.GROUPS, "%s: group %s" % [upgrade.id, upgrade.group])
		for step in upgrade.steps:
			_check_need("%s" % upgrade.id, step.book, step.chapter)
			check(step.craft <= 2, "%s: skill %d, which a book and some work bring" % [upgrade.id, step.craft])
	for recipe in Recipe.get_everything():
		_check_need(recipe.id, recipe.book, recipe.chapter)


func _check_need(name: String, book: StringName, chapter: int) -> void:
	if book.is_empty():
		check(chapter == 0, "%s: a chapter of no book" % name)
		return
	var lesson := ItemDatabase.get_item(book).find(LessonProperties) as LessonProperties
	check(lesson != null and chapter <= lesson.chapters, "%s: chapter %d of %s" % [name, chapter, book])


# --- reading ------------------------------------------------------------------------------------

func test_reading_takes_hours() -> void:
	var main := await start_story()
	var book := _put(main, &"book_smith")
	var deeds := main.player.deeds
	var points := main.player.skills.get_points(Skill.find(&"craft"))
	var food := main.player.needs.satiety
	var from := main.clock.minutes
	check(main.player.sleep.read(book), "he sits down with it")
	await wait_for(func() -> bool: return not main.player.sleep.is_active(), 10.0)
	check_near(main.clock.minutes - from, HOURS, 3.0, "a chapter is an hour of the day")
	check(deeds.get_chapters(book) == 1 and deeds.knows(&"book_smith", 1) and not deeds.knows(&"book_smith", 2), "one chapter")
	check(deeds.get_today(&"read") == 1.0 and main.player.skills.get_points(Skill.find(&"craft")) > points + 3.0, "and he is better at it")
	check(main.player.needs.satiety < food, "it makes hungry as any other hour")
	check(not Stores.around(main.player).find_all(func(item: ItemDefinition) -> bool: return item == book, func(_item: ItemDefinition) -> float: return 0.0).is_empty(), "the book is still there")


## Whoever is called away goes on where he stopped, tomorrow too.
func test_a_chapter_can_be_put_down() -> void:
	var main := await start_story()
	var book := _put(main, &"book_smith")
	check(main.player.sleep.read(book), "begins")
	await seconds(1.5)
	main.player.sleep.wake()
	var left := main.player.deeds.get_minutes_left(book)
	check(left > 20.0 and left < 40.0, "%.0f minutes of it are left" % left)
	check(main.save_game() and main.load_game(), "saved and loaded")
	await seconds(0.1)
	check_near(main.player.deeds.get_minutes_left(book), left, 0.1, "as many as before")
	check(main.player.sleep.find_book() == book, "it is the one that he goes on with")
	check(main.player.sleep.read(book), "goes on")
	await wait_for(func() -> bool: return not main.player.sleep.is_active(), 10.0)
	check(main.player.deeds.get_chapters(book) == 1, "and finishes the chapter")


func test_nobody_reads_in_the_dark() -> void:
	var main := await start_story()
	var book := _put(main, &"book_smith")
	main.player.global_position = Iso.tile_to_screen(Vector2(20.0, 20.0))
	main.clock.minutes = 24.0 * 60.0 + 30.0
	await seconds(0.2)
	check(main.player.sleep.get_reading_problem(book) == "READ_TOO_DARK", "outside at night: " + main.player.sleep.get_reading_problem(book))
	main.player.global_position = main.sister.home.get_stove().global_position + Iso.tile_to_screen(Vector2(0.0, 1.5))
	await seconds(0.2)
	check(main.sister.home.get_stove().is_burning and main.player.sleep.get_reading_problem(book).is_empty(), "by the fire one can")


func test_light_makes_it_quicker() -> void:
	var main := await start_story()
	var book := _put(main, &"book_smith")
	check_near(main.player.sleep.get_minutes_to_read(book), HOURS, 0.1, "an hour")
	main.sister.home.build(Home.find_upgrade(&"power"))
	check_near(main.player.sleep.get_minutes_to_read(book), HOURS / 1.25, 0.1, "less by electric light")


func test_nomin_listens() -> void:
	var main := await start_story()
	var sister := main.sister
	var book := _put(main, &"book_smith")
	sister.needs.fear = 30.0
	sister.needs.joy = 40.0
	sister.global_position = main.player.global_position + Vector2(20, 0)
	await seconds(0.3)
	check(sister.senses.is_with_brother, "she is there")
	var bond := sister.needs.bond
	main.player.deeds.read(book, HOURS)
	check(sister.needs.bond > bond and sister.needs.fear < 30.0 and sister.needs.joy > 40.0, "she likes it")
	check(main.notices.get_toast().begins_with(tr("NOTICE_BOOK_OPENS").get_slice("%", 0)), "and he knows what it is good for: " + main.notices.get_toast())


## At a chair, a bed, or on the page that lists them all.
func test_where_one_begins_to_read() -> void:
	var main := await start_story()
	var spot := main.sister.home.building.find_children("*", "RestSpot", true, false)[0] as RestSpot
	main.player.global_position = spot.get_stand(main.player.global_position)
	await seconds(0.2)
	for grid in main.sister.home.get_stores().grids:
		grid.restore([])
	main.player.inventory.load_dict({})
	main.rest_panel.open(spot)
	var button := main.rest_panel.get_node(^"Safe/Panel/Box/Read") as Button
	check(not button.visible, "no book, no button")
	main.rest_panel.close()
	_put(main, &"book_kitchen")
	main.rest_panel.open(spot)
	check(button.visible and button.text.contains(tr("ITEM_BOOK_KITCHEN")), "then it is offered: " + button.text)
	button.pressed.emit()
	await seconds(0.3)
	check(main.player.sleep.mode == SleepComponent.Mode.READ and not main.rest_panel.is_open(), "he reads")
	main.player.sleep.wake()
	await seconds(0.3)
	main.hero_panel.open()
	main.hero_panel.turn_to(HeroPanel.BOOKS)
	check(main.hero_panel.get_entry_ids().size() == LessonProperties.get_all().size(), "all of them are listed")
	check(main.hero_panel.get_entry_ids()[0] == "book_kitchen", "the one at hand first")
	var far := main.hero_panel._find("book_smith")
	check(far.is_dim and far.lines[0].text == tr("ITEM_BOOK_SMITH_WHERE"), "of the others he knows where they might be")
	main.hero_panel.choose("book_kitchen")
	(main.hero_panel.get_node(^"%Action") as Button).pressed.emit()
	await seconds(0.3)
	check(main.player.sleep.mode == SleepComponent.Mode.READ and not main.hero_panel.is_open(), "and from there he reads as well")


# --- what it opens ------------------------------------------------------------------------------

func test_work_says_what_it_needs() -> void:
	var main := await start_story()
	var home := main.sister.home
	for _i in 2:
		home.build(Home.find_upgrade(&"door"))
	var step := Home.find_upgrade(&"door").get_step(3)
	for id in step.costs:
		for _i in step.costs[id]:
			home.get_stores().put(ItemDatabase.make(id))
	_at(main, home.building.find_children("*", "Toolbox", true, false)[0] as Node2D)
	var work := _find_work(home, &"door")
	check(work.is_unknown and work.needs.size() == 2 and not work.needs[0].is_met and not work.needs[1].is_met, "a book and a skill are missing")
	check(not work.is_possible(Stores.around(main.player)), "material alone is not enough")
	main.player.deeds.read(ItemDatabase.get_item(&"book_smith"), HOURS * 2.0)
	check(_find_work(home, &"door").is_unknown, "nor the wrong chapters")
	main.player.deeds.read(ItemDatabase.get_item(&"book_smith"), HOURS)
	work = _find_work(home, &"door")
	check(not work.is_unknown and work.needs[0].is_met, "now he knows how")
	teach(main, &"craft", 2)
	work = _find_work(home, &"door")
	check(work.is_possible(Stores.around(main.player)) and home.get_level(&"door") == 2, "and can, but it is not there yet")
	check(work.get_minutes(main.player) >= 1, "it takes %d minutes" % work.get_minutes(main.player))


## Houses of older games keep what they have, whatever it would need today.
func test_old_games_know_what_they_knew() -> void:
	var main := await start_story()
	main.player.deeds.load_state({day = 3, lessons = ["book_smith", "book_stoves"]})
	check(main.player.deeds.knows(&"book_smith", 1) and main.player.deeds.knows(&"book_smith", 3) and main.player.deeds.get_chapters(ItemDatabase.get_item(&"book_stoves")) == 3, "a book is all of its chapters")
	var home := main.sister.home
	check(home.get_stores().count(Home.NOTEBOOK) == 1, "mother's notebook lies in a new house")
	home.load_state(home.save_state())
	await seconds(0.1)
	check(home.get_stores().count(Home.NOTEBOOK) == 1, "still one of them")
	for grid in home.get_stores().grids:
		grid.restore([])
	home.load_state({levels = {door = 3, stove = 4, power = 3}})
	await seconds(0.1)
	check(home.get_stores().count(Home.NOTEBOOK) == 1, "and it turns up in an old one")
	check(home.get_level(&"door") == 3 and home.get_level(&"stove") == 4 and home.get_level(&"water") == 0, "nothing is taken away")


# --- the great cold -----------------------------------------------------------------------------

func test_what_is_outside_has_to_wait() -> void:
	var main := await start_story()
	var home := main.sister.home
	read_all_books(main)
	var facts := Facts.of(main)
	check(int(facts.get_value("unbuilt")) == Home.get_upgrades().size(), "everything is open")
	main.season.shut()
	var outside := 0
	var inside := 0
	for upgrade in Home.get_upgrades():
		for level in range(1, upgrade.levels + 1):
			var work := _find_work(home, upgrade.id)
			var step := upgrade.get_step(level)
			check(work.is_out_of_reach == step.is_outdoors, "%s %d" % [upgrade.id, level])
			outside += int(step.is_outdoors)
			inside += int(not step.is_outdoors)
			if step.is_outdoors:
				check(work.problem == tr("NEEDS_THAW") and not work.is_possible(Stores.around(main.player)), "%s %d: after the thaw" % [upgrade.id, level])
			home.build(upgrade)
		home.site.finish()
	check(inside >= 30 and outside >= 12, "%d steps inside, %d outside" % [inside, outside])
	check(int(Facts.of(main).get_value("unbuilt")) == 0, "and nothing is left")


## Everything that makes the days shut in bearable can be had without going out.
func test_enough_to_do_indoors() -> void:
	var main := await start_story()
	main.season.shut()
	var home := main.sister.home
	for id: StringName in [&"insulation", &"windows", &"inner", &"stove", &"water", &"larder", &"medicine", &"beds", &"cosy", &"chest", &"bench", &"jars", &"rack"]:
		check(home.can_reach(Home.find_upgrade(id)), "%s can be built" % id)
	for recipe in Recipe.get_everything():
		for id: StringName in recipe.costs:
			check(ItemDatabase.get_item(id) != null, "%s: %s" % [recipe.id, id])
	var open := StoryBook.get_plans().filter(func(plan: StoryBook.Plan) -> bool: return not plan.is_outside).map(func(plan: StoryBook.Plan) -> StringName: return plan.kind)
	var kinds := {}
	for kind: StringName in open:
		kinds[kind] = true
	check(kinds.size() >= 7 and kinds.has(&"learn"), "plans of %d kinds: %s" % [kinds.size(), kinds.keys()])


# --- what the house gives -----------------------------------------------------------------------

func test_water_is_kept() -> void:
	var main := await start_story()
	var home := main.sister.home
	var tank := home.water
	home.get_stove().load_state({fuel = 600.0, is_burning = true})
	check(tank.get_room() == 0.0 and tank.get_free() == 0.0, "no barrel, no water")
	home.build(Home.find_upgrade(&"water"))
	home.site.finish()
	check(tank.get_room() == 8.0, "a barrel of eight bottles")
	var barrel := home.building.find_children("*", "WaterBarrel", true, false).filter(func(one: WaterBarrel) -> bool: return one.is_visible_in_tree())[0] as WaterBarrel
	_at(main, barrel)
	main.player.inventory.load_dict({})
	for grid in Stores.around(main.player).grids:
		grid.restore([])
	for _i in 3:
		main.player.inventory.grid.add(ItemDatabase.make(&"snow_bottle"))
	check(barrel.get_chore(main.player) == WaterBarrel.Chore.POUR, "snow goes in")
	barrel.interact(main.player)
	check(tank.snow == 3.0 and Stores.around(main.player).count(&"empty_bottle") == 3 and Stores.around(main.player).count(&"snow_bottle") == 0, "and the bottles are empty")
	check(barrel.get_chore(main.player) == WaterBarrel.Chore.NONE, "it is not water yet")
	home.building.get_climate().temperatures.fill(15.0)
	main.clock.advance(3.0 * HOURS)
	check(tank.get_bottles() == 3, "the warmth of the kitchen melts it: %.1f" % tank.water)
	check(barrel.get_chore(main.player) == WaterBarrel.Chore.FILL, "then the bottles can be filled")
	barrel.interact(main.player)
	check(tank.get_bottles() == 0 and Stores.around(main.player).count(&"water_bottle") == 3, "three of them")
	tank.add_snow(100.0)
	check(tank.snow == 8.0, "no more than there is room for")
	tank.water = 4.0
	tank.snow = 0.0
	home.get_stove().load_state({fuel = 0.0})
	home.building.get_climate().temperatures.fill(-12.0)
	check(tank.get_pace() < 0.0, "in a house that freezes")
	main.clock.advance(HOURS)
	check(tank.water < 4.0 and tank.snow > 0.0, "it freezes: %.1f of water" % tank.water)
	main.player.needs.hydration = 20.0
	check(barrel.get_chore(main.player) == WaterBarrel.Chore.DRINK, "who is thirsty drinks")
	barrel.interact(main.player)
	check(main.player.needs.hydration > 30.0, "better")
	var kept := tank.save_state()
	home.load_state(home.save_state())
	check_near(tank.water, kept.water, 0.02, "kept in the save")
	check(Facts.of(main).get_value("barrel") == tank.water, "the story knows of it")


func test_doors_keep_the_warmth_in() -> void:
	var main := await start_story()
	var home := main.sister.home
	var climate := home.building.get_climate()
	var results: Array[float] = []
	for level in 3:
		main.clock.minutes = 10.0 * HOURS
		climate.temperatures.fill(0.0)
		home.get_stove().load_state({fuel = 2000.0, is_burning = true})
		for _i in 6 * 60:
			main.weather.outdoor_temperature = -25.0
			climate.call(&"_advance", 1.0)
		results.append(climate.get_temperature_at(home.get_stove().global_position))
		home.build(Home.find_upgrade(&"inner"))
	check(results[1] > results[0] + 0.5 and results[2] > results[1] + 0.3, "warmer by the stove: %s" % [results])


func test_the_sick_get_well_sooner() -> void:
	var main := await start_story()
	check(Home.get_care_factor(main.player) == 1.0, "as anywhere")
	for _i in 2:
		main.sister.home.build(Home.find_upgrade(&"medicine"))
	check_near(Home.get_care_factor(main.player), 1.6, 0.001, "in their house")
	main.player.global_position = Iso.tile_to_screen(Vector2(20.0, 20.0))
	check(Home.get_care_factor(main.player) == 1.0, "and not in the street")


func test_beds_and_bench() -> void:
	var main := await start_story()
	var home := main.sister.home
	var spot := home.building.find_children("*", "RestSpot", true, false).filter(func(one: RestSpot) -> bool: return one.quality > 0.5)[0] as RestSpot
	var before := spot.get_recovery()
	for _i in 3:
		home.build(Home.find_upgrade(&"beds"))
		home.build(Home.find_upgrade(&"bench"))
	check_near(spot.get_recovery(), before * 1.35, 0.01, "a third more rest")
	_at(main, home.building.find_children("*", "Toolbox", true, false)[0] as Node2D)
	check_near(Crafting.get_upkeep(main.player), 0.5, 0.001, "tools wear half as fast at the finest bench")


## Every step that says so has room for things, and it is the room that it says.
func test_cupboards_hold_what_they_promise() -> void:
	var main := await start_story()
	var home := main.sister.home
	for upgrade in Home.get_upgrades():
		var before := _get_pockets(home)
		for level in range(1, upgrade.levels + 1):
			home.build(upgrade)
			home.site.finish()
			check(_get_pockets(home) - before == roundi(upgrade.get_step(level).effects.get(&"space", 0.0)), "%s %d: %d pockets" % [upgrade.id, level, _get_pockets(home) - before])


# --- the panel ----------------------------------------------------------------------------------

func test_the_list_is_in_groups() -> void:
	var main := await start_story()
	var home := main.sister.home
	var toolbox := home.building.find_children("*", "Toolbox", true, false)[0] as Toolbox
	_at(main, toolbox)
	toolbox.interact(main.player)
	var panel := main.work_panel
	var all := panel.get_entry_ids()
	check(Home.get_upgrades().all(func(upgrade: HomeUpgrade) -> bool: return all.count("build_" + upgrade.id) == 1), "each of them once")
	var found := 0
	for group in HomeUpgrade.GROUPS:
		panel.show_group(group)
		var some := panel.get_entry_ids()
		check(panel.get_group() == group and some.size() >= 2, "%s: %s" % [group, some])
		found += some.size()
		var was_dim := false
		for entry in panel._entries:
			check(not was_dim or entry.is_dim, "%s: %s comes after what can be done" % [group, entry.id])
			was_dim = entry.is_dim
	check(found == Home.get_upgrades().size(), "%d in all groups" % found)
	panel.show_group(HomeUpgrade.GROUPS[-1])
	check(panel.get_group().is_empty() and panel.get_entry_ids().size() == all.size(), "pressed again it shows everything")
	panel.turn_to(WorkPanel.MAKE)
	check(not panel._chips.visible, "only for the house")


func test_an_entry_tells_everything() -> void:
	var main := await start_story()
	var home := main.sister.home
	for _i in 2:
		home.build(Home.find_upgrade(&"door"))
	var toolbox := home.building.find_children("*", "Toolbox", true, false)[0] as Toolbox
	for locale: String in ["en", "mn"]:
		TranslationServer.set_locale(locale)
		_at(main, toolbox)
		toolbox.interact(main.player)
		var entry := main.work_panel._find("build_door")
		var texts := entry.lines.map(func(line: Condition.Line) -> String: return line.text)
		var asides := entry.lines.map(func(line: Condition.Line) -> String: return line.aside)
		check(texts.has(tr("COST_TIME")) and asides.has(tr("NEED_BOOK")) and asides.has(tr("NEED_TOOL")), "%s: time, book, skill: %s" % [locale, texts])
		check(texts.has(tr("ITEM_BOOK_SMITH_WHERE")), "%s: where the book is" % locale)
		check(entry.lines.any(func(line: Condition.Line) -> bool: return line.is_gain), "%s: what it gives" % locale)
		check(not texts.any(func(text: String) -> bool: return text.begins_with("HOUSE_") or text.begins_with("USE_") or text.begins_with("NEED")), "%s: in words" % locale)
		main.work_panel.close()
	TranslationServer.set_locale("en")


# --- helpers ------------------------------------------------------------------------------------

func _put(main: Main, id: StringName) -> ItemDefinition:
	check(Stores.around(main.player).put(ItemDatabase.make(id)), "room for %s" % id)
	return ItemDatabase.get_item(id)


func _at(main: Main, node: Node2D) -> void:
	main.player.global_position = PathFollower.nearest_walkable(main.player, node.global_position)
	main.player.reset_physics_interpolation()


func _find_work(home: Home, id: StringName) -> Work:
	return home.get_work().filter(func(work: Work) -> bool: return work.upgrade != null and work.upgrade.id == id)[0]


func _get_pockets(home: Home) -> int:
	return home.get_stores().grids.reduce(func(sum: int, grid: InventoryGrid) -> int: return sum + grid.columns * grid.rows, 0)
