extends TestSuite
## What he sets himself for the day, what cannot wait, and what the neighbour asks for.

var _main: Main


## The second morning, he is up, and nothing happens by itself.
func _begin() -> void:
	_main = await start_story()
	_main.events.is_paused = true
	_main.sister.set_physics_process(false)
	_main.sister.needs.is_paused = true
	_main.clock.minutes = (24.0 + 8.0) * 60.0
	_main.day_plan.look()


func _plans() -> DayPlan:
	return _main.day_plan


func _set_plan(id: StringName) -> DayPlan.Entry:
	_plans().plans.assign({id: false})
	return _find(id)


func _find(id: StringName) -> DayPlan.Entry:
	for entry in _plans().get_entries():
		if entry.id == id:
			return entry
	return null


func test_every_plan_makes_sense() -> void:
	var ids := {}
	for plan in StoryBook.get_plans():
		check(not ids.has(plan.id), "%s once" % plan.id)
		ids[plan.id] = true
		check(Facts.is_known(plan.fact) and plan.goal > 0.0, "%s: %s" % [plan.id, plan.fact])
		if plan.fact.begins_with("today."):
			check(StringName(plan.fact.trim_prefix("today.")) in DeedsComponent.ALL, "%s: nobody counts %s" % [plan.id, plan.fact])
		check(not plan.does.is_empty(), "%s is good for something" % plan.id)
		for effect in plan.does:
			var words := effect.split(" ")
			check(words[0] in ["learn", "joy", "bond", "fear"], "%s: %s" % [plan.id, effect])
			check(words[0] != "learn" or Skill.find(StringName(words[1])) != null and float(words[2]) > 0.0, "%s: %s" % [plan.id, effect])
		for condition: String in plan.when:
			for parts: Array in Conditions.parse(condition):
				check(Facts.is_known(parts[0]), "%s: nobody knows %s" % [plan.id, parts[0]])
		for locale: String in ["en", "mn"]:
			TranslationServer.set_locale(locale)
			for key: String in [plan.text, plan.text + "_TEXT"]:
				check(tr(key) != key, "%s in %s" % [key, locale])
	TranslationServer.set_locale("en")
	check(ids.size() >= 20, "%d plans" % ids.size())


func test_three_things_every_morning() -> void:
	await _begin()
	var seen := {}
	var before: Array = []
	var repeated := 0
	for day in range(3, 13):
		check(_plans().plans.size() == DayPlan.NUMBER, "day %d: %s" % [day - 1, _plans().plans.keys()])
		var kinds := _plans().plans.keys().map(func(id: StringName) -> StringName: return StoryBook.find_plan(id).kind)
		check(kinds[0] != kinds[1] and kinds[1] != kinds[2] and kinds[0] != kinds[2], "three different ones: %s" % [kinds])
		check(kinds.any(func(kind: StringName) -> bool: return kind in DayPlan.FOR_HOME), "one of them for her or for the house: %s" % [_plans().plans.keys()])
		check(&"fight" not in kinds, "nobody is near the house, so nobody has to be fought")
		for id: StringName in _plans().plans:
			seen[id] = true
			repeated += int(id in before)
			check(_find(id).number < _find(id).goal, "%s is still to be done" % id)
		before = _plans().plans.keys()
		_main.clock.minutes = ((day - 1) * 24.0 + 3.0) * 60.0
		_plans().look()
		check(_plans().plans.keys() == before, "nobody plans at night")
		_main.clock.minutes = ((day - 1) * 24.0 + 8.0) * 60.0
		_plans().look()
	check(seen.size() >= 9, "not always the same: %d in ten days, %d the day after" % [seen.size(), repeated])


## At home when it gets dark, however he spent the day.
func test_home_by_dark() -> void:
	await _begin()
	_main.player.deeds.today.clear()
	var dusk := (get_tree().get_first_node_in_group(&"daylight") as Daylight).dusk
	for is_home: bool in [false, true]:
		_main.clock.minutes = (24.0 * (2.0 + int(is_home)) + dusk - 0.3) * 60.0
		if is_home:
			_main.player.global_position = _main.sister.home.get_centre()
		else:
			put(_main.player, Vector2(10.0, 12.6))
		for _i in 40:
			_main.clock.advance(1.0)
		check(_main.player.deeds.get_today(&"home_by_dark") == float(is_home), "at home: %s, counted: %.0f" % [is_home, _main.player.deeds.get_today(&"home_by_dark")])


## What one needs near the house, one looks at from the house.
func test_what_the_new_facts_say() -> void:
	await _begin()
	var facts := Facts.of(_main.story)
	check(facts.get_value("zombies_around") == 0, "nobody")
	_main.spawn_zombie(PathFollower.nearest_walkable(_main.player, _main.sister.home.get_centre() + Iso.to_screen(Vector2(-18.0, 2.0))), load("res://entities/zombie/walker.tres"))
	check(facts.get_value("zombies_around") == 1, "one in the neighbourhood")
	for grid in _main.sister.home.get_stores().grids:
		grid.load_array([])
	check(facts.get_value("her_meals") == 0, "empty cupboards")
	_main.sister.home.get_stores().grids[0].add(ItemDatabase.make(&"canned_beef", 1))
	check(facts.get_value("her_meals") == 1, "a tin: %s" % facts.get_value("her_meals"))
	_main.sister.needs.joy = 20.0
	check(facts.get_value("her_happy") == 0, "sad")
	_main.sister.needs.joy = 80.0
	check(facts.get_value("her_happy") == 1, "happy")


func test_the_first_day_belongs_to_the_story() -> void:
	_main = await start_story()
	_plans().look()
	check(_plans().plans.is_empty(), "nothing on top of that")


func test_doing_it() -> void:
	await _begin()
	_main.player.deeds.today.clear()
	var entry := _set_plan(&"cook")
	check(entry.get_line().contains("0/2"), "says how far he is: %s" % entry.get_line())
	var heard: Array[StringName] = []
	_plans().finished.connect(func(one: DayPlan.Entry) -> void: heard.append(one.id))
	var points := _main.player.skills.get_points(Skill.find(&"care"))
	_main.player.deeds.add(&"cook")
	_plans().look()
	check(heard.is_empty() and _find(&"cook").get_progress() == 0.5, "half of it")
	_main.player.deeds.add(&"cook")
	_plans().look()
	await seconds(0.1)
	check(heard == [&"cook"] and _find(&"cook").is_done, "done: %s" % [heard])
	check(_main.player.skills.get_points(Skill.find(&"care")) > points + 6.0, "he has learned something by it")
	check(_main.story.get_count(&"good_days") == 1, "all that he wanted to do")
	_plans().look()
	check(heard.size() == 1, "only once")
	check(_plans().get_next() == null, "nothing left")


func test_nothing_is_lost_by_leaving_it() -> void:
	await _begin()
	var bond := _main.sister.needs.bond
	_main.clock.minutes = (48.0 + 8.0) * 60.0
	_plans().look()
	check(_main.sister.needs.bond == bond and _main.story.get_count(&"good_days") == 0, "a new day, nothing else")
	check(_plans().plans.values().all(func(done: bool) -> bool: return not done), "three new ones")


func test_it_stands_on_the_screen() -> void:
	await _begin()
	_set_plan(&"cook")
	_main.player.deeds.today.clear()
	await seconds(1.2)
	var row := _main.hud.get_node(^"%PlanRow") as Control
	check(row.visible and (_main.hud.get_node(^"%Plan") as Label).text == _find(&"cook").get_line(), "on the HUD: %s" % (_main.hud.get_node(^"%Plan") as Label).text)
	_main.player.deeds.add(&"cook", 2.0)
	await seconds(1.2)
	check(not row.visible, "gone when it is done")


func test_what_cannot_wait_comes_first() -> void:
	await _begin()
	var news: Array[StringName] = []
	_plans().planned.connect(func(entries: Array[DayPlan.Entry]) -> void: news.append_array(entries.map(func(entry: DayPlan.Entry) -> StringName: return entry.id)))
	_main.item_drops.create_pile(_main.player.global_position + Vector2(300, 0), &"", &"crate")
	_plans().look()
	check(news == [DayPlan.CRATE] and _plans().get_entries()[0].id == DayPlan.CRATE and _plans().get_next().is_urgent, "the crate: %s" % [news])
	_plans().look()
	check(news.size() == 1, "said once")


func test_errands() -> void:
	await _begin()
	var story := _main.story
	var basket := get_tree().get_nodes_in_group(&"containers").filter(func(one: LootContainer) -> bool: return one.type.id == &"basket")[0] as LootContainer
	var neighbour := basket.get_node(^"../Neighbour") as Neighbour
	_main.player.global_position = _main.sister.home.get_centre()
	story.set_flag(&"knocked")
	neighbour._wait(_main.clock)
	check(Neighbour.get_errand(story).is_empty(), "she does not know him yet")
	story.counts[&"basket_given"] = Neighbour.TRUST_AFTER_MEALS
	for number in Neighbour.ERRANDS.size() + 1:
		neighbour._wait(_main.clock)
		var errand := Neighbour.get_errand(story)
		check(errand == Neighbour.ERRANDS[number % Neighbour.ERRANDS.size()], "errand %d: %s" % [number, errand])
		check(ItemDatabase.get_item(errand[0]) != null and ItemDatabase.get_item(errand[2]) != null, "there are such things: %s" % [errand])
		check(_find(DayPlan.ERRAND).text.contains(tr(ItemDatabase.get_item(errand[0]).name_key)), "on the list: %s" % _find(DayPlan.ERRAND).text)
		basket.get_grid().restore([])
		for _i: int in errand[1]:
			check(basket.get_grid().add(ItemDatabase.make(errand[0])), "room for %s" % errand[0])
		neighbour._wait(_main.clock)
		check(basket.get_grid().count_of(errand[0]) == 0 and basket.get_grid().count_of(errand[2]) == errand[3], "%s for %s" % [errand[0], errand[2]])
		check(_main.player.deeds.get_total(&"errand") == number + 1.0, "it counts")
		neighbour._wait(_main.clock)
		check(Neighbour.get_errand(story).is_empty(), "not another one at once")
		story.marks[&"errand"] = _main.clock.day - Neighbour.DAYS_BETWEEN_ERRANDS


func test_plans_are_saved() -> void:
	await _begin()
	_main.player.deeds.today.clear()
	_set_plan(&"cook")
	_main.player.deeds.add(&"cook", 2.0)
	_plans().look()
	var state: Dictionary = JSON.parse_string(JSON.stringify(_plans().save_state()))
	_plans().load_state({})
	check(_plans().plans.is_empty(), "nothing")
	_plans().load_state(state)
	check(_plans().plans == ({&"cook": true} as Dictionary[StringName, bool]), "as it was: %s" % _plans().plans)
	_plans().look()
	check(_plans().plans.size() == 1, "and the day is not planned a second time")
	state.plans["something_old"] = false
	_plans().load_state(state)
	check(_plans().plans.size() == 1, "what is no longer in the game is left out")


## A crate is something to look for from the moment it is down until he has found it.
func test_a_crate_is_found_once() -> void:
	await _begin()
	put(_main.player, Vector2(26.0, 24.0))
	await seconds(0.2)
	var fell: Array[GroundPile] = []
	_main.events.crate_fell.connect(func(pile: GroundPile) -> void: fell.append(pile))
	check(_main.events.work.run("crate"), "one is on its way")
	check(not Facts.of(_main.story).get_value("crate"), "nobody knows of it while it is still in the air")
	await wait_for(func() -> bool: return not fell.is_empty(), 12.0)
	check(Facts.of(_main.story).get_value("crate") and fell[0].visible and fell[0].container.enabled, "it is down")
	fell[0].container.interact(_main.player)
	check(fell[0].container.get_grid().stacks.size() > 1, "he opens it and leaves the rest")
	check(not Facts.of(_main.story).get_value("crate"), "nothing to look for any more")
	check(_main.events.work.run("crate"), "and another one may fall")
