extends TestSuite
## Nomin: what she needs, what she does, what frightens her, and what her brother can do.

const WINDOWS: Array[Vector2i] = [Vector2i(1280, 720), Vector2i(1024, 768), Vector2i(2400, 1080)]


func before_each() -> void:
	SandboxSettings.active = SandboxSettings.new()


func after_each() -> void:
	SandboxSettings.active = SandboxSettings.new()
	TranslationServer.set_locale("en")
	await super()


# --- what she needs --------------------------------------------------------------------------------

func test_needs_follow_real_time_and_the_clock() -> void:
	var needs := _needs()
	for _i in 2 * 60 * 6:
		needs.advance(0.5, 0.4)                      # six hours in an hour-long day: 15 minutes
	check_near(needs.satiety, 100.0 - 100.0 * 15.0 / needs.satiety_minutes, 0.5, "hunger goes by real minutes")
	check_near(needs.energy, 100.0 - 100.0 * 6.0 / needs.hours_awake, 0.5, "sleep by the hours of the day")
	needs.is_asleep = true
	for _i in 2 * 60 * 6:
		needs.advance(0.5, 0.4)
	check(needs.energy == 100.0, "a night makes up for it")
	var before := needs.satiety
	needs.rate = 0.0
	needs.advance(60.0, 0.4)
	check(needs.satiety == before, "hunger can be switched off like his")
	needs.is_paused = true
	needs.scare(50.0)
	needs.hurt(50.0)
	needs.advance(600.0, 0.4)
	check(needs.satiety == before and needs.fear < 20.0 and needs.health == 100.0, "and everything can stand still")


func test_a_cold_house_makes_her_ill() -> void:
	var needs := _needs()
	needs.air = 16.0
	needs.warmth = 50.0
	_pass_minutes(needs, 4.0)
	check(needs.warmth > 75.0, "a warm room warms her: %.0f" % needs.warmth)
	needs.air = -5.0
	_pass_minutes(needs, 20.0)
	check(needs.warmth < 5.0 and needs.illness > 10.0, "in the cold she falls ill: %.0f, %.0f" % [needs.warmth, needs.illness])
	check(needs.get_level(&"cold") == Condition.Level.DANGER, "one can see it")
	check(needs.health > 40.0, "but there is time to do something: %.0f" % needs.health)
	var ill := needs.illness
	needs.air = 16.0
	needs.satiety = 80.0
	_pass_minutes(needs, 15.0)
	check(needs.illness < ill and needs.warmth > 90.0, "warmth and food cure her")
	needs.air = 0.0
	needs.warmth = 80.0
	_pass_minutes(needs, 5.0)
	var awake := needs.warmth
	needs.warmth = 80.0
	needs.is_asleep = true
	_pass_minutes(needs, 5.0)
	check(needs.warmth > awake + 10.0, "blankets help: %.0f, %.0f" % [awake, needs.warmth])


func test_neglect_kills_slowly_and_once() -> void:
	var needs := _needs()
	var deaths: Array[int] = [0]
	needs.died.connect(func() -> void: deaths[0] += 1)
	needs.satiety = 0.0
	_pass_minutes(needs, 8.0)
	check(needs.health > 50.0 and deaths[0] == 0, "eight minutes without any food: %.0f" % needs.health)
	_pass_minutes(needs, 30.0)
	check(needs.health == 0.0 and deaths[0] == 1, "nobody survives that forever")


func test_joy_depends_on_everything_else() -> void:
	var middle := func(change: Callable) -> float:
		var needs := _needs()
		needs.air = 16.0
		change.call(needs)
		for _i in 2 * 60 * 40:
			var kept := [needs.satiety, needs.fear, needs.hours_alone]
			needs.advance(0.5, 0.4)
			needs.satiety = kept[0]
			needs.energy = 80.0
			needs.fear = kept[1]
			needs.hours_alone = kept[2]
		return needs.joy
	var well: float = middle.call(func(_needs: SisterNeeds) -> void: pass)
	var hungry: float = middle.call(func(needs: SisterNeeds) -> void: needs.satiety = 10.0)
	var alone: float = middle.call(func(needs: SisterNeeds) -> void: needs.hours_alone = 8.0)
	var trusting: float = middle.call(func(needs: SisterNeeds) -> void: needs.bond = 90.0)
	check(well > 40.0 and hungry < well - 8.0 and alone < well - 8.0 and trusting > well + 3.0, "well %.0f, hungry %.0f, alone %.0f, trusting %.0f" % [well, hungry, alone, trusting])


## Being left alone all day was rewarded until 0.7.7: the longer he was gone, the happier the welcome.
func test_a_long_day_alone_is_not_made_up_for_by_coming_back() -> void:
	var after := func(hours: float) -> Array[float]:
		var needs := _needs()
		needs.joy = 50.0
		needs.bond = 30.0
		needs.fear = 50.0
		needs.welcome(hours)
		check(needs.fear < 50.0, "it is always good that he is back")
		return [needs.joy, needs.bond]
	var short: Array[float] = after.call(1.0)
	var middle: Array[float] = after.call(4.0)
	var long: Array[float] = after.call(7.0)
	var whole_day: Array[float] = after.call(11.0)
	check(short[0] > 50.0 and middle[0] > short[0], "an outing: %.0f, %.0f" % [short[0], middle[0]])
	check(long[0] < middle[0] and long[1] < middle[1], "too long: %.0f, %.1f" % [long[0], long[1]])
	check(whole_day[0] < 50.0 and whole_day[1] < 30.0, "a whole day: %.0f, %.1f" % whole_day)
	var needs := _needs()
	check(needs.get_zest() == 1.0, "with him everything is fun")
	needs.hours_alone = 2.0
	check(needs.get_zest() == 1.0, "for a while also alone")
	needs.hours_alone = 9.0
	check(needs.get_zest() < 0.3, "but not all day")


func test_troubles_are_named_worst_first() -> void:
	var needs := _needs()
	check(needs.get_troubles().is_empty(), "all is well: %s" % [needs.get_troubles()])
	var told: Array[StringName] = []
	needs.trouble_changed.connect(func(trouble: StringName, _level: Condition.Level) -> void: told.append(trouble))
	needs.satiety = 30.0
	needs.fear = 90.0
	needs.refresh()
	needs.refresh()
	check(needs.get_troubles() == ([&"afraid", &"hungry"] as Array[StringName]), "fear is worse than hunger here: %s" % [needs.get_troubles()])
	check(told == ([&"hungry", &"afraid"] as Array[StringName]), "every change is told once: %s" % [told])


# --- what she does ---------------------------------------------------------------------------------

func test_she_is_at_home_when_the_story_begins() -> void:
	var main := await start_story()
	check(main.sister != null and main.sister.home.is_inside(main.sister.global_position), "she is in the house")
	check(main.sister.home.is_inside(main.player.global_position), "and so is he")
	check(main.story.chapter == 1 and not get_tree().paused, "the story has begun")
	check(main.sister.home.get_stove().is_burning and main.sister.home.get_temperature() > 13.0, "it is warm")
	await seconds(4.0)
	check(main.sister.mind.activity != null, "she is doing something")


func test_everything_she_does_can_be_done() -> void:
	var main := await start_story()
	var sister := main.sister
	sister.needs.is_paused = true                    # nothing more urgent comes up
	for id in SisterActivity.get_all():
		var activity := SisterActivity.find(id)
		check(sister.animator.has_action(activity.pose), "%s: no pictures for %s" % [id, activity.pose])
		for spot in activity.spots:
			check(spot == &"him" or not ActivitySpot.find_all(sister.home.building, spot).is_empty(), "%s: there is no %s in the house" % [id, spot])
		sister.mind.begin(id, 60.0)
		var took := await wait_for(func() -> bool: return sister.mind.phase == SisterMind.Phase.DO, 14.0)
		check(took >= 0.0, "%s: she does not get there" % id)
		await seconds(Sister.SEAT_SECONDS + 0.1)
		check(sister.get_pose() == activity.pose, "%s: %s" % [id, sister.get_pose()])
		check(Iso.distance(sister.global_position, sister.mind.spot.global_position) < 0.05, "%s: beside its place" % id)
		check(sister.home.is_inside(sister.global_position), "%s: outside" % id)
	var wrong := sister.home.get_outer_doors().filter(func(door: Door) -> bool: return door.is_open)
	check(wrong.is_empty(), "she left the front door shut")


func test_no_two_days_are_alike() -> void:
	var main := await start_story()
	var mind := main.sister.mind
	mind.rng.seed = 5
	main.clock.minutes = 14.0 * 60.0
	var counts := {}
	var repeats := 0
	var last := &""
	for _i in 300:
		var id := mind.choose()
		counts[id] = counts.get(id, 0) + 1
		repeats += int(id == last)
		last = id
		mind.call(&"_begin_at", id, 30.0, null)
		mind.phase = SisterMind.Phase.DO
		for _t in 60:
			mind.call(&"_on_ticked")
	check(counts.size() >= 8, "she does many things in an afternoon: %s" % counts)
	check(counts.values().max() < 100, "none of them all the time: %s" % counts)
	check(repeats < 12, "rarely the same twice in a row: %d" % repeats)
	check(not counts.has(&"sleep") and not counts.has(&"wait"), "nothing that does not fit")


func test_she_eats_when_she_is_hungry() -> void:
	var main := await start_story()
	var sister := main.sister
	var stores := sister.home.get_stores()
	for grid in stores.grids:
		grid.restore([])
	sister.needs.satiety = 30.0
	await seconds(1.5)
	check(sister.mind.activity == null or sister.mind.activity.id != &"eat", "there is nothing to eat")
	stores.put(ItemDatabase.make(&"boortsog", 2))
	stores.put(ItemDatabase.make(&"raw_hare"))
	await _until_doing(sister, &"eat")
	check(stores.count(&"boortsog") == 2, "the food is still there")
	await _pass(main, sister.mind.minutes_left + 1.0)
	check(stores.count(&"boortsog") == 1 and sister.needs.satiety > 40.0, "she took one: %.0f" % sister.needs.satiety)
	check(stores.count(&"raw_hare") == 1, "nobody eats raw meat")


func test_she_sleeps_at_night() -> void:
	var main := await start_story()
	main.story.is_paused = true                      # no nightmares
	var sister := main.sister
	main.clock.advance((22.0 - main.clock.hour) * 60.0)
	sister.needs.satiety = 90.0
	sister.needs.energy = 40.0
	sister.needs.warmth = 90.0
	await _until_doing(sister, &"sleep")
	check(sister.needs.is_asleep and sister.get_pose() == &"sleep", "in bed")
	sister.home.get_stove().add_fuel(600.0)
	sister.home.get_stove().ignite()                 # in a cold house she would stay in bed
	await _pass(main, 6.0 * 60.0)
	sister.needs.satiety = 90.0
	check(sister.needs.is_asleep and sister.needs.energy > 90.0, "still asleep at four, rested: %.0f" % sister.needs.energy)
	await _pass(main, 3.6 * 60.0)
	sister.needs.satiety = 90.0
	await wait_for(func() -> bool: return not sister.needs.is_asleep, 3.0)
	check(not sister.needs.is_asleep, "up again in the morning")


func test_fear_sends_her_into_hiding() -> void:
	var main := await start_story()
	var sister := main.sister
	sister.needs.scare(90.0)
	await _until_doing(sister, &"hide")
	check(sister.get_pose() == &"hide", "she hides")
	sister.mind.hold()
	check(sister.get_pose() == &"hide", "and does not come out for a word")
	SisterCare.new(sister, main.player).comfort()
	await seconds(SisterCare.COMFORT_SECONDS + 0.3)
	check(sister.needs.fear < 70.0 and sister.get_pose() == &"embrace" and sister.hold.is_complete(), "but into his arms: %.0f" % sister.needs.fear)


func test_what_frightens_her() -> void:
	var main := await start_story()
	var sister := main.sister
	var heard: Array[StringName] = []
	sister.senses.startled.connect(func(reason: StringName) -> void: heard.append(reason))
	var before := sister.needs.fear
	NoiseBus.emit_noise(sister.global_position + Iso.to_screen(Vector2(30, 0)), 15.0, null)
	NoiseBus.emit_noise(sister.global_position + Iso.to_screen(Vector2(2, 0)), 9.0, main.player)
	check(heard.is_empty() and sister.needs.fear == before, "not what is far away, and not her brother")
	NoiseBus.emit_noise(sister.global_position + Iso.to_screen(Vector2(8, 0)), 15.0, null)
	check(heard == ([&"scared_noise"] as Array[StringName]) and sister.needs.fear > before + 15.0, "a pane that breaks next door")
	var quiet := sister.senses.get_unease()
	main.spawn_zombie(sister.home.get_front_door().get_centre() + Iso.to_screen(Vector2(4, 0)), load("res://entities/zombie/walker.tres"))
	sister.senses.look_around(0.5)
	check(sister.senses.get_unease() > quiet + 10.0, "somebody outside")
	quiet = sister.senses.get_unease()
	sister.gifts.append(&"rag_doll")
	check(sister.senses.get_unease() < quiet - 5.0, "a doll helps")


func test_they_are_only_dangerous_when_they_are_inside() -> void:
	var main := await start_story()
	var sister := main.sister
	put(main.player, Vector2(10.0, 12.6))
	sister.mind.begin(&"read")
	var zombie := main.spawn_zombie(sister.home.get_centre(), load("res://entities/zombie/walker.tres"))
	zombie.set_physics_process(false)
	sister.senses.look_around(0.5)
	check(sister.senses.has_intruder and sister.needs.fear > 60.0, "she sees it")
	await _until_doing(sister, &"hide")
	check(sister.mind.activity != null and sister.mind.activity.id == &"hide", "and hides")
	check(sister.needs.health == 100.0, "nobody has touched her")
	zombie.global_position = sister.global_position + Iso.to_screen(Vector2(0.8, 0))
	sister.senses.look_around(1.0)
	check(sister.needs.health < 100.0, "right beside her she gets hurt")
	check(zombie.get(&"target") != sister, "but nobody hunts her")


# --- the two of them -----------------------------------------------------------------------------

func test_talking_to_her() -> void:
	var main := await start_story()
	var sister := main.sister
	sister.mind.begin(&"read", 60.0)
	await _until_doing(sister, &"read")
	await _face(main, sister)
	check(main.player.interactor.focus == sister.interactable, "he looks at her")
	await tap_key(KEY_E)
	await seconds(0.3)
	check(main.sister_panel.is_open() and sister.mind.phase == SisterMind.Phase.HELD, "she listens")
	check(sister.get_pose() == &"sit", "and stays seated: %s" % sister.get_pose())
	main.sister_panel.press("talk")
	check(main.talk_panel.is_open() and not main.sister_panel.is_open(), "one panel at a time")
	check(sister.moments.get(&"talk") == 1, "it counts")
	for _i in 12:
		if main.talk_panel.is_open():
			if (main.talk_panel.get_node(^"%Next") as Button).visible:
				await tap_key(KEY_E)
			else:
				await tap_key(KEY_1)
	check(not main.talk_panel.is_open() and not main.sister_panel.is_open(), "it comes to an end")
	await seconds(0.2)
	check(sister.mind.phase != SisterMind.Phase.HELD, "she goes on")
	check(sister.mind.activity != null and sister.mind.activity.id == &"read", "with what she was doing")


## While somebody spoke to her she stood where she was, whatever came through the door.
func test_danger_ends_a_talk() -> void:
	var main := await start_story()
	var sister := main.sister
	for is_talking: bool in [false, true]:
		sister.needs.fear = 20.0
		sister.mind.begin(&"sit", 60.0)
		await _until_doing(sister, &"sit")
		await _face(main, sister)
		main.sister_panel.open(sister)
		if is_talking:
			main.sister_panel.press("talk")
		var panel: WorldPanel = main.talk_panel if is_talking else main.sister_panel
		check(panel.is_open() and sister.mind.phase == SisterMind.Phase.HELD, "they talk")
		sister.senses.set("_until_startled", 0.0)
		sister.senses.has_intruder = false
		var intruder := main.spawn_zombie(sister.home.get_front_door().get_centre() + Iso.to_screen(Vector2(-1.2, 0)), load("res://entities/zombie/walker.tres"))
		intruder.set_physics_process(false)
		check(sister.home.is_inside(intruder.global_position), "it is in the house")
		sister.senses.look_around(0.5)
		check(not panel.is_open(), "nobody goes on talking")
		await _until_doing(sister, &"hide")
		check(sister.get_pose() == &"hide", "she hides")
		intruder.free()


func test_she_turns_to_him() -> void:
	var main := await start_story()
	var sister := main.sister
	sister.needs.is_paused = true
	sister.mind.call(&"_begin_at", &"wander", 60.0, ActivitySpot.find_all(sister.home.building, &"rug")[0])      # in the middle of the room
	await _until_doing(sister, &"wander")
	for side: Vector2 in [Vector2(1.0, 0.2), Vector2(-1.0, -0.3), Vector2(0.3, 1.0)]:
		main.player.global_position = sister.global_position + Iso.to_screen(side)
		main.player.reset_physics_interpolation()
		await seconds(SisterMind.THINK_SECONDS + 0.2)
		var towards := Facing.from_ground(Iso.direction(sister.global_position, main.player.global_position), sister.facing)
		check(sister.facing == towards and sister.animator.animation.ends_with("_" + Facing.SUFFIXES[towards]), "she looks at him: %s" % sister.animator.animation)
	var before := sister.facing
	main.player.global_position = sister.home.building.to_global(Iso.tile_to_screen(Vector2(6.4, 1.4)))
	check(Iso.distance(main.player.global_position, sister.global_position) > Sister.GLANCE_M and sister.home.is_inside(main.player.global_position), "he is in another room")
	await seconds(SisterMind.THINK_SECONDS + 0.2)
	check(sister.facing == before, "not through half the house")
	sister.mind.call(&"_begin_at", &"look_out", 60.0, ActivitySpot.find_all(sister.home.building, &"window")[0])
	await _until_doing(sister, &"look_out")
	main.player.global_position = sister.global_position + Iso.to_screen(Vector2(-0.8, 0.8))
	await seconds(SisterMind.THINK_SECONDS + 0.2)
	check(sister.facing == sister.mind.spot.facing, "whoever looks out of the window goes on doing so")


func test_a_cold_stove_sends_her_under_the_blankets() -> void:
	var main := await start_story()
	var sister := main.sister
	var stove := sister.home.get_stove()
	main.clock.minutes = 14.0 * 60.0
	stove.load_state({fuel = 0.0})
	sister.needs.warmth = 40.0
	await _until_doing(sister, &"wrap_up")
	check(sister.get_pose() == &"sleep" and sister.needs.is_asleep, "she creeps into bed")
	sister.needs.air = 5.0
	sister.needs.advance(1.0, 0.4)
	check(sister.needs.warmth >= 40.0, "where it is warmer: %.1f" % sister.needs.warmth)
	stove.add_fuel(100.0)
	stove.ignite()
	await _until_doing(sister, &"warm_up")
	check(not sister.needs.is_asleep, "and gets up when there is a fire again")


func test_walking_away_ends_it() -> void:
	var main := await start_story()
	main.sister_panel.open(main.sister)
	put(main.player, main.sister.home.building.position / 32.0)
	main.player.global_position = main.sister.global_position + Iso.to_screen(Vector2(3.0, 0))
	await seconds(0.2)
	check(not main.sister_panel.is_open() and main.sister.mind.phase != SisterMind.Phase.HELD, "the panel closes and she is free")


func test_feeding_her() -> void:
	var main := await start_story()
	var sister := main.sister
	var care := SisterCare.new(sister, main.player)
	main.player.inventory.grid.add(ItemDatabase.make(&"hot_soup"))
	sister.needs.satiety = 40.0
	sister.needs.warmth = 60.0
	sister.needs.joy = 50.0
	var stock := Stores.around(main.player).count(&"hot_soup")
	check(care.give(ItemDatabase.get_item(&"hot_soup")), "she takes it")
	check(sister.needs.satiety > 64.0 and sister.needs.warmth > 75.0 and sister.needs.joy > 52.0, "food, warmth, joy: %.0f %.0f %.0f" % [sister.needs.satiety, sister.needs.warmth, sister.needs.joy])
	check(Stores.around(main.player).count(&"hot_soup") == stock - 1, "one less")
	check(main.story.get_count(&"fed") == 1 and sister.mind.activity.id == &"eat", "she sits down to eat")
	var before := sister.needs.satiety
	await _until_doing(sister, &"eat")
	await _pass(main, 12.0)
	check(sister.needs.satiety <= before, "but it only counts once")
	sister.needs.satiety = 97.0
	check(not care.give(ItemDatabase.get_item(&"hot_soup")), "she is full")


func test_presents_stay_with_her() -> void:
	var main := await start_story()
	var sister := main.sister
	var care := SisterCare.new(sister, main.player)
	main.player.inventory.grid.add(ItemDatabase.make(&"crayons"))
	main.player.inventory.grid.add(ItemDatabase.make(&"painkillers"))
	check(care.get_presents().any(func(stack: ItemStack) -> bool: return stack.item.id == &"crayons"), "crayons are for her")
	check(not care.get_presents().any(func(stack: ItemStack) -> bool: return stack.item.id == &"painkillers"), "medicine only if she is ill")
	var joy := sister.needs.joy
	var bond := sister.needs.bond
	care.give(ItemDatabase.get_item(&"crayons"))
	check(sister.needs.joy > joy + 8.0 and sister.needs.bond > bond, "she is happy")
	check(sister.gifts == ([&"crayons"] as Array[StringName]) and sister.mind.activity.id == &"draw", "and tries them out")
	check(sister.count_gifts(&"draw") == 1, "they make drawing more fun")
	sister.needs.illness = 60.0
	check(care.get_presents().any(func(stack: ItemStack) -> bool: return stack.item.id == &"painkillers"), "now she needs it")
	care.give(ItemDatabase.get_item(&"painkillers"))
	check(sister.needs.illness < 25.0, "it helps")


func test_comfort_counts_when_it_is_needed() -> void:
	var main := await start_story()
	var sister := main.sister
	var care := SisterCare.new(sister, main.player)
	sister.needs.fear = 60.0
	var bond := sister.needs.bond
	check(care.comfort(), "he can")
	await seconds(SisterCare.COMFORT_SECONDS + 0.2)
	check(sister.needs.fear < 32.0, "she calms down: %.0f" % sister.needs.fear)
	var first := sister.needs.bond - bond
	bond = sister.needs.bond
	main.talk_panel.close()
	care.comfort()
	await seconds(SisterCare.COMFORT_SECONDS + 0.2)
	check(sister.needs.bond - bond < first * 0.3, "again and again means less")


func test_a_story_to_the_end() -> void:
	var main := await start_story()
	var sister := main.sister
	main.sister_panel.open(sister)
	main.sister_panel.press("together")
	main.sister_panel.press("story")
	check(main.talk_panel.is_open() and main.talk_panel.line.topic == &"tale", "he tells one")
	var joy := sister.needs.joy
	main.talk_panel.close()
	check(not sister.moments.has(&"story"), "half a story is none")
	SisterCare.new(sister, main.player).read_story()
	sister.needs.energy = 25.0
	for _i in 12:
		main.talk_panel.go_on()
	check(sister.moments.get(&"story") == 1 and sister.needs.joy > joy + 8.0, "a whole one is")
	check(sister.mind.activity != null and sister.mind.activity.id == &"sleep", "she is tired: off to bed")


func test_asking_her_to_do_something() -> void:
	var main := await start_story()
	var sister := main.sister
	main.sister_panel.open(sister)
	main.sister_panel.press("ask")
	check("ask_draw" in main.sister_panel.get_entry_ids() and "ask_sweep" in main.sister_panel.get_entry_ids() and "ask_hide" not in main.sister_panel.get_entry_ids(), "small, safe things: %s" % [main.sister_panel.get_entry_ids()])
	main.sister_panel.press("ask_draw")
	check(sister.mind.activity.id == &"draw", "she goes")
	var drawings := sister.home.drawings
	await _until_doing(sister, &"draw")
	await _pass(main, sister.mind.minutes_left + 1.0)
	check(sister.home.drawings == drawings + 1, "and hangs the picture up")
	sister.needs.satiety = 10.0
	check(not SisterCare.new(sister, main.player).ask(&"sweep"), "a hungry child sweeps no floors")


func test_time_together() -> void:
	var main := await start_story()
	var sister := main.sister
	sister.needs.fear = 40.0
	var joy := sister.needs.joy
	SisterCare.new(sister, main.player).sit_together()
	check(main.player.task.is_busy(), "he sits with her")
	await seconds(SisterCare.TOGETHER_SECONDS + 0.2)
	check(sister.needs.fear < 25.0 and sister.needs.joy > joy + 5.0, "it does her good: %.0f, %.0f" % [sister.needs.fear, sister.needs.joy])


func test_leaving_and_coming_back() -> void:
	var main := await start_story()
	var sister := main.sister
	var said: Array[String] = []
	main.story.remarked.connect(func(who: StringName, key: String) -> void:
		if who == &"her":
			said.append(key))
	put(main.player, Vector2(10.0, 12.6))
	await seconds(0.7)
	check(not sister.senses.is_with_brother and said.filter(func(key: String) -> bool: return key.begins_with("HER_LEFT")).size() == 1, "she says goodbye: %s" % [said])
	await _pass(main, 3.0 * 60.0)
	check_near(sister.needs.hours_alone, 3.0, 0.1, "she counts the hours")
	check(sister.senses.get_unease() > 20.0, "being alone is not nice")
	var joy := sister.needs.joy
	main.player.global_position = sister.home.get_centre()
	await seconds(0.7)
	check(sister.needs.hours_alone == 0.0 and sister.needs.joy > joy + 5.0, "she is happy that he is back")
	check(sister.mind.activity != null and sister.mind.activity.id in [&"greet", &"eat"], "and comes to him: %s" % sister.mind.activity.id)


## It is never nothing to leave her: he says what is not in order at home, or why it is hard anyway.
func test_he_does_not_leave_lightly() -> void:
	var main := await start_story()
	var said: Array[String] = []
	main.story.remarked.connect(func(who: StringName, key: String) -> void:
		if who == &"him" and key.begins_with("HIM_LEAVING"):
			said.append(key))
	main.clock.minutes = 34.0 * 60.0
	for grid in main.sister.home.get_stores().grids:
		grid.load_array([])
	put(main.player, Vector2(10.0, 12.6))
	await seconds(1.0)
	check(said.is_empty(), "not in the same breath as she says goodbye: %s" % [said])
	await seconds(4.5)
	check(said.size() == 1, "on the way he thinks of her: %s" % [said])
	check(said[0] in ["HIM_LEAVING_1", "HIM_LEAVING_2"], "of what matters most: %s" % [said])
	said.clear()
	main.player.global_position = main.sister.home.get_centre()
	await seconds(0.7)
	put(main.player, Vector2(10.0, 12.6))
	await seconds(1.0)
	main.player.global_position = main.sister.home.get_centre()
	await seconds(5.0)
	check(said.is_empty(), "not if he turns back at once: %s" % [said])


func test_what_he_knows_when_he_is_away() -> void:
	var main := await start_story()
	var sister := main.sister
	check(SisterReport.get_alert(sister) == null, "all is well")
	sister.needs.satiety = 20.0
	check(SisterReport.get_alert(sister).text == "Nomin is hungry", "he sees it")
	put(main.player, Vector2(10.0, 12.6))
	sister.senses.look_around(0.5)
	check(SisterReport.get_alert(sister) == null, "he cannot see it from here")
	sister.needs.hours_alone = 6.0
	sister.home.get_stove().fuel_minutes = 1000.0
	check(SisterReport.get_alert(sister).text == "Nomin has been alone for 6 h", "but he knows how long he has been gone")
	sister.home.get_stove().fuel_minutes = 0.0
	sister.home.get_stove().load_state({fuel = 0.0, burning = false})
	check(SisterReport.get_alert(sister).text == "The stove at home must be out", "and how much wood there was")
	sister.needs.health = 20.0
	check(SisterReport.get_alert(sister).level == Condition.Level.DANGER, "when it is bad, he feels it")
	await seconds(1.2)
	var alerts := main.hud.find_child("Alerts", true, false) as Control
	check(alerts.find_children("*", "Label", true, false).any(func(label: Label) -> bool: return label.is_visible_in_tree() and label.text == "A bad feeling about home"), "it is on the HUD")


func test_without_her_there_is_no_game() -> void:
	var main := await start_story()
	main.save_game()
	var sister := main.sister
	sister.needs.hurt(1000.0)
	await seconds(0.2)
	check(main.card.visible and get_tree().paused, "a last page")
	check(not main.save_game(), "nothing is saved any more")
	main.card.close()
	await seconds(0.2)
	check(main.menu.visible, "then the menu")
	main.restart()
	await seconds(0.2)
	check(main.sister.needs.health == 100.0 and not get_tree().paused and main.save_game(), "back to the last save")


# --- saving and showing ----------------------------------------------------------------------------

func test_she_is_saved() -> void:
	var main := await start_story()
	var sister := main.sister
	sister.needs.is_paused = true
	sister.mind.begin(&"draw", 50.0)
	await _until_doing(sister, &"draw")
	await seconds(0.5)
	sister.needs.satiety = 33.0
	sister.needs.illness = 21.0
	sister.needs.bond = 77.0
	sister.gifts.append(&"toy_horse")
	sister.remember_moment(&"story")
	var before := sister.save_state()
	var at := sister.global_position
	check(main.save_game() and main.load_game(), "saved and loaded")
	sister = main.sister
	check(JSON.stringify(sister.save_state()) == JSON.stringify(before), "the same: %s\n%s" % [sister.save_state(), before])
	check(Iso.distance(sister.global_position, at) < 0.05 and sister.get_pose() == &"draw", "where she was, doing what she did")
	sister.load_state({needs = {satiety = -5.0, fear = 900.0}, mind = {activity = "fly"}, gifts = ["dragon"], position = []})
	check(sister.needs.satiety >= 0.0 and sister.needs.fear <= 100.0, "nonsense does no harm")


func test_everything_about_her_has_words() -> void:
	for locale: String in ["en", "mn"]:
		TranslationServer.set_locale(locale)
		for id in SisterActivity.get_all():
			_check_text(SisterActivity.find(id).get_name_key())
			if SisterActivity.find(id).can_be_asked:
				_check_text("ASK_" + String(id).to_upper())
		for trouble: String in ["HUNGRY", "COLD", "WEAK", "ILL", "AFRAID", "TIRED", "SAD"]:
			for key: String in ["HER_STATE_" + trouble, "HER_STATE_%s_BAD" % trouble, "HER_ALERT_" + trouble]:
				_check_text(key)
		for item: ItemDefinition in ItemDatabase.get_all().values():
			var gift := item.find(GiftProperties) as GiftProperties
			if gift != null:
				_check_text("HER_GIFT_" + String(gift.activity).to_upper())


func test_the_panel_fits_every_screen() -> void:
	var main := await start_story()
	for id: StringName in [&"crayons", &"canned_beef", &"hot_soup", &"toy_horse", &"story_book"]:
		main.player.inventory.grid.add(ItemDatabase.make(id))
	await _face(main, main.sister)
	main.sister.needs.satiety = 10.0
	main.sister.needs.warmth = 10.0
	main.sister.needs.illness = 80.0
	main.player.inventory.grid.restore([])           # the bag is small
	main.player.inventory.grid.add(ItemDatabase.make(&"axe"))
	check(main.player.inventory.equip(main.player.inventory.grid.stacks.back()), "an axe in the hand")
	await seconds(0.4)                               # the alerts look again
	for locale: String in ["en", "mn"]:
		TranslationServer.set_locale(locale)
		for touch_mode: bool in [false, true]:
			main.set_touch_mode(touch_mode)
			for window in WINDOWS:
				get_window().size = window
				for page: String in ["", "give", "ask"]:
					main.sister_panel.close()
					main.sister_panel.open(main.sister)
					main.notices.show_toast("Something happened")
					if not page.is_empty():
						main.sister_panel.press(page)
					for _i in 3:
						await get_tree().process_frame
					var panel := main.sister_panel.get_node(^"Safe/Panel") as Control
					var screen := (main.sister_panel.get_node(^"Safe") as Control).get_global_rect()
					check(main.sister_panel.is_open() and screen.encloses(panel.get_global_rect()), "%s %s %s '%s': %s in %s" % [locale, touch_mode, window, page, panel.get_global_rect(), screen])
					main.hud.refresh()
					for block: Control in [main.hud.get_node(^"%Alerts"), main.hud.get_node(^"%Weapon")]:
						check(block.visible and (block.modulate.a > 0.0) != block.get_global_rect().intersects(panel.get_global_rect()), "%s %s %s '%s': no half words behind it: %s" % [locale, touch_mode, window, page, block.name])
					check(main.notices.get_area().has_area() and not main.notices.get_area().intersects(panel.get_global_rect()), "%s %s %s '%s': no message over it: %s, %s" % [locale, touch_mode, window, page, main.notices.get_area(), panel.get_global_rect()])
	main.sister_panel.close()


# --- helpers -----------------------------------------------------------------------------------------

func _needs() -> SisterNeeds:
	var needs := SisterNeeds.new()
	needs.satiety = 100.0
	needs.energy = 100.0
	add_child(needs)
	return needs


## Real minutes, in a day of an hour.
func _pass_minutes(needs: SisterNeeds, minutes: float) -> void:
	for _i in ceili(minutes * 60.0 * 0.4 / 0.5):
		needs.advance(0.5, 0.4)


## Game minutes for the whole game, with a frame now and then.
func _pass(main: Main, minutes: float) -> void:
	var left := minutes
	while left > 0.0:
		main.clock.advance(minf(left, 5.0))
		left -= 5.0
		await get_tree().physics_frame


func _until_doing(sister: Sister, id: StringName) -> void:
	var took := await wait_for(func() -> bool: return sister.mind.phase == SisterMind.Phase.DO and sister.mind.activity != null and sister.mind.activity.id == id, 15.0)
	check(took >= 0.0, "she does not get to %s, but %s" % [id, sister.mind.activity.id if sister.mind.activity != null else &"nothing"])


## Puts him in front of her.
func _face(main: Main, sister: Sister) -> void:
	main.player.global_position = PathFollower.nearest_walkable(main.player, sister.global_position + Iso.to_screen(Vector2(0.7, 0.7)))
	main.player.reset_physics_interpolation()
	await seconds(0.1)
	main.player.interactor.look = Iso.direction(main.player.global_position, sister.global_position)
	main.player.interactor.refresh()


func _check_text(key: String) -> void:
	check(tr(key) != key and not tr(key).is_empty(), "%s has no text in %s" % [key, TranslationServer.get_locale()])


## What he gave her is in her stomach already, whatever happens while she still sits there.
func test_she_does_not_eat_twice() -> void:
	for is_loaded: bool in [false, true]:
		var main := await start_story()
		var sister := main.sister
		var stores := sister.home.get_stores()
		stores.grids[0].add(ItemDatabase.make(&"canned_beef", 2))
		main.player.inventory.grid.add(ItemDatabase.make(&"hot_soup"))
		sister.needs.satiety = 40.0
		SisterCare.new(sister, main.player).give(ItemDatabase.get_item(&"hot_soup"))
		await _until_doing(sister, &"eat")
		if is_loaded:
			check(main.save_game() and main.load_game(), "saved and loaded")
			sister = main.sister
			stores = sister.home.get_stores()
		else:
			sister.mind.hold()
			sister.mind.release()
		var ate: Array[StringName] = []
		sister.ate.connect(func(item: ItemDefinition, _is_from_him: bool) -> void: ate.append(item.id))
		await _until_doing(sister, &"eat")
		check(sister.mind.activity.id == &"eat", "she goes on with it")
		await _pass(main, 12.0)
		check(ate.is_empty(), "%s: nothing out of the cupboard: %s" % ["loaded" if is_loaded else "spoken to", ate])
		main.queue_free()
		await get_tree().process_frame


## Loading a game in which he is out is not the same as leaving her.
func test_loading_away_from_home_is_no_goodbye() -> void:
	var main := await start_story()
	put(main.player, Vector2(10.0, 12.6))
	await seconds(6.0)
	main.sister.mind.begin(&"sit", 50.0)
	check(main.save_game() and main.load_game(), "saved and loaded")
	var left: Array[bool] = []
	main.sister.senses.brother_left.connect(func() -> void: left.append(true))
	check(not main.sister.senses.is_with_brother, "she knows that he is out")
	await seconds(1.5)
	check(left.is_empty() and (main.sister.mind.activity == null or main.sister.mind.activity.id != &"goodbye"), "nobody says goodbye again")
