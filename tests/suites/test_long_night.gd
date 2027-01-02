extends WinterSuite
## The week before the great cold, the door that is shut at its end, and what happens behind it, one
## thing at a time. How it goes as a whole: test_shut_in. See LongNight, Readiness and DayPlan.


## Lets whoever waits be heard, and the story look at how things are.
func _hear(main: Main, minutes := 5.0) -> void:
	main.story.look(minutes)
	main.long_night._look_left = 0.0
	for _i in 3:
		await get_tree().process_frame


## Behind the door, `held` days after it was shut, without anything that would have come until then.
func _behind_the_door(week: StringName, held := 0.0) -> Main:
	var main := await _begin(week)
	_go_to(main, 10, 9.0)
	for event in StoryBook.get_events():
		main.story.happened[event.id] = main.clock.minutes
	main.story.set_flag(&"door_shut")
	main.long_night.shut()
	await _hear(main)
	main.card.close()
	if held > 0.0:
		_go_to(main, 10, 9.0 + held * 24.0)
	return main


func _get_question(main: Main) -> StringName:
	return main.talk_panel.line.topic if main.talk_panel.is_open() else &""


# --- the week ---------------------------------------------------------------------------------------

func test_every_day_is_for_something() -> void:
	var main := await _begin(&"poor")
	main.player.inventory.grid.restore([])
	for box: LootContainer in get_tree().get_nodes_in_group(&"containers"):
		if main.sister.home.building.contains(box.global_position):
			box.get_grid().restore([])
	var goals: Array[StringName] = []
	main.day_plan._goal_day = 0                  # the winter stood still when it looked at this morning
	for day in range(1, 8):
		_go_to(main, day, 7.0)
		main.day_plan.look()
		goals.append(main.day_plan.goal)
		var entry := main.day_plan.get_entries().filter(func(one: DayPlan.Entry) -> bool: return one.is_goal)[0] as DayPlan.Entry
		check(not entry.is_done and not entry.text.begins_with("GOAL_") and not entry.about.begins_with("GOAL_"), "day %d: %s" % [day, entry.get_line()])
	check(goals == ([&"wood_first", &"close", &"felt", &"stores", &"stove", &"supplies", &"wood_last"] as Array[StringName]), "each its own: %s" % [goals])
	_go_to(main, 10, 9.0)
	main.long_night.shut()
	_go_to(main, 11, 9.0)
	main.day_plan.look()
	check(main.day_plan.goal.is_empty(), "behind the door nobody prepares any more")
	check(main.day_plan.plans.keys().all(func(id: StringName) -> bool: return not StoryBook.find_plan(id).is_outside), "nor plans to go out: %s" % [main.day_plan.plans])


func test_what_the_day_is_for_is_done() -> void:
	var main := await _begin(&"poor")
	_go_to(main, 3, 7.0)
	main.day_plan.look()
	check(main.day_plan.goal == &"felt", "felt")
	var joy := main.sister.needs.joy
	main.sister.home.levels[&"insulation"] = 1
	main.day_plan.look()
	check(main.day_plan.is_goal_done and main.sister.needs.joy > joy, "done, and she is glad")
	_go_to(main, 5, 7.0)
	main.sister.home.levels[&"stove"] = 1
	main.day_plan.look()
	var goal := StoryBook.find_goal(main.day_plan.goal)
	check(goal != null and goal.day == 0, "whoever has that already gets what is missing most: %s" % main.day_plan.goal)


func test_what_is_missing_can_be_seen() -> void:
	var main := await _begin(&"modest")
	_go_to(main, 5, 12.0)
	main.hero_panel.open()
	check(HeroPanel.WINTER in main.hero_panel._get_pages(), "there is a page about it")
	main.hero_panel._tab = HeroPanel.WINTER
	var entries := main.hero_panel._get_entries()
	check(entries.size() == Readiness.PARTS.size(), "six things")
	for entry in entries:
		check(entry.progress >= 0.0 and entry.progress <= 1.0 and not entry.aside.is_empty() and entry.section.contains("3"), "%s %s %s" % [entry.text, entry.aside, entry.section])
		for line in entry.lines:
			check(not line.text.contains("READY_") and not line.text.contains("WINTER_"), line.text)
	var food := entries.filter(func(entry: ListPanel.Entry) -> bool: return entry.id == "food")[0] as ListPanel.Entry
	check(food.lines.size() >= 3, "and what of it is missing: %s" % [food.lines.map(func(line: Condition.Line) -> String: return line.text)])
	main.hero_panel.close()
	main.hud._alert_left = 0.0
	main.hud.refresh()
	var row := main.hud.get_node(^"%Winter") as Label
	check(row.is_visible_in_tree() and row.text.contains("3"), "and on the screen: %s" % row.text)
	_go_to(main, 9, 12.0)
	main.hud._alert_left = 0.0
	main.hud.refresh()
	check(row.text == tr("WINTER_HERE"), row.text)


func test_readiness_follows_the_house() -> void:
	var main := await _begin(&"poor")
	var home := main.sister.home
	var get_share := func(id: StringName) -> float: return Readiness.get_part(main, id).share
	var before := {house = get_share.call(&"house"), warmth = get_share.call(&"warmth"), food = get_share.call(&"food"), firewood = get_share.call(&"firewood")}
	home.levels[&"insulation"] = 1
	home.levels[&"door"] = 1
	home.apply(&"insulation")
	check(get_share.call(&"house") > before.house and get_share.call(&"warmth") > before.warmth, "felt is good for both")
	home.get_stores().put(ItemDatabase.make(&"canned_beef"))
	home.get_stores().put(ItemDatabase.make(&"firewood"))
	check(get_share.call(&"food") > before.food and get_share.call(&"firewood") > before.firewood, "every tin and every log counts")
	var warmth: float = get_share.call(&"warmth")
	home.set_draught(0.3)
	check(get_share.call(&"warmth") < warmth, "a hole does too")


## What the page promises is what comes: the room gets as warm as Readiness says.
func test_it_gets_as_warm_as_foretold() -> void:
	for week: StringName in [&"good", &"modest", &"poor"]:
		var main := await _begin(week)
		_go_to(main, 12, 12.0)
		var home := main.sister.home
		home.get_stove().fuel_minutes = 1e6
		home.get_stove().ignite()
		for _i in 600:
			home.building.get_climate()._advance(5.0)
		var air := home.building.get_climate().temperatures[Home.LIVING_ROOM]
		check_near(air, Readiness.get_expected(main, home), 5.0, "%s: %.1f°" % [week, air])
		await after_each()


# --- the door ----------------------------------------------------------------------------------------

func test_he_shuts_the_door() -> void:
	var main := await _begin(&"modest")
	var home := main.sister.home
	_go_to(main, 9, 12.0)
	await _hear(main)
	main.card.close()
	main.talk_panel.close()
	check(not main.season.is_shut_in() and not main.story.happened.has(&"last_door"), "not on the day before")
	_go_to(main, 10, 9.0)
	await _hear(main)
	check(_get_question(main) == &"last_door", "he is asked: %s %s" % [_get_question(main), main.long_night.to_tell])
	main.talk_panel.go_on()
	main.talk_panel.answer(1)
	while main.talk_panel.is_open():
		main.talk_panel.go_on()
	check(not main.season.is_shut_in(), "there was one more thing")
	_go_to(main, 10, 15.0)
	await _hear(main)
	check(_get_question(main) == &"door_closed", "then the snow does it: %s" % _get_question(main))
	check(not main.season.is_shut_in(), "once it is told")
	while main.talk_panel.is_open():
		main.talk_panel.go_on()
	main.long_night._look_left = 0.0
	for _i in 3:
		await get_tree().process_frame
	check(main.season.is_shut_in() and main.story.chapter == LongNight.CHAPTER_SHUT, "chapter 2")
	check(main.card.visible and main.card._pages.size() == 3, "with a card, and how the house stands: %d" % main.card._pages.size())
	check(main.long_night.verdict.size() == 6, "six parts: %s" % main.long_night.verdict)
	check(main.long_night.get_verdict_text().count("\n") == 6 and not main.long_night.get_verdict_text().contains("READY_"), main.long_night.get_verdict_text())
	main.card.close()
	var door := home.get_front_door()
	check(door.is_snowed and not door.set_open(true), "it stays shut")
	var health := door.health.current
	door.receive_hit(50.0, main.player)
	check(is_equal_approx(door.health.current, health), "nobody comes through the snow")


func test_it_waits_until_he_is_home() -> void:
	var main := await _begin(&"modest")
	main.player.global_position = Iso.tile_to_screen(Vector2(4, 4))
	_go_to(main, 10, 20.0)
	await _hear(main)
	main.card.close()
	check(not main.season.is_shut_in() and not main.story.happened.has(&"door_closed"), "nobody is shut out")
	main.player.global_position = main.sister.home.get_centre()
	await _hear(main)
	check(main.story.happened.has(&"door_closed"), "but as soon as he is there")


func test_a_question_does_not_go_away() -> void:
	var main := await _behind_the_door(&"poor")
	main.long_night.to_tell.append(&"trial_mice")
	await _hear(main)
	check(_get_question(main) == &"trial_mice", "mice")
	main.talk_panel.close()
	await get_tree().process_frame
	main.long_night._look_left = 0.0
	await get_tree().process_frame
	check(main.talk_panel.is_open() and _get_question(main) == &"trial_mice", "he is asked again")
	_answer(main)
	main.long_night._look_left = 0.0
	await get_tree().process_frame
	check(not main.talk_panel.is_open() and main.long_night.to_tell.is_empty(), "until he has answered")


func test_an_answer_can_cost_something() -> void:
	var main := await _behind_the_door(&"modest")
	var stores := Stores.around(main.player)
	while stores.take(&"wooden_plank"):
		pass
	main.long_night.to_tell.append(&"trial_roof")
	await _hear(main)
	var choices := main.talk_panel.line.choices
	check(not choices[0].costs.is_empty() and not main.talk_panel.can_answer(choices[0]), "no planks, no post")
	main.talk_panel.answer(0)
	check(not main.talk_panel._has_answered, "and that is no answer")
	stores.put(ItemDatabase.make(&"wooden_plank"))
	stores.put(ItemDatabase.make(&"wooden_plank"))
	check(main.talk_panel.can_answer(choices[0]), "with two of them it is")
	main.talk_panel.answer(0)
	check(stores.count(&"wooden_plank") == 0 and main.talk_panel._has_answered, "they are used up")


# --- behind it ------------------------------------------------------------------------------------------

func test_what_goes_wrong_and_what_helps() -> void:
	var main := await _behind_the_door(&"poor")
	var home := main.sister.home
	var climate := home.building.get_climate()
	var night := main.long_night
	home.set_draught(0.0)
	var whole := climate.insulation
	night._do("draught", ["0.3"])
	check(climate.insulation < whole * 0.75, "the roof lets the warmth out")
	var ids := home.get_work().map(func(work: Work) -> String: return work.id)
	check("gap" in ids and "stuffed" in ids and "one_room" in ids, "something can be done about it: %s" % [ids])
	for work in home.get_work():
		if work.id in ["gap", "stuffed", "one_room"]:
			check(not work.title.begins_with("WORK_") and not work.text.begins_with("WORK_"), work.title)
			work.finish.call()
	check(climate.insulation > whole + 0.5, "and it is more than before")
	check(home.get_work().all(func(work: Work) -> bool: return work.id not in ["gap", "stuffed", "one_room"]), "each of them once")
	var broken := home.get_windows().filter(func(window: WindowPane) -> bool: return window.is_broken).size()
	night._do("burst", [])
	check(home.get_windows().filter(func(window: WindowPane) -> bool: return window.is_broken).size() == broken + 1, "a bare window gives way")
	for window in home.get_windows():
		window.is_boarded = true
	night._do("burst", [])
	check(home.get_windows().filter(func(window: WindowPane) -> bool: return window.is_broken).size() == broken + 1, "one with boards does not")
	for _i in 10:
		home.get_stores().put(ItemDatabase.make(&"boortsog"))
	var tins := home.get_stores().count(&"canned_beef")
	night._do("spoil", ["0.3"])
	check(home.get_stores().count(&"boortsog") == 7 and home.get_stores().count(&"canned_beef") == tins, "mice do not open tins")
	var wood := Stores.around(main.player).count(&"firewood")
	main.story.run(["give firewood 14"])
	check(Stores.around(main.player).count(&"firewood") + _on_the_ground(&"firewood") >= wood + 14, "the fence")


func _on_the_ground(id: StringName) -> int:
	return get_tree().get_nodes_in_group(&"ground_piles").reduce(func(sum: int, pile: GroundPile) -> int: return sum + pile.container.get_grid().count_of(id), 0)


func test_the_neighbour_gives_what_is_missing() -> void:
	var main := await _behind_the_door(&"good")
	var stores := main.sister.home.get_stores()
	while stores.take(&"firewood"):
		pass
	main.long_night._do("basket", [])
	check(Stores.around(main.player).count(&"coal") == LongNight.BASKET[&"firewood"][1], "coal for somebody without wood")


func test_eating_less() -> void:
	var main := await _behind_the_door(&"modest")
	var his := main.player.needs
	var hers := main.sister.needs
	check_near(his.rate, LongNight.QUIET_LIFE, 0.001, "he needs less indoors")
	check(his.starving_damage_per_minute < 2.0 and hers.starving_damage < 1.5, "and hunger is slow")
	var lasts := Readiness.get_part(main, &"food").share
	main.long_night._do("portions", ["0.6", "1"])
	check(his.appetite < 0.7 and is_equal_approx(hers.rate, LongNight.QUIET_LIFE), "she eats as always")
	check(Readiness.get_part(main, &"food").share > lasts, "it lasts longer")
	var rest := main.player.rest.value
	his.satiety = 80.0
	his.advance(100.0)
	var eaten := 80.0 - his.satiety
	for _i in 20:
		main.long_night._on_ticked()
	check(main.player.rest.value < rest, "he feels it")
	main.long_night.thaw()
	check(is_equal_approx(his.rate, 1.0) and is_equal_approx(his.appetite, 1.0), "afterwards it is as before")
	his.satiety = 80.0
	his.advance(100.0)
	check(80.0 - his.satiety > eaten * 1.8, "also the hunger")


func test_snow_at_the_door() -> void:
	var main := await _behind_the_door(&"modest")
	var door := main.sister.home.get_front_door()
	var stores := Stores.around(main.player)
	main.player.global_position = main.sister.home.get_centre()
	var snow := ItemDatabase.get_item(&"empty_bottle").find(TransformProperties) as TransformProperties
	check(snow.place == TransformProperties.Place.SNOW and not snow.is_possible(main.player), "not in the middle of the room")
	main.player.global_position = door.get_centre().lerp(main.sister.home.get_centre(), 0.25)
	main.player.reset_physics_interpolation()
	await seconds(0.3)
	check(snow.is_possible(main.player), "but at the door")
	var empty := stores.count(&"empty_bottle")
	check(empty > 0, "there are bottles")
	door._on_interacted(main.player)
	check(main.player.task.is_busy(), "he fills them")
	await wait_for(func() -> bool: return not main.player.task.is_busy(), 6.0)
	check(Stores.around(main.player).count(&"snow_bottle") == empty, "all at once: %d %d" % [Stores.around(main.player).count(&"snow_bottle"), _on_the_ground(&"snow_bottle")])
	main.player.needs.hydration = 20.0
	door._on_interacted(main.player)
	await wait_for(func() -> bool: return not main.player.task.is_busy(), 6.0)
	check(main.player.needs.hydration > 30.0, "without one he eats it: nobody dies of thirst in the snow")


func test_it_is_over_one_day() -> void:
	var main := await _behind_the_door(&"good", 6.2)
	main.story.happened.erase(&"trial_thaw")
	_go_to(main, 17, 8.0)
	await _hear(main)
	check(_get_question(main) == &"trial_thaw", "light: %s" % _get_question(main))
	_answer(main)
	main.long_night._look_left = 0.0
	for _i in 3:
		await get_tree().process_frame
	check(main.season.phase == Season.Phase.THAW and main.story.chapter == LongNight.CHAPTER_THAW, "the morning after")
	check(main.card.visible and main.card._pages[0] == "THAW_GOOD", "both are well: %s" % [main.card._pages])
	main.card.close()
	check(main.sister.home.get_front_door().set_open(true), "the door opens")
	var cold := main.season.temperature
	_go_to(main, 22, 8.0)
	check(main.season.temperature > cold + 20.0, "and it is an ordinary winter again: %.0f" % main.season.temperature)
	check(HeroPanel.WINTER not in main.hero_panel._get_pages(), "nobody counts any more")


# --- saved games -------------------------------------------------------------------------------------------

func _get_state(main: Main) -> String:
	var door := main.sister.home.get_front_door()
	return JSON.stringify([main.season.save_state(), main.long_night.save_state(), main.sister.home.save_state(), main.day_plan.save_state(), main.story.chapter,
		door.is_snowed, main.player.needs.rate, main.player.needs.appetite, snappedf(main.sister.home.building.get_climate().insulation, 0.001), snappedf(main.season.temperature, 0.1)])


func _save_and_load(main: Main, when: String) -> void:
	main.story.is_paused = true
	var before := _get_state(main)
	check(main.save_game(), "saved " + when)
	main.start_session(SandboxSettings.new())
	await seconds(0.1)
	main.card.close()
	check(main.season.phase == Season.Phase.PREPARE and main.season.get_days_left() == 7 and main.long_night.verdict.is_empty(), "a new game has its seven days")
	check(not main.sister.home.get_front_door().is_snowed and is_equal_approx(main.player.needs.rate, 1.0), "and an open door")
	check(main.load_game(), "loaded " + when)
	main.story.is_paused = true
	var after := _get_state(main)
	check(after == before, "%s it goes on where it was:\n%s\n%s" % [when, before, after])
	await seconds(0.1)
	check(not main.card.visible, "nobody reads the card twice")


func test_saved_in_the_week() -> void:
	var main := await _begin(&"modest")
	_go_to(main, 4, 15.0)
	main.day_plan.look()
	await _save_and_load(main, "on day 4")
	check(main.season.get_days_left() == 4 and not main.day_plan.goal.is_empty(), "four days are left")


func test_saved_in_the_great_cold() -> void:
	var main := await _begin(&"modest")
	_go_to(main, 9, 15.0)
	await _hear(main)
	_answer(main)
	main.long_night.to_tell = [&"last_door"]
	await _save_and_load(main, "on day 9")
	check(main.season.phase == Season.Phase.FREEZE and _get_question(main) == &"last_door", "what he was to be asked is not forgotten: %s" % _get_question(main))


func test_saved_behind_the_door() -> void:
	var main := await _behind_the_door(&"modest", 2.0)
	main.long_night._do("draught", ["0.25"])
	main.long_night._do("portions", ["0.6", "0.75"])
	main.sister.home.makeshift.append(&"one_room")
	main.sister.home.update_climate()
	await _save_and_load(main, "on the second day inside")
	check(main.season.is_shut_in() and main.long_night.verdict.size() == 6, "with the verdict")
	check_near(main.season.get_days_held(), 2.0, 0.05, "and the days")


func test_saved_afterwards() -> void:
	var main := await _behind_the_door(&"modest", 6.1)
	main.long_night.thaw()
	await _hear(main)
	main.card.close()
	await _save_and_load(main, "after the thaw")
	check(main.season.phase == Season.Phase.THAW and main.story.get_count(&"winter_good") == 1, "it stays over")


func test_everybody_counts_the_same_days() -> void:
	var main := await _begin(&"modest")
	_go_to(main, 11, 9.0)
	main.season.shut()
	main.long_night.refresh()
	var told := Readiness.get_food_left(main.player, Readiness.get_all_stores(main, main.sister.home))
	check(Condition.get_morning_line(main.player, main.sister.home).text.contains(Condition.get_duration_text(told * 24.0)), "what he is told in the morning")
	check(Readiness.get_part(main, &"food").number.begins_with("%.1f" % told), "is what his page says: %s" % Readiness.get_part(main, &"food").number)
	check_near(float(Facts.of(main).get_value("food_days")), told, 0.01, "and what the events go by")
