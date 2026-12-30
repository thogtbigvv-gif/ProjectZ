extends TestSuite
## The two of them: that she can be seen to be cold or sad, that a hug is one, that she comes
## to him, runs to him, waves after him and keeps watch for him.

## Tiles of the house: between the stove and the table, and through the door at the other end.
const ROOM := Vector2(4.0, 4.5)
const KITCHEN := Vector2(4.6, 1.8)
const WALKER := "res://entities/zombie/walker.tres"


func before_each() -> void:
	SandboxSettings.active = SandboxSettings.new()


func after_each() -> void:
	SandboxSettings.active = SandboxSettings.new()
	TranslationServer.set_locale("en")
	await super()


# --- what one sees -----------------------------------------------------------------------------------

func test_one_can_see_how_she_is() -> void:
	var main := await start_story()
	var sister := main.sister
	sister.needs.is_paused = true
	sister.mind.begin(&"wander", 60.0)
	await _until_doing(sister, &"wander")
	check(sister.bearing == &"" and sister.animator.action == &"idle", "she is well: %s" % sister.animator.action)
	sister.needs.is_paused = false
	sister.mind.set_physics_process(false)       # she stays where she is
	sister.needs.air = 2.0
	sister.update_bearing()
	check(sister.bearing == &"cold" and sister.animator.action == &"idle_cold", "in a cold room she takes the blanket: %s" % sister.animator.action)
	sister.needs.air = 7.0
	sister.update_bearing()
	check(sister.bearing == &"cold", "and does not put it away for one degree")
	sister.needs.air = 12.0
	sister.update_bearing()
	check(sister.bearing == &"" and sister.animator.action == &"idle", "until it is warm")
	sister.needs.joy = 5.0
	sister.needs.refresh()
	check(sister.bearing == &"low" and sister.animator.action == &"idle_low", "a sad child hangs its head: %s, %s" % [sister.bearing, sister.animator.action])
	for action: StringName in [&"idle", &"walk", &"sit"]:
		for bearing: StringName in [&"cold", &"low"]:
			check(sister.animator.has_action(StringName("%s_%s" % [action, bearing])), "%s, %s" % [action, bearing])


func test_whoever_is_cold_or_sad_goes_slowly() -> void:
	var main := await start_story()
	var sister := main.sister
	var speeds: Array[float] = []
	for bearing: StringName in [&"", &"low"]:
		sister.needs.is_paused = false
		sister.needs.joy = 60.0 if bearing.is_empty() else 5.0
		sister.needs.refresh()
		sister.global_position = _in_the_house(sister, Vector2(0.9, 5.2))
		sister.reset_physics_interpolation()
		sister.mind.begin(&"help", 60.0)
		await seconds(1.2)
		check(sister.bearing == bearing, "'%s' is '%s'" % [sister.bearing, bearing])
		speeds.append(sister.ground_velocity.length())
	check(speeds[0] > 1.0 and speeds[1] < 0.75 and speeds[1] > 0.4, "%s m/s" % [speeds])


func test_gestures() -> void:
	var main := await start_story()
	var sister := main.sister
	sister.needs.is_paused = true
	sister.mind.set_physics_process(false)
	sister.stand()
	for gesture: StringName in [&"yawn", &"wave", &"jump"]:
		sister.make_gesture(gesture)
		check(sister.get_gesture() == gesture and sister.animator.action == gesture, "%s: %s" % [gesture, sister.animator.action])
		var took := await wait_for(func() -> bool: return sister.get_gesture().is_empty(), 4.0)
		check(took > 0.3, "%s ends: %.1f s" % [gesture, took])
		check(sister.animator.action == &"idle", "and then she stands there: %s" % sister.animator.action)
	sister.mind.begin(&"sleep")
	check(sister.get_gesture() == &"yawn", "before she goes to bed")
	sister.mind.set_physics_process(true)
	await _until_doing(sister, &"sleep")
	sister.make_gesture(&"wave")
	check(sister.get_gesture().is_empty(), "nobody waves while asleep")


# --- in his arms -------------------------------------------------------------------------------------

func test_a_hug_is_one() -> void:
	var main := await start_story()
	var sister := main.sister
	for pose: StringName in [&"embrace", &"nestle"]:
		await _put_together(main, ROOM, Vector2(1.4, 0.4))
		check(sister.hold.begin(pose), "%s: he has time" % pose)
		check(not sister.hold.is_complete(), "she has to come to him first")
		var took := await wait_for(sister.hold.is_complete, 5.0)
		check(took >= 0.0, "%s: they hold each other" % pose)
		await seconds(0.2)
		var offset: Vector2 = sister.animator.sprite_frames.get_meta(&"from_him")[pose][main.player.facing]
		check(sister.global_position.distance_to(main.player.global_position + offset) < 0.01, "%s: to the pixel: %s" % [pose, sister.global_position - main.player.global_position - offset])
		check(main.player.animator.action == pose and sister.animator.action == pose and sister.get_pose() == pose, "%s: both: %s, %s" % [pose, main.player.animator.action, sister.animator.action])
		check(posmod(main.player.facing + int(sister.animator.sprite_frames.get_meta(&"turns")[pose]), Facing.COUNT) == sister.facing, "%s: she looks where she was drawn to" % pose)
		for _i in 40:
			await get_tree().create_timer(0.0).timeout          # when everything is ready to be drawn
			check(main.player.animator.frame == sister.animator.frame, "%s: they breathe together" % pose)
		check(main.player.interactor.focus == null, "%s: nothing else is offered" % pose)
		sister.hold.end()
		check(main.player.company.is_empty() and not sister.hold.is_active(), "%s: and it ends" % pose)
		await seconds(0.8)
		check(main.player.interactor.focus != null, "%s: now there is something to do again" % pose)


func test_walking_off_ends_a_hug() -> void:
	var main := await start_story()
	var sister := main.sister
	await _put_together(main, ROOM, Vector2(1.0, 0.4))
	sister.hold.begin(&"embrace")
	await wait_for(sister.hold.is_complete, 5.0)
	Input.action_press(&"move_down")
	await seconds(0.4)
	Input.action_release(&"move_down")
	check(not sister.hold.is_active() and main.player.company.is_empty(), "he gets up and she lets go")
	check(sister.animator.action != &"embrace", "her arms are down: %s" % sister.animator.action)
	await _put_together(main, ROOM, Vector2(1.0, 0.4))
	sister.hold.begin(&"nestle")
	await wait_for(sister.hold.is_complete, 5.0)
	main.player.receive_hit(1.0, null)
	await seconds(0.3)
	check(not sister.hold.is_active() and main.player.company.is_empty(), "a blow ends it")
	sister.mind.begin(&"sleep")
	await _until_doing(sister, &"sleep")
	check(not sister.hold.begin(&"embrace"), "nobody drags a sleeping child about")


func test_there_is_room_for_two() -> void:
	var main := await start_story()
	var sister := main.sister
	for tile: Vector2 in [ROOM, Vector2(1.7, 4.9), KITCHEN, Vector2(1.75, 1.95), Vector2(6.0, 4.6)]:
		await _put_together(main, tile, Vector2(0.6, 0.5))
		for pose: StringName in [&"embrace", &"nestle"]:
			var facing := sister.hold.find_facing(pose)
			var place: Vector2 = main.player.global_position + (sister.animator.sprite_frames.get_meta(&"from_him")[pose] as Array)[facing]
			check(Iso.distance(PathFollower.nearest_walkable(sister, place), place) < 0.35 and sister.home.is_inside(place), "%s at %s: she is not in the furniture" % [pose, tile])


# --- a life with him -----------------------------------------------------------------------------------

func test_she_keeps_him_company() -> void:
	var main := await start_story()
	var sister := main.sister
	sister.needs.is_paused = true
	put(main.player, _tile(sister, ROOM))
	await seconds(1.2)
	check(sister.company.is_here() and sister.company.stays_for > 0.4, "he is at home")
	sister.mind.begin(&"company", 60.0)
	await _until_doing(sister, &"company")
	var gap := Iso.distance(sister.global_position, main.player.global_position)
	check(gap > 0.5 and gap < 1.4, "beside him: %.2f m" % gap)
	check(sister.company.is_helping(), "and she can hand him things")
	check(SisterCompany.get_work_factor(main.player) < 1.0, "which is quicker")
	main.player.interactor.look = Iso.direction(main.player.global_position, sister.global_position)
	put(main.player, _tile(sister, KITCHEN))
	await seconds(SisterMind.THINK_SECONDS * 2.0 + 0.2)
	check(sister.mind.activity == null or sister.mind.activity.id != &"company", "she does not run after him through the house")
	check(is_equal_approx(SisterCompany.get_work_factor(main.player), 1.0), "alone it takes as long as ever")


func test_the_closer_they_are_the_more_often() -> void:
	var main := await start_story()
	var sister := main.sister
	put(main.player, _tile(sister, ROOM))
	await seconds(0.7)
	sister.company.stays_for = 60.0
	main.clock.minutes = 14.0 * 60.0
	sister.mind.rng.seed = 11
	var often: Array[int] = []
	for bond: float in [5.0, 100.0]:
		sister.needs.bond = bond
		var number := 0
		for _i in 400:
			number += int(sister.mind.choose() == &"company")
		often.append(number)
	check(often[0] > 4 and often[1] > often[0] * 1.8 and often[1] < 160, "of 400: %s" % [often])


func test_she_runs_to_him_when_he_comes_home() -> void:
	var main := await start_story()
	var sister := main.sister
	sister.needs.satiety = 95.0
	put(main.player, Vector2(10.0, 12.6))
	await seconds(0.7)
	await _pass(main, 60.0)
	var gestures: Array[StringName] = []
	var step := func() -> bool:
		if not sister.get_gesture().is_empty() and sister.get_gesture() not in gestures:
			gestures.append(sister.get_gesture())
		return &"jump" in gestures
	put(main.player, _tile(sister, ROOM))
	await seconds(0.7)
	check(sister.mind.activity.id == &"greet" and (sister.is_running or sister.has_arrived()), "she runs")
	check(await wait_for(step, 8.0) >= 0.0, "and jumps for joy: %s" % [gestures])
	check(Iso.distance(sister.global_position, main.player.global_position) < 1.6, "at his side: %.1f m" % Iso.distance(sister.global_position, main.player.global_position))


func test_after_a_fright_she_comes_to_him() -> void:
	var main := await start_story()
	var sister := main.sister
	sister.needs.satiety = 95.0
	put(main.player, _tile(sister, ROOM))
	sister.needs.scare(90.0)
	await _until_doing(sister, &"hide")
	sister.needs.fear = 20.0
	await _pass(main, sister.mind.minutes_left + 2.0)
	await _until_doing(sister, &"seek")
	check(Iso.distance(sister.global_position, main.player.global_position) < 1.4, "she stays close")
	put(main.player, _tile(sister, KITCHEN))
	await seconds(SisterMind.THINK_SECONDS + 0.3)
	check(sister.mind.activity != null and sister.mind.activity.id == &"seek", "also when he walks on")
	await _until_doing(sister, &"seek")
	check(Iso.distance(sister.global_position, main.player.global_position) < 1.6, "through the whole house")


func test_she_waves_after_him() -> void:
	var main := await start_story()
	var sister := main.sister
	sister.needs.satiety = 95.0
	sister.mind.begin(&"wander", 60.0)
	put(main.player, Vector2(10.0, 12.6))
	await seconds(0.7)
	check(sister.mind.activity.id == &"goodbye", "to the window: %s" % sister.mind.activity.id)
	check(await wait_for(func() -> bool: return sister.get_gesture() == &"wave", 8.0) >= 0.0, "and waves")
	main.player.global_position = sister.home.get_centre()
	await seconds(0.7)
	sister.mind.begin(&"draw", 60.0)
	put(main.player, Vector2(10.0, 12.6))
	await seconds(0.7)
	check(sister.mind.activity.id == &"draw", "whoever draws goes on drawing")


func test_his_face_at_the_window() -> void:
	var main := await start_story()
	var sister := main.sister
	var said := _listen(main)
	sister.needs.satiety = 95.0
	sister.mind.begin(&"wander", 90.0)
	await _until_doing(sister, &"wander")
	main.player.global_position = Vector2(sister.home.get_windows()[0].get_centre()) + Iso.to_screen(Vector2(0.0, -0.8))
	await seconds(0.7)
	sister.mind.interrupt()
	sister.home.building.is_peeked = true
	sister.company.look_around(0.5)
	check(sister.get_gesture() == &"wave", "she waves back")
	check(said.any(func(key: String) -> bool: return key.begins_with("HER_LOOKED_IN")), "and says so: %s" % [said])
	sister.home.building.is_peeked = false


# --- the window ---------------------------------------------------------------------------------------

func test_she_keeps_watch() -> void:
	var main := await start_story()
	var sister := main.sister
	remove_zombies(main)
	sister.needs.satiety = 95.0
	main.clock.minutes = 13.0 * 60.0
	put(main.player, _tile(sister, ROOM))
	check(SisterActivity.find(&"watch").can_be_asked, "he can ask her")
	SisterCare.new(sister, main.player).ask(&"watch")
	await _until_doing(sister, &"watch")
	var seen: Array = []
	sister.lookout.spotted.connect(func(number: int, side: StringName) -> void: seen.append([number, side]))
	sister.lookout.look()
	check(seen.is_empty(), "nobody is there")
	var view := sister.lookout.find_window()
	check(view != null, "she stands at a window")
	var out := -Iso.direction(view.global_position, sister.global_position)
	var zombie := main.spawn_zombie(view.global_position + Iso.to_screen(out * 1.4), load(WALKER))
	zombie.set_physics_process(false)
	sister.lookout.look()
	check(seen.size() == 1 and seen[0][0] == 1, "she tells of the first: %s" % [seen])
	check(seen[0][1] in SisterLookout.SIDES, "and on which side: %s" % [seen])
	sister.lookout.look()
	check(seen.size() == 1, "and not again and again")
	zombie.global_position = sister.home.building.to_global(Iso.tile_to_screen(Vector2(5.0, 13.0)))
	sister.lookout.look()
	check(seen.size() == 1, "nor of what she cannot see from there")
	check(main.story.get_count(&"spotted") == 1, "the story knows")
	var first := sister.mind.spot
	await _pass(main, SisterMind.WATCH_MINUTES + 5.0)
	check(sister.mind.activity != null and sister.mind.activity.id == &"watch" and sister.mind.spot != first, "then the other window")


func test_which_side_it_is_on() -> void:
	var main := await start_story()
	var lookout := main.sister.lookout
	var house := main.sister.home.building
	for place: Array in [[&"road", Vector2(5, -3)], [&"woodpile", Vector2(13, 5)], [&"swing", Vector2(4, 12)], [&"back", Vector2(-3, 4)]]:
		var side := lookout.get_side(house.to_global(Iso.tile_to_screen(place[1])))
		check(side == place[0], "%s is %s" % [place, side])
		for locale: String in ["en", "mn"]:
			TranslationServer.set_locale(locale)
			var key := "SIDE_" + String(side).to_upper()
			check(tr(key) != key, "%s in %s" % [key, locale])


func test_a_window_breaks() -> void:
	var main := await start_story()
	var sister := main.sister
	var said := _listen(main)
	put(main.player, _tile(sister, ROOM))
	await seconds(0.6)
	var fear := sister.needs.fear
	var window := sister.home.get_windows()[0]
	var zombie := main.spawn_zombie(window.get_centre() + Iso.to_screen(Vector2(-1.0, 0.0)), load(WALKER))
	zombie.set_physics_process(false)
	window.receive_hit(20.0, zombie)
	check(window.is_broken and sister.needs.fear > fear + 30.0, "that frightens her: %.0f" % sister.needs.fear)
	check(said.any(func(key: String) -> bool: return key.begins_with("HER_WINDOW")), "she calls out: %s" % [said])
	check(main.story.has_flag(&"window_broke"), "and will want to talk about it")
	check(Facts.of(sister).get_value("broken_windows") == 1, "one of them is broken")


# --- what he promised -----------------------------------------------------------------------------------

func test_a_promise() -> void:
	var main := await start_story()
	var sister := main.sister
	var said := _listen(main)
	sister.needs.satiety = 95.0
	for is_late: bool in [false, true]:
		said.clear()
		main.player.global_position = sister.home.get_centre()
		await seconds(0.7)
		main.clock.minutes = (int(is_late) * 24.0 + 11.0) * 60.0
		var types: Array[String] = ["flag will_be_back", "mark will_be_back"]
		main.story.run(types)
		put(main.player, Vector2(10.0, 12.6))
		await seconds(0.7)
		main.clock.minutes = (int(is_late) * 24.0 + (22.0 if is_late else 14.0)) * 60.0
		sister.needs.hours_alone = 11.0 if is_late else 3.0
		await seconds(0.2)
		main.player.global_position = sister.home.get_centre()
		sister.needs.is_asleep = false
		await seconds(0.7)
		var wanted := "HER_PROMISE_LATE" if is_late else "HER_PROMISE_KEPT"
		check(wanted in said, "%s: %s" % [wanted, said])
		check(not main.story.has_flag(&"will_be_back"), "that is settled")
	check(main.story.get_count(&"promises_kept") == 1, "one was kept")


# --- a game -----------------------------------------------------------------------------------------------

func test_the_rules_of_the_race() -> void:
	var race := HorseRace.new()
	race.rng.seed = 7
	check(race.turn == HorseRace.Who.HER, "the youngest begins")
	var falls: Array[int] = [0, 0, 0, 0]
	var lengths: Array[int] = []
	var wins: Array[int] = [0, 0]
	for i in 400:
		race = HorseRace.new()
		race.rng.seed = i + 1
		var throws := 0
		while not race.is_over():
			var who := race.turn
			var before := race.steps[who]
			var horses := race.throw()
			throws += 1
			for fall in race.thrown:
				falls[fall] += 1
			if race.steps[who] != mini(before + horses, HorseRace.LENGTH) or horses != race.thrown.count(HorseRace.Fall.HORSE) or race.thrown.size() != HorseRace.BONES:
				check(false, "a step for every horse: %d, %s" % [race.steps[who], race.thrown])
			if not race.is_over() and race.turn == who:
				check(false, "they take turns")
		check(race.steps[race.get_winner()] == HorseRace.LENGTH, "the winner is at the end")
		check(race.throw() == 0, "and then it is over")
		lengths.append(throws)
		wins[race.get_winner()] += 1
	var sum: float = falls.reduce(func(all: int, n: int) -> int: return all + n, 0)
	for i in falls.size():
		check_near(falls[i] / sum, HorseRace.CHANCES[i], 0.03, "side %d" % i)
	lengths.sort()
	check(lengths[200] >= 8 and lengths[200] <= 22, "a game takes %d throws" % lengths[200])
	check(wins.min() > 150, "it is fair: %s" % [wins])


func test_letting_her_win() -> void:
	var wins := 0
	var seen := 0
	for i in 200:
		var race := HorseRace.new()
		race.rng.seed = i + 1
		while not race.is_over():
			race.throw(race.turn == HorseRace.Who.HIM)
		check(race.steps[HorseRace.Who.HIM] == 0, "his horse does not move")
		wins += int(race.get_winner() == HorseRace.Who.HER)
		seen += int(race.is_seen_through())
	check(wins == 200 and seen > 150, "she wins, and notices: %d, %d" % [wins, seen])
	var main := await start_story()
	var care := SisterCare.new(main.sister, main.player)
	var race := HorseRace.new()
	race.steps[HorseRace.Who.HER] = HorseRace.LENGTH
	check(care.finish_race(race) == &"race_won", "won")
	race.times_held_back = HorseRace.SEEN_THROUGH
	check(care.finish_race(race) == &"race_let", "that was on purpose")
	race.steps[HorseRace.Who.HER] = 2
	check(care.finish_race(race) == &"race_lost", "lost")
	check(main.story.get_count(&"shagai_played") == 3 and main.story.get_count(&"shagai_won") == 2, "the story keeps count")


func test_a_whole_game() -> void:
	var main := await start_story()
	var sister := main.sister
	await _put_together(main, ROOM, Vector2(0.8, 0.4))
	sister.mind.release()
	main.sister_panel.open(sister)
	main.sister_panel.press("together")
	check("race" in main.sister_panel.get_entry_ids(), "it is in the list")
	main.sister_panel.press("race")
	check(not main.race_panel.is_open() and main.sister_panel.is_open(), "but not without ankle bones")
	sister.gifts.append(&"shagai")
	main.sister_panel.close()
	main.sister_panel.open(sister)
	main.sister_panel.press("together")
	main.sister_panel.press("race")
	check(main.race_panel.is_open() and not main.sister_panel.is_open(), "now they play")
	check(sister.hold.is_active() and sister.mind.phase == SisterMind.Phase.HELD, "side by side on the floor")
	check(main.race_panel.get_speech().length() > 3, "she says something: %s" % main.race_panel.get_speech())
	var plate := main.hud.get_node(^"%Time") as Control
	main.hud.covers.append(plate.get_global_rect)
	await seconds(0.1)
	check(plate.self_modulate.a == 0.0, "no empty plate where a panel covers the time")
	main.hud.covers.pop_back()
	await seconds(0.1)
	check(plate.self_modulate.a == 1.0, "there it is again")
	var joy := sister.needs.joy
	var race := main.race_panel.race
	var has_ended := func() -> bool:
		main.race_panel.throw_bones()            # does nothing unless it is his turn
		return race.is_over() and main.race_panel.get_phase() == RacePanel.Phase.OVER
	check(await wait_for(has_ended, 60.0) >= 0.0, "to the end: %s" % [race.steps])
	check(sister.needs.joy > joy + 5.0 and sister.moments.get(&"race") == 1, "it was fun: %.0f to %.0f" % [joy, sister.needs.joy])
	check(sister.hold.is_active(), "they still sit there")
	main.race_panel.close()
	await seconds(0.1)
	check(sister.mind.phase != SisterMind.Phase.HELD, "she goes on with her day")
	main.sister_panel.open(sister)
	main.sister_panel.press("together")
	main.sister_panel.press("race")
	main.player.receive_hit(1.0, main.spawn_zombie(main.player.global_position + Iso.to_screen(Vector2(3.0, 0.0)), load(WALKER)))
	await seconds(0.1)
	check(not main.race_panel.is_open(), "nobody goes on playing now")


func test_drawing_together() -> void:
	var main := await start_story()
	var sister := main.sister
	await _put_together(main, ROOM, Vector2(0.8, 0.4))
	var care := SisterCare.new(sister, main.player)
	check(not care.draw_together(), "not without crayons")
	main.player.inventory.grid.add(ItemDatabase.make(&"crayons"))
	check(care.has_thing(&"crayons"), "they may still be in his bag")
	var drawings := sister.home.drawings
	var joy := sister.needs.joy
	check(care.draw_together(), "now they can")
	await seconds(SisterCare.DRAW_SECONDS + 0.3)
	check(sister.home.drawings == drawings + 1 and sister.needs.joy > joy + 6.0, "one more on the wall")
	check(main.talk_panel.is_open() and main.talk_panel.line.topic == &"drawn_together", "and she has something to say about it")


# --- her face -------------------------------------------------------------------------------------------------

func test_her_face() -> void:
	var main := await start_story()
	var sister := main.sister
	sister.needs.joy = 50.0
	sister.needs.refresh()
	check(SisterReport.get_expression(sister) == &"calm", "she is well: %s" % SisterReport.get_expression(sister))
	sister.needs.joy = 80.0
	sister.needs.refresh()
	check(SisterReport.get_expression(sister) == &"happy", "she is glad")
	for need: Array in [["satiety", 5.0, &"sad"], ["warmth", 5.0, &"cold"], ["illness", 90.0, &"ill"], ["fear", 95.0, &"afraid"], ["energy", 3.0, &"tired"]]:
		var before: float = sister.needs.get(need[0])
		sister.needs.set(need[0], need[1])
		sister.needs.refresh()
		check(SisterReport.get_expression(sister) == need[2], "%s: %s" % [need[0], SisterReport.get_expression(sister)])
		sister.needs.set(need[0], before)
	var sheet := SisterFace.SHEET.get_size()
	check(sheet == Vector2(3, SisterFace.EXPRESSIONS.size()) * SisterFace.CELL, "a row for every expression: %s" % sheet)
	for topic: StringName in DialogueBook.get_topics():
		for line: DialogueLine in DialogueBook.get_topics()[topic]:
			check(line.face.is_empty() or line.face in SisterFace.EXPRESSIONS, "%s: there is no face '%s'" % [line.id, line.face])
			for choice in line.choices:
				check(choice.get_face() in SisterFace.EXPRESSIONS, "%s" % line.id)
	for face: StringName in RacePanel.FACES.values():
		check(face in SisterFace.EXPRESSIONS, "%s" % face)


func test_every_entry_has_a_picture() -> void:
	var main := await start_story()
	await _put_together(main, ROOM, Vector2(0.8, 0.4))
	main.sister.mind.release()
	for page: String in ["", "together", "ask"]:
		main.sister_panel.close()
		main.sister_panel.open(main.sister)
		if not page.is_empty():
			main.sister_panel.press(page)
		var entries: Array = main.sister_panel.call(&"_get_entries")
		check(entries.size() >= 4, "'%s': %d entries" % [page, entries.size()])
		for entry: ListPanel.Entry in entries:
			check(entry.icon != null, "'%s' has no picture" % entry.id)


func test_her_face_while_they_talk() -> void:
	var main := await start_story()
	var face := main.talk_panel.get_node(^"%Face") as SisterFace
	var line: DialogueLine = DialogueBook.get_topics()[&"talk"].filter(func(it: DialogueLine) -> bool: return it.id == "HER_TALK_VOICE")[0]
	main.talk_panel.show_line(line, "SPEAKER_HER")
	check(face.is_visible_in_tree() and face.expression == &"sad" and face.is_speaking(), "she misses her: %s" % face.expression)
	main.talk_panel.answer(0)
	check(face.expression == &"sad", "he speaks, she listens")
	main.talk_panel.go_on()
	check(face.expression == &"happy" and face.is_speaking(), "that has helped: %s" % face.expression)
	main.talk_panel.close()
	main.story.tell(&"look_photos", "MEMENTO_PHOTOS")
	if main.talk_panel.is_open():
		check(not face.is_visible_in_tree(), "what he thinks is not her business")
		main.talk_panel.close()
	face.expression = &"asleep"
	face.speak("…")
	check(not face.is_speaking(), "nobody talks while asleep")


func test_she_hums_when_she_is_well() -> void:
	var main := await start_story()
	var sister := main.sister
	var hum := sister.get_node(^"Hum") as SisterHum
	put(main.player, _tile(sister, ROOM))
	sister.needs.satiety = 95.0
	sister.needs.joy = 80.0
	sister.needs.fear = 5.0
	main.clock.minutes = 14.0 * 60.0
	check(not hum.is_in_the_mood(), "not while she does nothing")
	sister.mind.begin(&"draw", 60.0)
	await _until_doing(sister, &"draw")
	check(hum.is_in_the_mood(), "while she draws")
	var heard: Array[StringName] = []
	Sounds.played.connect(func(event: SoundEvent, _at: Vector2) -> void: heard.append(event.id))
	hum.set(&"_left", 0.0)
	await seconds(0.2)
	check(&"hum" in heard, "one hears it: %s" % [heard])
	sister.needs.joy = 20.0
	check(not hum.is_in_the_mood(), "nobody hums who is sad")
	for id: StringName in SisterHum.WHILE:
		check(SisterActivity.find(id) != null, "%s" % id)


# --- helpers -------------------------------------------------------------------------------------------

func _tile(sister: Sister, inside: Vector2) -> Vector2:
	return Iso.screen_to_tile(sister.home.building.to_global(Iso.tile_to_screen(inside)))


func _in_the_house(sister: Sister, inside: Vector2) -> Vector2:
	return PathFollower.nearest_walkable(sister, sister.home.building.to_global(Iso.tile_to_screen(inside)))


## She stands `offset` meters from him, and neither is up to anything.
func _put_together(main: Main, inside: Vector2, offset: Vector2) -> void:
	var sister := main.sister
	sister.needs.is_paused = true
	sister.mind.interrupt()
	sister.mind.hold()
	main.player.global_position = _in_the_house(sister, inside)
	main.player.reset_physics_interpolation()
	sister.global_position = PathFollower.nearest_walkable(sister, main.player.global_position + Iso.to_screen(offset))
	sister.reset_physics_interpolation()
	await seconds(0.3)


func _listen(main: Main) -> Array[String]:
	var said: Array[String] = []
	main.story.remarked.connect(func(who: StringName, key: String) -> void:
		if who == &"her":
			said.append(key))
	return said


func _pass(main: Main, minutes: float) -> void:
	var left := minutes
	while left > 0.0:
		main.clock.advance(minf(left, 5.0))
		left -= 5.0
		await get_tree().physics_frame


func _until_doing(sister: Sister, id: StringName) -> void:
	var took := await wait_for(func() -> bool: return sister.mind.phase == SisterMind.Phase.DO and sister.mind.activity != null and sister.mind.activity.id == id, 15.0)
	check(took >= 0.0, "she does not get to %s, but %s" % [id, sister.mind.activity.id if sister.mind.activity != null else &"nothing"])
