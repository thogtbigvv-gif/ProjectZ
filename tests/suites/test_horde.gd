extends TestSuite
## The nights in which many of them come: when, how many, with what warning, and that it ends.


func after_each() -> void:
	SandboxSettings.active = SandboxSettings.new()
	await super()


## A game in which only the horde goes on by itself, with nobody else around.
func _begin(day := 4, hour := 6.9) -> Main:
	SandboxSettings.active.needs_rate = 0.0
	SandboxSettings.active.cold = 0.0
	var main := await start_story()
	main.horde.rng.seed = 5
	main.story.is_paused = true                  # no new chapter in between
	main.clock.minutes = ((day - 1) * 24.0 + hour) * 60.0
	main.player.health.maximum = 100000.0
	main.player.health.restore(100000.0)
	main.sister.needs.is_paused = true
	put(main.player, Iso.screen_to_tile(Home.find(main).get_centre()))
	main.horde.is_paused = false
	return main


func test_it_does_not_come_in_the_first_days() -> void:
	var main := await _begin(1)
	for day in range(1, 4):
		for hour in range(0, 24, 2):
			main.clock.minutes = ((day - 1) * 24.0 + hour) * 60.0
			main.horde._on_ticked()
			check(main.horde.phase == Horde.Phase.QUIET, "day %d, %d:00" % [day, hour])
	check(main.horde.day >= main.horde.first_day, "the first one is planned for day %d" % main.horde.day)


func test_the_morning_tells_and_the_evening_brings_them() -> void:
	var main := await _begin()
	var told: Array[String] = []
	main.story.remarked.connect(func(_who: StringName, key: String) -> void: told.append(key))
	main.horde.plan(4)
	main.horde._on_ticked()
	check(not main.horde.is_expected(), "before the signs there is nothing to tell")
	main.clock.minutes = (3 * 24.0 + 7.1) * 60.0
	main.horde._on_ticked()
	check(main.horde.phase == Horde.Phase.COMING, "in the morning he can tell")
	check(told.any(func(key: String) -> bool: return "HORDE_SIGNS" in key), "and says so: %s" % [told])
	check(Facts.of(main).get_value("horde") == "coming", "the story knows")
	check(main.horde.get_hours_left() > 10.0, "%.1f hours to get ready" % main.horde.get_hours_left())
	main.clock.minutes = (3 * 24.0 + main.horde.hour + 0.05) * 60.0
	main.horde._on_ticked()
	check(main.horde.phase == Horde.Phase.HERE and main.horde.number == main.horde.get_size(4), "%d come" % main.horde.number)
	check(main.population.count() <= 1, "but not all at once")


func test_more_of_them_every_time() -> void:
	var main := await _begin()
	var before := 0
	for day in [4, 8, 12, 16, 30]:
		var size := main.horde.get_size(day)
		check(size > before or size == main.horde.most, "day %d: %d" % [day, size])
		before = size
	check(before <= main.horde.most, "and never more than %d" % main.horde.most)
	SandboxSettings.active.hordes = 0.6
	check(main.horde.get_size(12) < 6, "a new game can ask for fewer")


func test_they_walk_in_from_one_side_unseen_and_reach_the_house() -> void:
	var main := await _begin(4, 20.0)
	var home := Home.find(main)
	main.horde.plan(4)
	main.horde.announce()
	main.horde.begin()
	var seen: Array[String] = []
	var spawn := main.population.spawn
	main.population.spawn = func(at: Vector2, config: ZombieConfig) -> Zombie:
		if main.population.is_in_view(at, main.population.config.keep_away_m - Horde.APART_M):
			seen.append(str(at))
		return spawn.call(at, config)
	var came := 0
	var nearest := INF
	for _i in 130:
		if nearest < 9.0 and came == main.horde.number:
			break
		await seconds(1.0)
		var members := main.horde.get_members()
		came = maxi(came, members.size())
		for zombie in members:
			nearest = minf(nearest, Iso.distance(zombie.global_position, home.get_centre()))
	check(came == main.horde.number, "%d of %d came in" % [came, main.horde.number])
	check(seen.is_empty(), "nobody out of thin air")
	check(nearest < 9.0, "they get to the house: %.1f m" % nearest)


func test_it_ends_and_the_rest_stays_in_the_settlement() -> void:
	var main := await _begin(4, 20.0)
	var over: Array = []
	main.horde.passed.connect(func(fallen: int, number: int) -> void: over.append_array([fallen, number]))
	main.horde.plan(4)
	main.horde.announce()
	main.horde.begin()
	for _i in 60:
		if main.horde._to_come == 0:
			break
		await seconds(1.0)
	var members := main.horde.get_members()
	members[0].receive_hit(100000.0, Vector2.ZERO, 0.1, null)
	members[1].receive_hit(100000.0, Vector2.ZERO, 0.1, null)
	await get_tree().physics_frame
	main.horde._keep_at_it()
	check(main.horde.phase == Horde.Phase.HERE, "they stay for hours")
	main.clock.minutes += main.horde.stay_hours * 60.0
	main.horde._keep_at_it()
	check(over == [2, main.horde.number], "it is over: %s" % [over])
	check(main.population.count() == main.horde.number - 2, "the others are still around")
	check(main.horde.day >= 4 + main.horde.days_min and main.horde.day <= 4 + main.horde.days_max, "the next one comes on day %d" % main.horde.day)
	check(main.story.get_count(&"hordes") == 1, "the story remembers it")
	for zombie in main.population._get_zombies():
		check(Iso.distance(zombie.home, Home.find(main).get_centre()) > 12.0 or zombie.state_id in Zombie.HUNTING, "they move away from the house")


func test_when_all_have_fallen_it_is_over_at_once() -> void:
	var main := await _begin(4, 20.0)
	main.horde.plan(4)
	main.horde.announce()
	main.horde.number = 3
	main.horde.begin()
	for _i in 30:
		await seconds(1.0)
		for zombie in main.horde.get_members():
			zombie.receive_hit(100000.0, Vector2.ZERO, 0.1, null)
	main.horde._keep_at_it()
	check(main.horde.phase == Horde.Phase.QUIET, "nobody is left to wait for")


func test_it_wakes_him() -> void:
	var main := await _begin(4, 20.0)
	main.player.rest.set_value(20.0)
	main.horde.plan(4)
	main.horde.announce()
	var bed: RestSpot = null
	for spot: RestSpot in Home.find(main).building.find_children("*", "RestSpot", true, false):
		if spot.is_bed():
			bed = spot
	put(main.player, bed.global_position)
	main.player.sleep.mode = SleepComponent.Mode.WAIT       # as if he lay there
	var why: Array[String] = []
	main.player.sleep.ended.connect(func(reason: String) -> void: why.append(reason))
	main.horde.begin()
	check(why == ["WOKE_HORDE"], "it wakes him: %s" % [why])


func test_a_full_settlement_gets_no_fuller() -> void:
	SandboxSettings.active.zombie_maximum = 6
	var main := await _begin(4, 20.0)
	for i in 6:
		main.spawn_zombie(main.district.get_spawn_points()[i].position, main.district.get_spawn_points()[i].config)
	main.horde.plan(4)
	main.horde.announce()
	main.horde.begin()
	for _i in 20:
		await seconds(1.0)
	check(main.population.count() == 6, "%d, no more than allowed" % main.population.count())
	check(main.horde.get_members().size() >= 3, "those who are there come along: %d" % main.horde.get_members().size())


func test_it_is_saved_in_the_middle_of_the_night() -> void:
	var main := await _begin(4, 20.0)
	main.horde.plan(4)
	main.horde.announce()
	main.horde.begin()
	await seconds(4.0)
	var before := main.horde.save_state()
	var members := main.horde.get_members().size()
	check(members > 0, "some have come")
	check(main.save_game() and main.load_game(), "saved and loaded")
	main.horde.is_paused = true
	var after := main.horde.save_state()
	for key: String in ["phase", "day", "hour", "number", "side", "to_come", "ends_at"]:
		check(str(after[key]) == str(before[key]), "%s: %s, %s" % [key, before[key], after[key]])
	check(main.horde.get_members().size() == members, "the same %d belong to it" % members)


func test_it_can_be_switched_off_and_old_games_are_not_surprised() -> void:
	SandboxSettings.active.hordes = 0.0
	var main := await _begin(9, 12.0)
	main.horde._on_ticked()
	check(main.horde.day == 0, "nothing is planned")
	SandboxSettings.active.hordes = 1.0
	main.horde.load_state({})                    # a save from before 0.7.5, on its ninth day
	main.horde._on_ticked()
	check(main.horde.phase == Horde.Phase.QUIET and main.horde.day == 10, "not on the day on which one comes back: day %d" % main.horde.day)


## Somebody who never came has not fallen either.
func test_nobody_falls_who_was_not_there() -> void:
	var main := await _begin(4, 20.0)
	var over: Array = []
	main.horde.passed.connect(func(fallen: int, number: int) -> void: over.append_array([fallen, number]))
	main.horde.plan(4)
	main.horde.announce()
	main.horde.number = 5
	main.horde.begin()
	var spawn := main.population.spawn
	main.population.spawn = Callable()             # no way in for a while
	for _i in 3:
		main.horde._send_in()
	check(main.horde.get_members().is_empty(), "nobody comes")
	main.population.spawn = spawn
	main.horde._send_in()
	check(main.horde.get_members().size() == 1, "then the first")
	main.clock.minutes += main.horde.stay_hours * 60.0
	main.horde._keep_at_it()
	check(over == [0, 5], "none of them has fallen: %s" % [over])
