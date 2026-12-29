extends TestSuite
## What happens in the settlement by itself: when, how often, and that every bit of it is really
## there. Shots move zombies, trails lead somewhere, a warning on the radio is true.

const FAR_EAST := Vector2(53.6, 22.6)
const WIDE_OPEN := Vector2(27.0, 21.0)          # in the middle of the crossing

var main: Main
var player: Player
var events: WorldEvents


## Does nothing, always successfully. For everything that is only about when.
class NoWork:
	extends EventWork

	func run(_word: String, _value := "") -> bool:
		return true


func after_each() -> void:
	main = null
	player = null
	events = null
	await super()


func _start(tile := WIDE_OPEN, is_empty := false) -> void:
	main = await start_game(true)
	await wait_for(func() -> bool: return main.card.visible, 1.0)
	main.card.close()
	player = main.player
	events = main.events
	events.is_paused = true
	main.population.is_paused = true
	events.rng.seed = 5
	if is_empty:
		await remove_zombies(main)
	_stand(tile)
	await seconds(0.1)


func _stand(tile: Vector2) -> void:
	player.global_position = Iso.tile_to_screen(tile)
	player.motion.stop()
	player.reset_physics_interpolation()
	main.camera.snap_to_target()


func _home() -> void:
	player.global_position = main.sister.home.get_centre()
	player.reset_physics_interpolation()
	main.camera.snap_to_target()


func _zombies() -> Array[Zombie]:
	var result: Array[Zombie] = []
	result.assign(get_tree().get_nodes_in_group(&"zombies").filter(func(zombie: Node) -> bool: return not zombie.is_queued_for_deletion()))
	return result


func _add_walker(tile: Vector2) -> Zombie:
	var zombie := main.spawn_zombie(Iso.tile_to_screen(tile), load("res://entities/zombie/walker.tres") as ZombieConfig)
	zombie.change_state(&"idle")
	return zombie


func _hear(heard: Array[String]) -> void:
	main.story.remarked.connect(func(_who: StringName, key: String) -> void: heard.append(key))


func _pass(hours: float) -> void:
	main.clock.minutes += hours * 60.0


# --- what is written -------------------------------------------------------------------------------------

func test_every_event_is_complete() -> void:
	await _start()
	var all := WorldEvent.get_all()
	check(all.size() >= 15, "%d events" % all.size())
	var ids := all.map(func(event: WorldEvent) -> StringName: return event.id)
	for event in all:
		check(event.resource_path.get_file().get_basename() == event.id and ids.count(event.id) == 1, "%s is called like its file" % event.id)
		check(not event.kind.is_empty() and not event.does.is_empty(), "%s is of a kind and does something" % event.id)
		check(event.weight == 0.0 or event.again_hours >= 2.0 and event.kind_hours >= 1.0, "%s: not again at once" % event.id)
		var changes := 0
		for effect in event.does:
			var words := effect.split(" ", false)
			changes += int(words[0] in EventWork.WORDS or words[0] == "flag")
			match words[0]:
				"later":
					check(StringName(words[3]) in ids and float(words[1]) < float(words[2]), "%s: %s follows" % [event.id, words[3]])
					check(events.find_event(StringName(words[3])).weight == 0.0, "%s only happens after something else" % words[3])
				"shots", "blast":
					check(words[1] == "any" or events.work._get_mark(words[1]) != Vector2.INF, "%s: where is %s" % [event.id, words[1]])
				"weather":
					check(WeatherType.find(StringName(words[1])).id == StringName(words[1]) and float(words[2]) <= float(words[3]), "%s: the weather %s" % [event.id, words[1]])
		check(changes > 0, "%s changes something" % event.id)
	var map := player.get_world_2d().navigation_map
	for effect: String in _all_leaving():
		var words := effect.split(" ", false)
		var table := load("res://data/loot/%s.tres" % words[1]) as LootTable
		check(table != null and table.empty_chance == 0.0, "%s holds something" % words[1])
		var at := events.work._get_mark(words[2])
		check(at != Vector2.INF and Iso.distance(at, NavigationServer2D.map_get_closest_point(map, at)) < 0.3, "one gets to %s" % words[2])


func _all_leaving() -> Array[String]:
	var result: Array[String] = []
	for event in WorldEvent.get_all():
		result.append_array(event.does)
	for lines: Array in DialogueBook.get_topics().values():
		for line: DialogueLine in lines:
			result.append_array(line.does)
	return result.filter(func(effect: String) -> bool: return effect.begins_with("leave "))


# --- when ---------------------------------------------------------------------------------------------------

func test_it_fits_the_moment() -> void:
	await _start(WIDE_OPEN, true)
	main.clock.minutes = 24.0 * 60.0 * 3 + 13.0 * 60.0
	main.weather.set_type(WeatherType.find(&"clear"), 20.0, true)
	await seconds(0.3)
	var fits := func(id: StringName) -> bool: return events.can_happen(events.find_event(id), Facts.of(events))
	check(fits.call(&"footprints") and fits.call(&"in_that_house") and fits.call(&"shots") and fits.call(&"herd"), "by day, out in the street")
	check(not fits.call(&"street_lamp"), "no lamp comes on by day")
	check(not fits.call(&"radio_voice") and not fits.call(&"steps") and not fits.call(&"ham_voice"), "nor what belongs to other places")
	check(not fits.call(&"front_arrives") and not fits.call(&"rifleman"), "what follows does not come by itself")
	main.weather.set_type(WeatherType.find(&"snowstorm"), 20.0, true)
	check(not fits.call(&"footprints") and not fits.call(&"squall") and not fits.call(&"front_gathers"), "in a storm there are no trails, and no second storm")
	main.weather.set_type(WeatherType.find(&"clear"), 20.0, true)
	_home()
	check(not fits.call(&"footprints") and not fits.call(&"radio_voice"), "at home, with a radio that has no power")
	main.story.add(&"radio_power", 2)
	main.sister.needs.is_asleep = false
	check(fits.call(&"radio_voice"), "with power it can talk")
	main.sister.needs.is_asleep = true
	check(not fits.call(&"radio_voice"), "but does not wake her")
	main.district.storeys.go_to(player, 4)
	await seconds(0.2)
	check(fits.call(&"ham_voice") and fits.call(&"steps") and fits.call(&"behind_the_wall") and not fits.call(&"footprints"), "on the fifth floor")
	main.story.chapter = 2
	check(not fits.call(&"front_gathers") and not fits.call(&"squall"), "the storm of the second chapter is the only one there")


func test_it_does_not_come_again_at_once() -> void:
	await _start(WIDE_OPEN, true)
	events.work = NoWork.new(events)
	var event := WorldEvent.new()
	event.id = &"one"
	event.kind = &"kind"
	event.weight = 40.0
	event.again_hours = 10.0
	event.kind_hours = 3.0
	event.most_times = 2
	event.does = ["herd 1"]
	var other := event.duplicate() as WorldEvent
	other.id = &"other"
	other.most_times = 0
	events._all = [event, other]
	var facts := Facts.of(events)
	check(events.can_happen(event, facts) and events.can_happen(other, facts), "both may happen")
	check(events.let_happen(event) and events.count(&"one") == 1, "one does")
	check(not events.can_happen(event, facts) and not events.can_happen(other, facts), "then nothing of its kind")
	_pass(3.1)
	check(not events.can_happen(event, facts) and events.can_happen(other, facts), "after a while something like it, but not the same")
	_pass(7.0)
	check(events.can_happen(event, facts), "after a longer while also the same")
	check(events.get_weight(event) < events.get_weight(other), "but the other one is more likely")
	events.let_happen(event)
	_pass(500.0)
	check(not events.can_happen(event, facts), "twice was the most")
	event.weight = 1.0
	other.weight = 0.0
	event.most_times = 0
	events._all = [event]
	event.again_hours = 0.0
	event.kind_hours = 0.0
	var number := 0
	for _i in 4000:
		number += int(events.draw() != null)
	check(number > 10 and number < 90, "alone it is as rare as among others: %d of 4000" % number)


## Sixty days, looked at in the street, at home and in the block, without what comes of it.
func test_a_long_time() -> void:
	const DAYS := 60
	await _start(WIDE_OPEN, true)
	events.work = NoWork.new(events)
	main.story.is_paused = true
	main.story.remarked.connect(func(_who: StringName, _key: String) -> void: pass)
	var times: Array[float] = []
	var by_id: Dictionary[StringName, int] = {}
	var by_kind: Dictionary[StringName, Array] = {}
	events.happened.connect(func(event: WorldEvent) -> void:
		times.append(events.get_minutes())
		by_id[event.id] = by_id.get(event.id, 0) + 1
		(by_kind.get_or_add(event.kind, []) as Array).append(events.get_minutes()))
	main.weather.set_type(WeatherType.find(&"clear"), 9999.0, true)
	main.clock.minutes = 24.0 * 60.0 * 3
	events.load_state({})
	events.is_paused = false
	main.story.add(&"radio_power", 99)
	for tick in DAYS * 24 * 2:                    # half an hour each, in thirty small steps for them
		main.clock.minutes += 30.0
		if tick % 8 == 0:
			_stand(WIDE_OPEN) if tick % 24 < 16 else _home()
			player.health.current = player.health.maximum
		for _i in 60:
			events._until_draw -= GameClock.TICK_MINUTES
			if events._until_draw <= 0.0:
				events._until_draw = events.rng.randf_range(events.gap_min, events.gap_max)
				events.draw()
		events._go_on_with()
	var per_day := times.size() / float(DAYS)
	print("        %.1f a day: %s" % [per_day, by_id])
	check(per_day > 2.0 and per_day < 9.0, "enough to be alive, not so much that nothing is special: %.1f a day" % per_day)
	check(by_id.size() >= 10, "%d different ones" % by_id.size())
	var most: int = by_id.values().max()
	check(most < times.size() * 0.35, "no more than a third is the same: %d of %d" % [most, times.size()])
	check(by_id.get(&"blast", 0) <= 3, "rare is rare: %d blasts" % by_id.get(&"blast", 0))
	var gaps: Array[float] = []
	for i in range(1, times.size()):
		gaps.append(times[i] - times[i - 1])
	gaps.sort()
	check(gaps[gaps.size() * 9 / 10] > gaps[gaps.size() / 10] * 3.0, "never at the same intervals: %.0f to %.0f minutes" % [gaps[gaps.size() / 10], gaps[gaps.size() * 9 / 10]])
	for event in WorldEvent.get_all():
		var of_kind: Array = by_kind.get(event.kind, [])
		if event.weight > 0.0 and by_id.get(event.id, 0) > 1:
			for i in range(1, of_kind.size()):
				check(of_kind[i] - of_kind[i - 1] >= 59.0 or event.kind in [&"weather", &"traces"], "%s: two of a kind within %.0f minutes" % [event.kind, of_kind[i] - of_kind[i - 1]])


## Twenty days in which everything really happens, wherever he is.
func test_many_days_with_everything() -> void:
	const DAYS := 20
	await _start(WIDE_OPEN)
	main.story.is_paused = true
	main.story.add(&"radio_power", 99)
	var storeys := main.district.storeys
	for stairs: Stairs in get_tree().get_nodes_in_group(&"stairs"):
		stairs.clear()
	var by_id: Dictionary[StringName, int] = {}
	events.happened.connect(func(event: WorldEvent) -> void: by_id[event.id] = by_id.get(event.id, 0) + 1)
	var piles := get_tree().get_nodes_in_group(&"ground_piles").size()
	var nodes := get_tree().get_node_count()
	var places: Array[Callable] = [_stand.bind(WIDE_OPEN), _home, _stand.bind(Vector2(8, 21)), storeys.go_to.bind(player, 4), _stand.bind(Vector2(27, 27)), storeys.go_to.bind(player, 2)]
	var added := 0
	for tick in DAYS * 24:
		if tick % 3 == 0:
			if storeys.level != 0:
				storeys.go_to(player, 0)
			places[tick / 3 % places.size()].call()
			player.health.current = player.health.maximum
			await seconds(0.05)
		main.clock.minutes += 60.0
		var before := _zombies().size()
		for _i in 2:
			events.draw(events.is_he_busy())
		events._go_on_with()
		events.work.look_around()
		added += maxi(_zombies().size() - before, 0)
	storeys.go_to(player, 0)
	await seconds(0.3)
	piles = get_tree().get_nodes_in_group(&"ground_piles").size() - piles
	nodes = get_tree().get_node_count() - nodes
	print("        in %d days: %s, %d piles, %d nodes more" % [DAYS, by_id, piles, nodes])
	check(by_id.size() >= 12, "%d different ones" % by_id.size())
	check(added == 0, "none of it makes a zombie out of nothing: %d" % added)
	check(piles <= DAYS, "%d things lie about after %d days" % [piles, DAYS])
	check(events.work.count_finds() <= 40, "%d things are waiting to be noticed" % events.work.count_finds())
	check(nodes < 600, "%d nodes more" % nodes)
	var size := JSON.stringify(events.save_state()).length()
	check(size < 8192, "%d bytes in a saved game" % size)


func test_it_waits_while_he_is_busy() -> void:
	await _start(WIDE_OPEN, true)
	check(not events.is_he_busy(), "he walks along the street")
	var hunter := _add_walker(WIDE_OPEN + Vector2(5, 0))
	hunter.perception.alert(player.global_position)
	hunter.change_state(&"chase")
	check(events.is_he_busy(), "somebody hunts him")
	events.work = NoWork.new(events)
	var seen: Array[StringName] = []
	events.happened.connect(func(event: WorldEvent) -> void: seen.append(event.id))
	main.clock.minutes = 24.0 * 60.0 * 5 + 13.0 * 60.0
	for _i in 400:
		events.draw(events.is_he_busy())
		_pass(4.0)
	check(not seen.is_empty() and seen.all(func(id: StringName) -> bool: return not events.find_event(id).wants_attention), "only what does not need him: %s" % [seen.slice(0, 6)])
	hunter.queue_free()
	await seconds(0.1)
	check(not events.is_he_busy(), "it is over")
	main.inventory_screen.open()
	check(events.is_he_busy(), "he looks into his bag")
	main.inventory_screen.close()
	events.is_paused = false
	events._until_draw = 0.0
	events._all = [events.find_event(&"footprints")]
	events._last.clear()
	events._quiet_until.clear()
	main.inventory_screen.open()
	seen.clear()
	await seconds(1.0)
	check(seen.is_empty() and events._until_draw <= events.wait_max, "it is put off, not given up")
	main.inventory_screen.close()


# --- far away -------------------------------------------------------------------------------------------------

func test_shots_move_them() -> void:
	await _start(Vector2(27, 14))
	var heard: Array[String] = []
	_hear(heard)
	var played: Array[StringName] = []
	Sounds.played.connect(func(event: SoundEvent, _at: Vector2) -> void: played.append(event.id))
	var east := Iso.tile_to_screen(FAR_EAST)
	var near_ones: Array[Zombie] = []
	for tile: Vector2 in [Vector2(36, 21), Vector2(40, 22.6), Vector2(44, 21), Vector2(33, 22)]:
		near_ones.append(_add_walker(tile))
	var far_one := _add_walker(Vector2(4, 21.0))
	var before := near_ones.map(func(zombie: Zombie) -> float: return Iso.distance(zombie.global_position, east))
	var far_before := Iso.distance(far_one.global_position, east)
	check(events.let_happen(events.find_event(&"shots")), "shots in the east")
	var said := await wait_for(func() -> bool: return heard.any(func(key: String) -> bool: return key.contains("SHOTS")), 9.0)
	check(played.count(&"far_shot") == 3, "three of them are heard: %s" % [played])
	check(said >= 0.0, "and somebody says something: %s" % [heard])
	await seconds(6.0)
	var closer := 0
	for i in near_ones.size():
		closer += int(is_instance_valid(near_ones[i]) and Iso.distance(near_ones[i].global_position, east) < before[i] - 1.0)
	check(closer >= 3, "%d of %d are on their way there" % [closer, near_ones.size()])
	check(Iso.distance(far_one.global_position, east) > far_before - 5.0, "it does not reach the other end of the settlement")
	check(main.story.marks.has(&"shots") and events.is_to_come(&"rifleman"), "it is remembered, and something follows")
	Sounds.played.disconnect(Sounds.played.get_connections()[-1].callable)


## Whoever goes and looks finds out who has shot.
func test_somebody_was_there() -> void:
	await _start(WIDE_OPEN, true)
	var piles := get_tree().get_nodes_in_group(&"ground_piles").size()
	events._follow_up(["1", "1", "rifleman"])
	events._go_on_with()
	check(events.is_to_come(&"rifleman"), "not yet")
	_pass(1.1)
	_stand(FAR_EAST + Vector2(-4, 0))
	events._go_on_with()
	check(events.is_to_come(&"rifleman") and get_tree().get_nodes_in_group(&"ground_piles").size() == piles, "never before his eyes")
	_stand(WIDE_OPEN + Vector2(-12, 0))
	_pass(1.0)
	events._go_on_with()
	check(not events.is_to_come(&"rifleman") and main.story.has_flag(&"rifleman"), "then it is there")
	var pile := get_tree().get_nodes_in_group(&"ground_piles").filter(func(one: GroundPile) -> bool: return Iso.distance(one.global_position, Iso.tile_to_screen(FAR_EAST)) < 1.0)
	check(pile.size() == 1 and (pile[0] as GroundPile).container.get_grid().stacks.size() >= 3, "a bag with something in it")
	var heard: Array[String] = []
	_hear(heard)
	_stand(FAR_EAST + Vector2(-2.5, 0))
	events.work.look_around()
	check(heard == (["HIM_RIFLEMAN"] as Array[String]) and events.work.count_finds() == 0, "he says so once: %s" % [heard])


func test_a_blast() -> void:
	await _start(Vector2(27, 14))
	var fear := main.sister.needs.fear
	var searching := func() -> int: return _zombies().filter(func(zombie: Zombie) -> bool: return zombie.state_id == &"search").size()
	var before: int = searching.call()
	check(events.let_happen(events.find_event(&"blast")), "something big behind the hills")
	check(searching.call() > before + 2, "it draws a good many of them: %d" % (searching.call() - before))
	check(main.sister.needs.fear > fear, "she is frightened")
	await seconds(3.0)


# --- weather ----------------------------------------------------------------------------------------------------

func test_a_front_is_announced_and_comes() -> void:
	await _start(WIDE_OPEN, true)
	main.clock.minutes = 24.0 * 60.0 * 2 + 10.0 * 60.0
	main.weather.set_type(WeatherType.find(&"clear"), 30.0, true)
	var signs: Array[String] = []
	_hear(signs)
	check(events.let_happen(events.find_event(&"front_gathers")), "it gathers")
	await seconds(0.1)
	check(signs.size() == 1 and signs[0].contains("FRONT"), "one can see it: %s" % [signs])
	check(main.weather.type.id == &"clear" and events.is_to_come(&"front_arrives"), "but it is not here yet")
	var line := main.story.book.pick(&"radio", Facts.of(events), events.get_minutes())
	check(line.id == "RADIO_FRONT", "the radio warns of it, and only then: %s" % line.id)
	_pass(7.2)
	events._go_on_with()
	check(main.weather.type.id == &"snowstorm" and not main.story.has_flag(&"front_coming"), "and it was right")
	line = main.story.book.pick(&"radio", Facts.of(events), events.get_minutes())
	check(line.id != "RADIO_FRONT", "nobody warns of what is here")


func test_a_squall_passes() -> void:
	await _start(WIDE_OPEN, true)
	main.clock.minutes = 24.0 * 60.0 * 2 + 12.0 * 60.0
	main.weather.set_type(WeatherType.find(&"clear"), 30.0, true)
	var sight := main.weather.sight
	check(events.let_happen(events.find_event(&"squall")), "out of a clear sky")
	for _i in 60:                                 # half an hour
		main.clock.advance(GameClock.TICK_MINUTES)
	check(main.weather.type.id == &"squall" and main.weather.sight < sight * 0.6 and main.weather.wind > 0.5, "one sees little, and it blows: %.2f" % main.weather.sight)
	check(Facts.of(events).get_value("storm") == true, "she would call it a storm")
	for _i in 160:
		main.clock.advance(GameClock.TICK_MINUTES)
	check(main.weather.type.id != &"squall", "an hour and a half later it is over")
	for _i in 300:
		main.weather._next_spell()
		if main.weather.type.id == &"squall":
			check(false, "it does not belong to the usual weather")
			break


# --- the radio ----------------------------------------------------------------------------------------------------

func test_the_radio_talks_by_itself() -> void:
	await _start(WIDE_OPEN, true)
	var told := [0]
	main.story.told.connect(func(_line: DialogueLine, _title: String) -> void: told[0] += 1)
	check(not events.let_happen(events.find_event(&"radio_voice")), "nobody hears it in the street, so it says nothing")
	_home()
	var heard: Array[String] = []
	_hear(heard)
	var noises: Array[float] = []
	var listen := func(_at: Vector2, radius: float, _who: Node) -> void: noises.append(radius)
	NoiseBus.noise_made.connect(listen)
	var radio := get_tree().get_nodes_in_group(&"radios")[0] as Node2D
	player.global_position = PathFollower.nearest_walkable(player, radio.global_position)
	check(events.let_happen(events.find_event(&"radio_voice")), "at home it does")
	NoiseBus.noise_made.disconnect(listen)
	check(heard.size() >= 1 and heard[0].begins_with("RADIO_"), "it speaks first: %s" % [heard])
	check(not main.speech.get_text_of(radio).is_empty(), "it is written above it")
	check(noises.any(func(radius: float) -> bool: return radius >= 2.0) and noises.max() < SisterSenses.LOUD_ENOUGH_M, "not silent, and not so loud that she hides: %s" % [noises])
	var second := await wait_for(func() -> bool: return main.speech.get_text_of(radio).is_empty() and (not main.speech.get_text_of(player).is_empty() or not main.speech.get_text_of(main.sister).is_empty()), 8.0)
	check(second > 1.0, "they let it finish, and answer then: %.1f s" % second)
	check(told[0] == 0 and not main.talk_panel.is_open(), "without a window that covers everything")


func test_voices_on_the_fifth_floor() -> void:
	await _start(WIDE_OPEN, true)
	var storeys := main.district.storeys
	storeys.go_to(player, 4)
	await seconds(0.2)
	var radio: Node2D = null
	for one: Node2D in get_tree().get_nodes_in_group(&"radios"):
		if storeys.level_at(one.global_position) == 4:
			radio = one
	check(radio != null, "there is another radio up there")
	player.global_position = PathFollower.nearest_walkable(player, radio.global_position + Iso.tile_to_screen(Vector2(0.6, 1.2)))
	var heard: Array[String] = []
	_hear(heard)
	check(events.let_happen(events.find_event(&"ham_voice")) and heard[0].begins_with("RADIO_HAM"), "somebody calls him who is gone: %s" % [heard])
	check(not main.speech.get_text_of(radio).is_empty(), "it talks")
	storeys.go_to(player, 0)                      # and he does not wait for the end
	await seconds(0.3)
	main.story.remarked.emit(&"him", "HIM_RIFLEMAN")
	await seconds(0.1)
	check(not main.speech.get_text_of(player).is_empty(), "down here he can talk again")


## Two radios, both languages, a window and two phones: what they say never disappears behind the clock.
func test_every_word_of_the_radio_can_be_read() -> void:
	await _start(WIDE_OPEN, true)
	main.story.is_paused = true                    # no chapter begins now
	var before := get_window().size
	var language := TranslationServer.get_locale()
	var storeys := main.district.storeys
	main.clock.minutes = 24.0 * 60.0 * 3 + 19.0 * 60.0          # the clock is tallest in the evening
	for at: int in [0, 4]:
		_home() if at == 0 else storeys.go_to(player, at)
		await seconds(0.2)
		var radio: Node2D = null
		for one: Node2D in get_tree().get_nodes_in_group(&"radios"):
			if storeys.level_at(one.global_position) == at:
				radio = one
		player.global_position = PathFollower.nearest_walkable(player, radio.global_position + Iso.tile_to_screen(Vector2(0.4, 1.3)))
		player.reset_physics_interpolation()
		for info: Array in [[Vector2i(1280, 720), false], [Vector2i(1600, 720), true], [Vector2i(2400, 1080), true]]:
			get_window().size = info[0]
			main.set_touch_mode(info[1])
			main.camera.snap_to_target()
			for locale: String in ["en", "mn"]:
				TranslationServer.set_locale(locale)
				await seconds(0.1)
				for key: String in ["RADIO_VOICE_1", "RADIO_VOICE_2", "RADIO_VOICE_3", "RADIO_VOICE_4"] if at == 0 else ["RADIO_HAM_1", "RADIO_HAM_2", "RADIO_HAM_3"]:
					main.speech.clear()
					main.story.remarked.emit(&"radio", key)
					await get_tree().process_frame
					await get_tree().process_frame
					var bubble := main.speech._bubbles.get(radio) as Control
					var about := "%s, %s, %s" % [key, info[0], locale]
					check(bubble != null and bubble.is_visible_in_tree(), "%s: it is there" % about)
					if bubble != null:
						var place := bubble.get_global_rect()
						check(get_viewport().get_visible_rect().encloses(place), "%s: all of it" % about)
						check(main.speech.keep_free.all(func(other: Control) -> bool: return not other.is_visible_in_tree() or not other.get_global_rect().intersects(place)), "%s: not over the clock" % about)
	TranslationServer.set_locale(language)
	get_window().size = before
	main.set_touch_mode(false)


## What the radio says can be found, once.
func test_a_hint_on_the_radio_is_true() -> void:
	await _start(WIDE_OPEN, true)
	_home()
	main.clock.minutes = 24.0 * 60.0 * 3 + 12.0 * 60.0
	for clue: Array in [["RADIO_KIOSK", "behind_the_kiosk"], ["RADIO_CASE", "clinic"]]:
		var at := events.work._get_mark(clue[1])
		var line: DialogueLine = null
		for one: DialogueLine in DialogueBook.get_topics()[&"radio"]:
			if one.id == clue[0]:
				line = one
		check(Conditions.are_met(line.when, Facts.of(events)), "%s can be heard" % clue[0])
		main.story.run(line.does)
		check(not Conditions.are_met(line.when, Facts.of(events)) and line.is_once, "%s: once" % clue[0])
		check(clue[0] in player.notes_read, "%s: he writes it down" % clue[0])
		var piles := get_tree().get_nodes_in_group(&"ground_piles").filter(func(one: GroundPile) -> bool: return Iso.distance(one.global_position, at) < 1.0)
		check(piles.size() == 1, "%s: it is there" % clue[1])
		if piles.is_empty():
			continue
		var pile := piles[0] as GroundPile
		player.global_position = stand_before(pile.container)
		player.interactor.look = Iso.direction(player.global_position, pile.global_position)
		await seconds(0.2)
		player.interactor.refresh()
		check(player.interactor.focus == pile.container, "%s: and he can take it" % clue[1])
		check(not pile.container.get_subject().contains(tr("CONTAINER_SEARCHED")), "%s: nobody claims that he has searched it: %s" % [clue[1], pile.container.get_subject()])
		_home()


# --- traces ---------------------------------------------------------------------------------------------------------

func test_a_trail_leads_somewhere() -> void:
	await _start(Vector2(27.0, 27.0), true)
	main.weather.set_type(WeatherType.find(&"clear"), 30.0, true)
	var footprints := Footprints.find(self)
	var found := 0
	for number in 6:
		events.rng.seed = 40 + number
		var before := footprints.get_count()
		var piles := get_tree().get_nodes_in_group(&"ground_piles")
		if not events.let_happen(events.find_event(&"footprints")):
			continue
		found += 1
		var made := footprints.get_count() - before
		check(made >= EventWork.LEAST_PRINTS and made <= EventWork.MOST_PRINTS, "%d footprints" % made)
		var pile: GroundPile = null
		for one: GroundPile in get_tree().get_nodes_in_group(&"ground_piles"):
			if one not in piles:
				pile = one
		check(pile != null and not pile.container.get_grid().stacks.is_empty(), "somebody has lost something")
		if pile == null:
			continue
		check(Iso.distance(pile.global_position, player.global_position) > EventWork.UNSEEN_M, "not beside him")
		var way := NavigationServer2D.map_get_path(player.get_world_2d().navigation_map, player.global_position, pile.global_position, true)
		check(Iso.distance(way[-1], pile.global_position) < 0.6, "one can walk there")
		for i in range(before, footprints.get_count()):
			if events.work._is_in_picture(footprints.get_point(i)):
				check(false, "a footprint has appeared before his eyes")
				break
		check(events.work.count_finds() >= 2, "he will notice both")
		events.work.load_state([])
	check(found >= 4, "%d of 6 trails" % found)
	for _i in 40:
		events.work.run("trail", "lost footprints")
	check(events.work._count_lost() == EventWork.MOST_LOST, "nobody loses more as long as %d things wait" % events.work._count_lost())
	_pass(400.0)
	events.work.look_around()
	check(events.work._count_lost() == EventWork.MOST_LOST, "they still wait after days")
	check(not events.work.run("trail", "lost footprints"), "and then there is no such trail")


func test_a_trail_of_one_of_them() -> void:
	await _start(Vector2(27.0, 27.0), true)
	main.weather.set_type(WeatherType.find(&"clear"), 30.0, true)
	check(not events.let_happen(events.find_event(&"footprints_of_one")), "nobody is there who could have made one")
	for tile: Vector2 in [Vector2(6, 21), Vector2(45, 21), Vector2(8, 13), Vector2(21, 12)]:
		_add_walker(tile)
	var number := _zombies().size()
	var before := {}
	for zombie in _zombies():
		before[zombie] = zombie.global_position
	var works := 0
	for number_of_try in 10:
		events.rng.seed = 200 + number_of_try
		if works == 0 and events.let_happen(events.find_event(&"footprints_of_one")):
			works = number_of_try + 1
	check(works in [1, 2, 3], "now there is, at try %d" % works)
	var moved := _zombies().filter(func(zombie: Zombie) -> bool: return zombie.global_position != before[zombie])
	check(_zombies().size() == number and moved.size() == 1, "nobody has come out of nothing: %d moved" % moved.size())
	if not moved.is_empty():
		var one := moved[0] as Zombie
		check(not main.population.is_in_view(one.global_position, EventWork.UNSEEN_M), "and he has not seen it happen")


func test_a_door_stands_open() -> void:
	await _start(Vector2(34.0, 18.4), true)
	main.weather.set_type(WeatherType.find(&"clear"), 30.0, true)
	var home := main.sister.home
	var opened: Dictionary[Door, bool] = {}
	var was_open := {}
	for door: Door in get_tree().get_nodes_in_group(&"doors"):
		was_open[door] = door.is_open
	for number in 5:
		if number == 2:                            # now there is somebody who could go in
			for tile: Vector2 in [Vector2(30, 28), Vector2(16, 20), Vector2(44, 21.6)]:
				_add_walker(tile)
		events.rng.seed = 60 + number
		if not events.let_happen(events.find_event(&"open_door")):
			continue
		for door: Door in was_open:
			if door.is_open and not was_open[door]:
				was_open[door] = true
				opened[door] = true
				check(not door.is_locked and not door.is_sealed and door not in home.get_doors(), "%s was only shut" % door.entity_id)
				check(Iso.distance(door.get_centre(), player.global_position) >= EventWork.UNSEEN_M, "%s: not beside him" % door.entity_id)
				var heard: Array[String] = []
				_hear(heard)
				var before := player.global_position
				player.global_position = PathFollower.nearest_walkable(player, door.get_centre() + Vector2(0, 60))
				events.work.look_around()
				check(heard.any(func(key: String) -> bool: return key.begins_with("HIM_OPEN") or key.begins_with("HIM_LOST")) or main.story.book.said.has("HIM_OPEN_2"), "%s: he remembers that it was shut: %s" % [door.entity_id, heard])
				player.global_position = before
	check(opened.size() >= 2, "%d doors" % opened.size())
	var inside := get_tree().get_nodes_in_group(&"ground_piles").filter(func(pile: GroundPile) -> bool: return District.building_at(pile) != null).size() \
			+ _zombies().filter(func(zombie: Zombie) -> bool: return zombie.state_id == &"search").size()
	check(inside > 0, "and there is a reason for it")


# --- the others ----------------------------------------------------------------------------------------------------------

func test_a_herd_moves() -> void:
	await _start(Vector2(8.0, 21.0), true)
	var group: Array[Zombie] = []
	for i in 4:
		group.append(_add_walker(Vector2(34.0 + i * 1.4, 21.0)))
	var number := _zombies().size()
	var homes := group.map(func(zombie: Zombie) -> Vector2: return zombie.home)
	check(events.let_happen(events.find_event(&"herd")), "they set out")
	check(_zombies().size() == number, "nobody has been added")
	var changed := 0
	for i in group.size():
		changed += int(group[i].home.distance_to(homes[i]) > 32.0 and not main.population.is_protected(group[i].home))
	check(changed >= 2, "%d of them have a new place" % changed)
	var goal := group[0].home
	var before := Iso.distance(group[0].global_position, goal)
	await seconds(4.0)
	check(Iso.distance(group[0].global_position, goal) < before - 1.0, "and walk there")


func test_somebody_in_a_house() -> void:
	await _start(Vector2(27.0, 17.4), true)
	check(not events.let_happen(events.find_event(&"in_that_house")), "the houses are empty")
	var one := _add_walker(Vector2(30.0, 11.6))
	check(District.building_at(one) != null, "one of them stands in the shop")
	var played: Array[StringName] = []
	var listen := func(event: SoundEvent, _at: Vector2) -> void: played.append(event.id)
	Sounds.played.connect(listen)
	check(events.let_happen(events.find_event(&"in_that_house")) and one.state_id == &"search", "it has heard him")
	Sounds.played.disconnect(listen)
	check(&"container_metal" in played, "and he has heard it: %s" % [played])


func test_steps_in_the_block() -> void:
	await _start(WIDE_OPEN, true)
	var storeys := main.district.storeys
	for stairs: Stairs in get_tree().get_nodes_in_group(&"stairs"):
		stairs.clear()
	storeys.go_to(player, 1)
	await seconds(0.2)
	await remove_zombies(main)
	for at in [2, 3, 4]:
		storeys.get_state(at).zombies.clear()
	check(not events.let_happen(events.find_event(&"steps")), "nobody is there who could walk")
	check(not events.let_happen(events.find_event(&"behind_the_wall")), "nor behind a wall")
	storeys.go_to(player, 2)
	await seconds(0.2)
	await remove_zombies(main)
	var walker := _add_walker(Vector2.ZERO)
	walker.global_position = storeys.get_point(2, Vector2(6.0, 3.5))
	walker.reset_physics_interpolation()
	storeys.go_to(player, 1)
	await seconds(0.2)
	var heard: Array[String] = []
	_hear(heard)
	check(events.let_happen(events.find_event(&"steps")), "somebody is above him")
	check(heard.size() == 1 and heard[0].begins_with("HIM_ABOVE") and storeys.traffic.count() == 1, "he hears it, and it is on its way: %s" % [heard])
	var came := await wait_for(func() -> bool: return not _zombies().is_empty(), 40.0)
	check(came >= 0.0, "it comes down the stairs after %.1f s" % came)


func test_the_storm_pushes_in_a_window() -> void:
	await _start(WIDE_OPEN, true)
	main.district.storeys.go_to(player, 2)
	await seconds(0.2)
	var building := District.building_at(player)
	var whole := func() -> int:
		return get_tree().get_nodes_in_group(&"windows").filter(func(pane: WindowPane) -> bool: return building.is_ancestor_of(pane) and not pane.is_broken).size()
	var before: int = whole.call()
	check(events.let_happen(events.find_event(&"pane")) and whole.call() == before - 1, "one of %d is gone" % before)
	check(get_tree().get_nodes_in_group(&"windows").filter(func(pane: WindowPane) -> bool: return Storeys.level_of(pane, pane.get_centre()) == 0 and pane.is_broken).is_empty(), "and none of the houses below")


func test_a_lamp_comes_on() -> void:
	await _start(Vector2(24.0, 16.0), true)
	main.clock.minutes = 24.0 * 60.0 * 3 - 60.0
	await seconds(0.3)
	var drawn := _add_walker(Vector2(29.5, 21.5))
	var lamps := get_tree().get_nodes_in_group(&"street_lamps")
	check(lamps.size() >= 5 and lamps.all(func(lamp: StreetLamp) -> bool: return not lamp.is_lit and not lamp.is_processing()), "%d dark lamps cost nothing" % lamps.size())
	var lit: Array = []
	for number in 8:
		events.rng.seed = number
		events.work.run("lamp", "20 20")
		lit = lamps.filter(func(lamp: StreetLamp) -> bool: return lamp.is_lit)
		if lit.size() > 0 and Iso.distance((lit[0] as Node2D).global_position, drawn.global_position) < 18.0:
			break
		for lamp: StreetLamp in lit:
			lamp.burn(0.0)
	check(lit.size() == 1, "one is on")
	var lamp := lit[0] as StreetLamp
	await seconds(0.3)
	check(lamp.enabled and Sounds.has_loop(lamp), "it gives light, and hums")
	check(drawn.state_id == &"search", "they want to know what it is")
	var data := main.events.save_state()
	check(data.size() > 0 and lamp.save_state().minutes_left > 15.0, "it is kept")
	for _i in 50:
		main.clock.advance(GameClock.TICK_MINUTES)
	check(not lamp.is_lit and not lamp.is_processing() and not Sounds.has_loop(lamp), "after some minutes it goes out")


# --- saved games ------------------------------------------------------------------------------------------------------------

func test_it_is_all_remembered() -> void:
	await _start(WIDE_OPEN, true)
	events.let_happen(events.find_event(&"front_gathers"))
	events.let_happen(events.find_event(&"footprints"))
	events.work.run("lamp", "50 50")
	var lamp_id := ""
	for lamp: StreetLamp in get_tree().get_nodes_in_group(&"street_lamps"):
		if lamp.is_lit:
			lamp_id = EntityId.of(lamp)
	events._until_draw = 33.0
	var finds := events.work.count_finds()
	check(finds >= 2 and events.is_to_come(&"front_arrives") and not lamp_id.is_empty(), "there is something to remember")
	check(main.save_game(), "saved")
	var text := FileAccess.get_file_as_string(SaveFile.file_path())
	check(text.contains("front_arrives"), "it is in the file")
	check(main.load_game(), "loaded")
	events = main.events
	check(is_equal_approx(events._until_draw, 33.0) and events.is_to_come(&"front_arrives") and events.count(&"footprints") == 1, "what has happened, and what is to come")
	check(not events.can_happen(events.find_event(&"footprints"), Facts.of(events)), "it does not happen again because of that")
	check(events.work.count_finds() == finds, "what he has not found yet")
	var lit := get_tree().get_nodes_in_group(&"street_lamps").filter(func(lamp: StreetLamp) -> bool: return not lamp.is_queued_for_deletion() and lamp.is_lit)
	check(lit.size() == 1 and EntityId.of(lit[0] as Node) == lamp_id, "and the light")
	main.start_session(SandboxSettings.new())
	check(events.count(&"footprints") == 0 and events.work.count_finds() == 0 and not events.is_to_come(&"front_arrives") and events._until_draw >= events.peace_min, "a new world knows nothing of it")


func test_older_saves() -> void:
	for version: String in ["save_v1", "save_v2", "save_v3", "save_v3_story"]:
		var text := FileAccess.get_file_as_string("res://tests/data/%s.json" % version)
		var data: Dictionary = JSON.parse_string(text)
		check(not (data.get("world", {}) as Dictionary).has("events"), "%s knows nothing of events" % version)
		DirAccess.make_dir_recursive_absolute(SaveFile.directory)
		var file := FileAccess.open(SaveFile.file_path(), FileAccess.WRITE)
		file.store_string(text)
		file.close()
		main = await start_game(true)
		check(main.load_game() or main.player.is_alive(), "%s can be loaded" % version)
		check(main.events._until_draw >= main.events.peace_min and not main.events.is_paused, "%s: they begin, after a quiet time" % version)
		check(main.save_game(), "%s can be saved" % version)
		check((JSON.parse_string(FileAccess.get_file_as_string(SaveFile.file_path())).world as Dictionary).has("events"), "%s: now with them" % version)
		main.free()
		await get_tree().process_frame
