extends TestSuite
## Who comes after those who fell: how many, when, and where never.

const WALKER := "res://entities/zombie/walker.tres"
const STEP := 0.25


func after_each() -> void:
	SandboxSettings.active = SandboxSettings.new()
	SaveFile.delete()
	await super()


## A settlement at noon of the first day, with somebody who needs nothing, at `tile`.
func _begin(tile := Vector2(47.0, 31.4)) -> Main:
	SandboxSettings.active.needs_rate = 0.0
	SandboxSettings.active.cold = 0.0
	var main := await start_game()
	main.population.rng.seed = 1
	_stand(main, tile)
	return main


func _stand(main: Main, tile: Vector2) -> void:
	put(main.player, tile)
	main.camera.snap_to_target()
	main.camera.force_update_scroll()


## Time goes by for the population only, which is a lot faster than for the whole world.
## `seen` is called with everybody who came.
func _pass(main: Main, hours: float, seen := Callable()) -> int:
	var came := 0
	for _i in roundi(hours / STEP):
		main.clock.minutes += STEP * 60.0
		var zombie := main.population.look_around(STEP)
		if zombie != null:
			came += 1
			if seen.is_valid():
				seen.call(zombie)
	return came


func _get_zombies() -> Array[Zombie]:
	var result: Array[Zombie] = []
	result.assign(get_tree().get_nodes_in_group(&"zombies").filter(func(zombie: Node) -> bool: return not zombie.is_queued_for_deletion()))
	return result


func _kill(zombie: Zombie) -> void:
	zombie.receive_hit(100000.0, Vector2.ZERO, 0.1, null)


func _kill_all() -> void:
	for zombie in _get_zombies():
		_kill(zombie)


# --- how many -----------------------------------------------------------------------------------

func test_how_many_there_are() -> void:
	for case: Array in [[0.0, 0], [0.5, 5], [1.0, 12], [2.0, 21]]:
		SandboxSettings.active.zombie_amount = case[0]
		var main := await start_game()
		var at_start := main.population.count()
		check(at_start == case[1] and main.population.get_wanted() == at_start, "amount %.1f: %d at the start, %d wanted" % [case[0], at_start, main.population.get_wanted()])
		var before := 0
		for day in [1, 5, 10, 20, 60]:
			main.clock.minutes = (day - 0.5) * GameClock.MINUTES_PER_DAY
			var wanted := main.population.get_wanted()
			check(wanted >= before and wanted <= ceili(at_start * main.population.config.most_growth), "day %d: %d" % [day, wanted])
			before = wanted
		check(before > at_start or at_start == 0, "more and more of them, but slowly: %d on day 60" % before)
		main.free()


func test_the_maximum_can_be_set() -> void:
	SandboxSettings.active.zombie_maximum = 7
	var main := await _begin()
	check(main.population.count() == 7, "a game starts with %d" % main.population.count())
	_pass(main, 24.0 * 20.0)
	check(main.population.count() == 7 and main.population.get_wanted() == 7, "after 20 days there are %d" % main.population.count())
	_kill(_get_zombies()[0])
	_kill(_get_zombies()[0])
	SandboxSettings.active.zombie_maximum = 5
	check(main.population.let_in() == null, "nobody beyond it, whoever asks")
	var rules := SandboxSettings.from_dict(JSON.parse_string(JSON.stringify(SandboxSettings.active.to_dict())))
	check(rules.zombie_maximum == 5 and SandboxSettings.from_dict({}).zombie_maximum == SandboxSettings.new().zombie_maximum, "saved with the game, and older games get the usual one")
	check(SandboxSettings.from_dict({zombie_maximum = 9000}).zombie_maximum == 200 and SandboxSettings.from_dict({zombie_maximum = -3}).zombie_maximum == 0, "within reason")


# --- when -----------------------------------------------------------------------------------------

func test_they_come_back_one_by_one() -> void:
	var main := await _begin()
	var all := main.population.count()
	var days: Array[float] = []
	days.resize(9)
	const RUNS := 8
	for run in RUNS:
		main.clock.minutes = 11.0 * 60.0
		main.population.load_state({})
		main.population.rng.seed = 40 + run
		_kill_all()
		await get_tree().process_frame
		check(main.population.count() == 0, "all of them are dead")
		var first_day := _pass(main, 24.0)
		check(first_day < all, "a day later not all have come: %d of %d" % [first_day, all])
		var last := [-INF]
		for day in range(1, 9):
			days[day] += main.population.count() / float(RUNS)
			_pass(main, 24.0, func(_zombie: Zombie) -> void:
				check(main.clock.minutes - last[0] >= main.population.config.least_gap_hours * 60.0 - 0.01, "one at a time: %.0f minutes" % (main.clock.minutes - last[0]))
				last[0] = main.clock.minutes)
		days[0] = maxf(days[0], main.population.count())
	print("        after everybody has been killed, of %d: %s" % [all, ", ".join(range(1, 9).map(func(day: int) -> String: return "day %d %.1f" % [day, days[day]]))])
	for day in range(2, 9):
		check(days[day] >= days[day - 1], "more every day")
	check(days[1] > all * 0.5 and days[1] < all * 0.85, "whoever kills them all has done something for a day: %.1f" % days[1])
	check(days[2] > all * 0.75 and days[8] > all, "but not for a week: they were almost gone for good in 0.7.7")
	check(days[0] <= ceili(all * 1.6), "never too many: %d" % days[0])


func test_nobody_comes_when_nobody_is_missing() -> void:
	var main := await _begin()
	check(_pass(main, 12.0) == 0, "as many as there should be")
	main.population.is_paused = true
	_kill_all()
	check(_pass(main, 200.0) == 0, "nor while it is switched off")


func test_the_clock_brings_them() -> void:
	SandboxSettings.active.zombie_amount = 0.5
	var main := await _begin()
	_kill_all()
	await get_tree().process_frame
	var came: Array[Zombie] = []
	main.population.arrived.connect(func(zombie: Zombie) -> void: came.append(zombie))
	for zombie in _get_zombies():
		zombie.queue_free()
	main.clock.advance(5.0 * GameClock.MINUTES_PER_DAY)
	check(came.size() >= 1 and came.size() <= 8, "%d came in five days" % came.size())


func test_nobody_joins_a_hunt() -> void:
	var main := await _begin(Vector2(20.0, 20.5))
	_kill_all()
	await get_tree().process_frame
	main.clock.minutes += 100.0 * 60.0
	var hunter := main.spawn_zombie(main.player.global_position + Iso.to_screen(Vector2(9.0, 0.0)), load(WALKER))
	hunter.set_physics_process(false)
	hunter.change_state(&"chase")
	check(_pass(main, 100.0) == 0, "not while somebody is after him")
	hunter.change_state(&"idle")
	check(_pass(main, 100.0) > 0, "but afterwards")


# --- where ----------------------------------------------------------------------------------------

func test_every_place_is_sound() -> void:
	var main := await start_game()
	var map := main.player.get_world_2d().navigation_map
	var kinds := {edge = 0, street = 0, house = 0}
	for point in main.district.get_spawn_points():
		var at := point.global_position
		check(Iso.distance(at, PathFollower.nearest_walkable(main.player, at)) < 0.05, "%s stands inside something" % point.entity_id)
		var path := NavigationServer2D.map_get_path(map, main.player.global_position, at, true)
		check(not path.is_empty() and Iso.distance(path[-1], at) < 0.2, "no way from %s" % point.entity_id)
		if not point.is_start:
			check(not main.population.is_protected(at), "%s is too close to the house" % point.entity_id)
		kinds["house" if District.building_at_point(main, at) != null else "edge" if main.district.is_at_edge(at) else "street"] += 1
	check(kinds.edge >= 10 and kinds.street >= 15 and kinds.house >= 8, "places of every kind: %s" % kinds)


## Days of killing and coming back, with the player here and there.
func test_never_unfair() -> void:
	var main := await _begin()
	for door: Door in get_tree().get_nodes_in_group(&"doors"):
		if not main.sister.home.building.is_ancestor_of(door):
			door.unlock()
			door.is_open = true                  # as many places as possible
	var config := main.population.config
	var home := Home.find(self)
	var least := [INF]
	var came := 0
	var where := {}
	for tile: Vector2 in [Vector2(47.0, 31.4), Vector2(52.6, 32.6), Vector2(47.0, 22.0), Vector2(20.0, 20.5), Vector2(9.5, 9.0), Vector2(33.0, 8.4), Vector2(25.0, 30.0), Vector2(48.0, 6.0), Vector2(6.0, 33.2)]:
		_stand(main, tile)
		await get_tree().physics_frame
		main.clock.minutes += 48.0 * 60.0
		_kill_all()
		await get_tree().process_frame
		main.clock.minutes += 40.0 * 60.0
		var before: Array[Vector2] = []
		came += _pass(main, 150.0, func(zombie: Zombie) -> void:
			var at := zombie.global_position
			var distance := Iso.distance(at, main.player.global_position)
			var on_screen := main.get_viewport().get_visible_rect().has_point(main.get_viewport().get_canvas_transform() * at)
			var query := PhysicsRayQueryParameters2D.create(main.player.global_position, at, CollisionLayers.SIGHT)
			var is_seen := main.player.get_world_2d().direct_space_state.intersect_ray(query).is_empty()
			least[0] = minf(least[0], distance)
			check(distance >= config.keep_away_m and not on_screen, "%.1f m away, on the screen: %s" % [distance, on_screen])
			check(distance > config.sight_m or not is_seen, "in plain sight, %.1f m away" % distance)
			check(not home.is_inside(at) and not home.is_in_yard(at) and Iso.distance(at, home.get_centre()) >= config.home_m, "at the house: %s" % Iso.screen_to_tile(at))
			check(before.filter(func(other: Vector2) -> bool: return Iso.distance(other, at) < config.crowd_m).size() < config.crowd, "one more in a crowd")
			var building := District.building_at(zombie)
			check(building == null or not building.is_closed, "in somebody's house")
			var kind := "house" if building != null else "edge" if main.district.is_at_edge(at) else "street"
			where[kind] = where.get(kind, 0) + 1
			before.append(at))
	print("        %d came, the closest %.1f m away: %s" % [came, least[0], where])
	check(came > 60 and where.size() == 3, "from everywhere: %s" % where)


## Whoever zooms out as far as possible does not see anybody appear either.
func test_the_whole_screen_counts() -> void:
	var main := await _begin(Vector2(25.0, 22.0))
	for _i in 6:
		main.camera.step_zoom(-1)
	await seconds(0.1)
	main.camera.snap_to_target()
	main.camera.force_update_scroll()
	var view := main.get_viewport()
	var corners := 0
	for corner: Vector2 in [Vector2(0.02, 0.02), Vector2(0.98, 0.02), Vector2(0.98, 0.98), Vector2(0.02, 0.98), Vector2(0.5, 0.01)]:
		var at: Vector2 = view.get_canvas_transform().affine_inverse() * (view.get_visible_rect().size * corner)
		corners += int(main.population.is_in_view(at, 0.0))
	check(corners == 5, "%d of 5 corners" % corners)
	var in_the_open := main.player.global_position + Iso.to_screen(Vector2(0.0, 34.0))
	check(main.population.is_in_view(in_the_open, 26.0) == main.player.get_world_2d().direct_space_state.intersect_ray(
			PhysicsRayQueryParameters2D.create(main.player.global_position, in_the_open, CollisionLayers.SIGHT)).is_empty(), "down the street only what is behind something")


func test_cleared_places_stay_quiet() -> void:
	var main := await _begin(Vector2(48.0, 6.0))
	var config := main.population.config
	var cleared := Iso.tile_to_screen(Vector2(14.5, 20.6))
	var near := func(at: Vector2) -> bool: return Iso.distance(at, cleared) < config.quiet_m
	var soon := [0]
	var by_day := [0, 0, 0, 0, 0, 0]
	var elsewhere := [0]
	for run in 30:
		main.population.load_state({})
		main.population.rng.seed = 100 + run
		for zombie in _get_zombies():
			zombie.free()
		var fell := main.spawn_zombie(cleared, load(WALKER))
		_kill(fell)
		var from := main.clock.minutes
		check(main.population.get_openness(cleared) == 0.0, "just cleared")
		_pass(main, 24.0 * 6.0, func(zombie: Zombie) -> void:
			var hours := (main.clock.minutes - from) / 60.0
			if near.call(zombie.global_position):
				by_day[mini(int(hours / 24.0), 5)] += 1
				soon[0] += int(hours < config.quiet_hours)
			else:
				elsewhere[0] += 1
			# They come and go, so that it is about the place and not about how many there are.
			zombie.free())
	print("        around a cleared place, by day: %s; elsewhere %d" % [by_day, elsewhere[0]])
	check(soon[0] == 0, "nobody for %.0f hours" % config.quiet_hours)
	check(by_day[1] + by_day[2] < by_day[3] + by_day[4] and by_day[5] > 0, "then more by the day: %s" % [by_day])
	check(is_equal_approx(main.population.get_openness(cleared), 1.0) and (SessionState.capture(main).world.population.fallen as Array).is_empty(), "and it is a place like any other")


## Those who come from outside know nothing of what happened by the road.
func test_the_edges_are_always_open() -> void:
	var main := await _begin(Vector2(48.0, 6.0))
	var edges := main.district.get_spawn_points().filter(func(point: SpawnPoint) -> bool: return main.district.is_at_edge(point.global_position))
	check(edges.size() >= 6, "%d ways in" % edges.size())
	for zombie in _get_zombies():
		zombie.free()
	for point: SpawnPoint in edges:
		_kill(main.spawn_zombie(point.global_position, load(WALKER)))
	await get_tree().process_frame
	var open := edges.filter(func(point: SpawnPoint) -> bool: return main.population.get_chance(point.global_position) > 0.5)
	check(open.size() >= edges.size() / 2, "%d of %d although somebody fell at every one" % [open.size(), edges.size()])


## Nobody stays in one street for ever: they go on foot, and never to his house.
func test_they_move_on() -> void:
	var main := await _begin(Vector2(48.0, 6.0))
	var before := {}
	for zombie in _get_zombies():
		before[zombie] = [zombie.home, zombie.global_position]
	for _i in 48:
		main.population._move_on(STEP)
	var moved := 0
	for zombie: Zombie in before:
		check(zombie.global_position == before[zombie][1], "not by magic")
		if zombie.home != before[zombie][0]:
			moved += 1
			check(not main.population.is_protected(zombie.home), "not to his house")
	check(moved >= before.size() * 0.5, "%d of %d have somewhere to go after twelve hours" % [moved, before.size()])
	for zombie: Zombie in before:
		zombie.change_state(&"chase")
		before[zombie] = zombie.home
	for _i in 48:
		main.population._move_on(STEP)
	check(before.keys().all(func(zombie: Zombie) -> bool: return zombie.home == before[zombie]), "whoever is after somebody has other things to do")


func test_a_house_with_its_doors_shut_stays_empty() -> void:
	var main := await _begin(Vector2(48.0, 6.0))
	await remove_zombies(main)
	main.population.is_paused = false
	var shop := main.district.find_child("CornerShop", true, false) as Building
	var inside := Iso.tile_to_screen(Vector2(30.6, 13.8))
	var doors := shop.find_children("*", "Door", true, false)
	for door: Door in doors:
		door.is_open = false
	check(main.population.get_chance(inside) == 0.0, "nobody gets in")
	var front := doors.filter(func(door: Door) -> bool: return not door.is_locked)[0] as Door
	front.is_open = true
	check(main.population.get_chance(inside) > 0.0, "through an open door they do")
	front.is_open = false
	front.receive_hit(100000.0, null)
	check(front.is_broken, "it is in pieces")
	check(main.population.get_chance(inside) > 0.0, "or through a broken one")


## Whoever comes along the road does not stop at the end of the map.
func test_they_walk_in() -> void:
	SandboxSettings.active.day_minutes = 1440.0
	var main := await _begin(Vector2(48.0, 6.0))
	await remove_zombies(main)
	main.population.is_paused = false
	var walkers: Array[Zombie] = []
	for _i in 60:
		main.clock.minutes += 120.0
		var zombie := main.population.let_in()
		if zombie != null and main.district.is_at_edge(zombie.global_position) and walkers.size() < 6:
			walkers.append(zombie)
			check(not main.district.is_at_edge(zombie.home), "on the way to %s" % Iso.screen_to_tile(zombie.home))
		elif zombie != null:
			zombie.free()
	check(walkers.size() >= 4, "%d from outside" % walkers.size())
	var before := walkers.map(func(zombie: Zombie) -> float: return Iso.distance(zombie.global_position, zombie.home))
	await seconds(45.0)
	var closer := 0
	for i in walkers.size():
		closer += int(Iso.distance(walkers[i].global_position, walkers[i].home) < maxf(before[i] - 5.0, 8.0))
	check(closer >= walkers.size() - 1, "%d of %d are on their way" % [closer, walkers.size()])


## The one who is sent to the house was set down before the gate, wherever the player was.
func test_visitors_do_not_appear_before_his_eyes() -> void:
	var main := await start_story()
	put(main.player, Vector2(52.6, 32.6))
	main.camera.snap_to_target()
	var home := main.sister.home
	main.clock.minutes = 36.0 * 60.0
	var far := main.spawn_zombie(PathFollower.nearest_walkable(main.player, Iso.tile_to_screen(Vector2(33.0, 21.0))), load(WALKER))
	await seconds(0.1)
	var from := far.global_position
	for _i in 10:
		check(main.home_watch.send() == far and Iso.distance(far.global_position, from) < 0.5, "it walks: %.1f m from where it was" % Iso.distance(far.global_position, from))
	check(far.state_id == &"search" and Iso.distance(far.perception.lead, home.get_centre()) < 0.1, "to the house")
	var start := Iso.distance(from, home.get_centre())
	await seconds(12.0)
	check(Iso.distance(far.global_position, home.get_centre()) < start - 5.0, "and gets closer: %.1f of %.1f m" % [Iso.distance(far.global_position, home.get_centre()), start])
	put(main.player, Vector2(4.0, 20.0))
	main.camera.snap_to_target()
	main.camera.force_update_scroll()
	far.global_position = from
	check(main.home_watch.send() == far and Iso.distance(far.global_position, home.get_centre()) < Shelter.VISIT_TO_M + 1.0, "with nobody to see it, it is quicker")


func test_nobody_wanders_into_the_yard_overnight() -> void:
	var main := await _begin()
	await remove_zombies(main)
	var home := Home.find(self)
	var moved := 0
	for i in 60:
		var zombie := main.spawn_zombie(PathFollower.nearest_walkable(main.player, Iso.tile_to_screen(Vector2(36.0 + i % 5, 20.0 + i % 4))), load(WALKER), StringName("sleeper%d" % i))
		zombie.home = home.get_centre() + Iso.to_screen(Vector2(6.0, 0.0))
		var from := zombie.global_position
		zombie.pass_time(9.0, main.player.global_position)
		moved += int(zombie.global_position != from)
		check(zombie.global_position == from or not (main.population.is_protected(zombie.global_position) or main.population.is_in_view(zombie.global_position, 16.0)), "not at the house: %s" % Iso.screen_to_tile(zombie.global_position))
		zombie.free()
	check(moved > 0, "%d of 60 went somewhere" % moved)


# --- bodies ---------------------------------------------------------------------------------------

func test_the_snow_covers_them() -> void:
	var main := await _begin(Vector2(48.0, 6.0))
	await remove_zombies(main)
	var bodies: Array[Corpse] = []
	for tile: Vector2 in [Vector2(14.5, 20.6), Vector2(16.0, 20.6), Vector2(18.0, 20.6), Vector2(49.6, 6.6)]:
		_kill(main.spawn_zombie(Iso.tile_to_screen(tile), load(WALKER)))
	await get_tree().process_frame
	bodies.assign(get_tree().get_nodes_in_group(&"corpses"))
	check(bodies.size() == 4, "four of them")
	bodies[1].container.get_grid().restore([])
	bodies[1].container.get_grid().add(ItemDatabase.make(&"axe"))
	bodies[2].container.get_grid().restore([])
	var untouched := bodies[0]
	var used := bodies[1]
	var searched := bodies[2]
	var close := bodies[3]
	_pass(main, main.population.config.lie_hours - 1.0)
	check(not untouched.is_queued_for_deletion(), "they lie there for days")
	_pass(main, 2.0)
	check(untouched.is_queued_for_deletion() and searched.is_queued_for_deletion(), "then the snow has covered them")
	check(not used.is_queued_for_deletion(), "not what somebody put away")
	check(not close.is_queued_for_deletion(), "and not before his eyes")
	await get_tree().process_frame
	for i in 40:
		_kill(main.spawn_zombie(Iso.tile_to_screen(Vector2(4.0 + i % 10, 20.0 + i / 10)), load(WALKER)))
	await get_tree().process_frame
	_pass(main, main.population.config.least_lie_hours + 1.0)
	await get_tree().process_frame
	var left := get_tree().get_node_count_in_group(&"corpses")
	check(left == main.population.config.most_corpses, "after a battle the oldest go sooner: %d" % left)


func test_an_emptied_one_is_gone_the_next_day() -> void:
	var main := await _begin(Vector2(48.0, 6.0))
	await remove_zombies(main)
	for tile: Vector2 in [Vector2(14.5, 20.6), Vector2(16.0, 20.6), Vector2(18.0, 20.6), Vector2(20.0, 20.6), Vector2(49.0, 6.4), Vector2(53.0, 6.4)]:
		_kill(main.spawn_zombie(Iso.tile_to_screen(tile), load(WALKER)))
	await get_tree().process_frame
	var bodies: Array[Corpse] = []
	bodies.assign(get_tree().get_nodes_in_group(&"corpses"))
	var emptied := bodies[0]
	var used := bodies[1]
	var untouched := bodies[2]
	var late := bodies[3]
	var at_his_feet := bodies[4]
	var seen := bodies[5]
	for body: Corpse in [emptied, used, at_his_feet, seen]:
		body.container.get_grid().restore([])
	used.container.get_grid().add(ItemDatabase.make(&"rag"))
	main.clock.minutes = 20.0 * 60.0
	_pass(main, 8.5)                                # half past four
	late.container.get_grid().restore([])
	check(not emptied.is_queued_for_deletion(), "it lies there for the rest of the day")
	_pass(main, 1.0)
	check(emptied.is_queued_for_deletion(), "gone the next day")
	check(not used.is_queued_for_deletion(), "not as long as there is something in it")
	check(not untouched.is_queued_for_deletion(), "nor one nobody has searched")
	check(not late.is_queued_for_deletion(), "nor one he emptied just now")
	check(at_his_feet.is_in_group(&"corpses") and at_his_feet.container.enabled, "nor the one he is standing over")
	check(not seen.is_queued_for_deletion() and not seen.is_in_group(&"corpses") and not seen.container.enabled, "before his eyes it fades away")
	used.container.get_grid().restore([])
	_pass(main, 0.5)
	check(used.emptied > emptied.emptied, "it counts from when the last thing was taken")
	await seconds(Corpse.FADE_SECONDS + 0.5)
	check(not is_instance_valid(seen), "and then it is gone")
	main.player.rest.is_asleep = true
	_pass(main, 0.5)
	check(not at_his_feet.is_in_group(&"corpses"), "nobody wakes up beside it")
	main.player.rest.is_asleep = false
	main.clock.minutes = 52.0 * 60.0
	_pass(main, 1.5)
	check(late.is_queued_for_deletion() and used.is_queued_for_deletion(), "the others a day later")


func test_the_day_after() -> void:
	for pair: Array in [[10.0, 29.0], [23.5, 29.0], [25.0, 29.0], [28.5, 53.0], [29.5, 53.0], [36.0, 53.0]]:
		check(is_equal_approx(Corpse.get_dawn_after((pair[0] + Corpse.REST_HOURS) * 60.0), pair[1] * 60.0), "emptied at %.1f, gone at %.1f" % pair)


func test_emptied_ones_are_saved() -> void:
	var main := await _begin(Vector2(48.0, 6.0))
	await remove_zombies(main)
	for tile: Vector2 in [Vector2(14.5, 20.6), Vector2(18.0, 20.6)]:
		_kill(main.spawn_zombie(Iso.tile_to_screen(tile), load(WALKER)))
	await get_tree().process_frame
	var body := get_tree().get_first_node_in_group(&"corpses") as Corpse
	var id := String(body.entity_id)
	body.container.get_grid().restore([])
	var place := SessionState.capture_place(0, main)
	check(place.corpses[id].emptied == snappedf(main.clock.minutes, 0.01), "when it was emptied is written down")
	check(place.corpses.values().filter(func(state: Dictionary) -> bool: return state.has("emptied")).size() == 1, "only of that one")
	for node in get_tree().get_nodes_in_group(&"corpses"):
		node.free()
	SessionState._restore_things(0, place, main)
	check(_find_corpse(id) != null and is_equal_approx(_find_corpse(id).emptied, place.corpses[id].emptied), "the same day it is still there")
	for node in get_tree().get_nodes_in_group(&"corpses"):
		node.free()
	main.clock.minutes += 24.0 * 60.0
	SessionState._restore_things(0, place, main)
	check(_find_corpse(id) == null, "whoever comes back a day later does not find it")
	check(get_tree().get_nodes_in_group(&"corpses").filter(func(one: Node) -> bool: return not one.is_queued_for_deletion()).size() == 1, "but the other one")
	place.corpses[id].erase("emptied")               # from before 0.8.1.1
	for node in get_tree().get_nodes_in_group(&"corpses"):
		node.free()
	SessionState._restore_things(0, place, main)
	check(_find_corpse(id) != null, "an older game does not know since when")
	_pass(main, 24.0)
	check(_find_corpse(id) == null, "and a day later it is gone there, too")


func _find_corpse(id: String) -> Corpse:
	for body: Corpse in get_tree().get_nodes_in_group(&"corpses"):
		if String(body.entity_id) == id and not body.is_queued_for_deletion():
			return body
	return null


# --- saved games -------------------------------------------------------------------------------------

func test_the_population_is_saved() -> void:
	var main := await _begin(Vector2(48.0, 6.0))
	var place := _get_zombies()[0].global_position
	for zombie: Zombie in _get_zombies().slice(0, 6):
		_kill(zombie)
	await get_tree().process_frame
	_pass(main, 26.0)
	var alive := main.population.count()
	var openness := main.population.get_openness(place)
	check(openness > 0.0 and openness < 1.0, "half forgotten: %.2f" % openness)
	var before: Dictionary = JSON.parse_string(JSON.stringify(SessionState.capture(main)))
	main.start_session(SandboxSettings.from_dict(before.settings), before)
	check(main.population.count() == alive, "nobody comes with the loading: %d, %d" % [main.population.count(), alive])
	check_near(main.population.get_openness(place), openness, 0.01, "places are as quiet as before")
	var after: Dictionary = JSON.parse_string(JSON.stringify(SessionState.capture(main)))
	check(before.world.population == after.world.population and before.corpses == after.corpses, "the same again")


## Whoever clears his neighbourhood every day for a week, and sleeps, saves and loads in between, is
## never rid of them, and never overrun either. Loading neither brings nor takes anybody.
func test_a_week_of_clearing_and_saving() -> void:
	const KILLS := 8
	var main := await _begin()
	var mornings: Array[int] = []
	var near: Array[int] = []
	for day in range(1, 8):
		var all := _get_zombies()
		mornings.append(all.size())
		near.append(all.filter(func(zombie: Zombie) -> bool: return Iso.distance(zombie.global_position, main.player.global_position) < 40.0).size())
		all.sort_custom(func(a: Zombie, b: Zombie) -> bool: return Iso.distance(a.global_position, main.player.global_position) < Iso.distance(b.global_position, main.player.global_position))
		for zombie in all.slice(0, KILLS):
			_kill(zombie)
		await get_tree().process_frame
		_pass(main, 24.0)
		var saved: Dictionary = JSON.parse_string(JSON.stringify(SessionState.capture(main)))
		var number := main.population.count()
		main.start_session(SandboxSettings.from_dict(saved.settings), saved)
		await get_tree().physics_frame
		check(main.population.count() == number, "day %d: loading changes nobody: %d, %d" % [day, number, main.population.count()])
	print("        eight killed every day, mornings: %s, within 40 m of home: %s" % [mornings, near])
	for day in range(2, 8):
		check(mornings[day - 1] >= mornings[0] * 0.5, "day %d: they are there again: %d" % [day, mornings[day - 1]])
		check(mornings[day - 1] <= main.population.get_wanted() * 1.6, "day %d: and not too many: %d" % [day, mornings[day - 1]])
	check(near.slice(1).all(func(number: int) -> bool: return number > 0), "every day some near home: %s" % [near])


## The bodies are gone one day, and those who died there must not stand there again after loading.
func test_the_dead_stay_dead() -> void:
	var main := await _begin(Vector2(48.0, 6.0))
	_kill_all()
	await get_tree().process_frame
	main.population.is_paused = true
	_pass(main, 80.0)
	_stand(main, Vector2(9.5, 9.0))              # those he could have seen go as soon as he is somewhere else
	_pass(main, 1.0)
	await get_tree().process_frame
	check(get_tree().get_node_count_in_group(&"corpses") == 0, "nothing to be seen of them")
	var data: Dictionary = JSON.parse_string(JSON.stringify(SessionState.capture(main)))
	main.start_session(SandboxSettings.from_dict(data.settings), data)
	check(main.population.count() == 0, "%d are back" % main.population.count())


## A game from before: the living and the dead as they were, what is new in the settlement comes on top.
func test_games_from_before_it() -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tests/data/save_v3.json"))
	check(not data.world.has("population") and not data.settings.has("zombie_maximum"), "the kept save knows nothing about it")
	var saved: int = data.zombies.size()
	SaveFile.write(data)
	var main := await start_game()
	check(main.load_game(), "it loads")
	var added := main.population.count() - saved
	check(added >= 0 and added <= 2, "%d more than the %d in the save" % [added, saved])
	for zombie in _get_zombies():
		if not data.zombies.has(String(zombie.entity_id)):
			check(Iso.distance(zombie.global_position, main.player.global_position) > main.population.config.keep_away_m, "%s is not beside him" % zombie.entity_id)
	for corpse: Corpse in get_tree().get_nodes_in_group(&"corpses"):
		check_near(corpse.since, main.clock.minutes, 1.0, "their time starts now")
		check(main.population.get_openness(corpse.global_position) == 0.0, "and nobody comes there soon")
	main.player.needs.rate = 0.0
	var count := main.population.count()
	var again: Dictionary = JSON.parse_string(JSON.stringify(SessionState.capture(main)))
	main.start_session(SandboxSettings.from_dict(again.settings), again)
	check(main.population.count() == count, "and once more without anybody new")


# --- cost ----------------------------------------------------------------------------------------------

func test_it_costs_next_to_nothing() -> void:
	SandboxSettings.active.zombie_maximum = 200
	var main := await _begin(Vector2(20.0, 20.5))
	for i in 150:
		main.spawn_zombie(Iso.tile_to_screen(Vector2(2.0 + i % 50, 19.0 + i / 50)), load(WALKER))
	for i in 60:
		_kill(main.spawn_zombie(Iso.tile_to_screen(Vector2(2.0 + i % 50, 22.0)), load(WALKER)))
	await get_tree().process_frame
	var began := Time.get_ticks_usec()
	const TIMES := 40
	for _i in TIMES:
		main.population.look_around(0.0)
	var idle := (Time.get_ticks_usec() - began) / 1000.0 / TIMES
	began = Time.get_ticks_usec()
	for _i in TIMES:
		for point in main.district.get_spawn_points():
			main.population.get_chance(point.global_position)
	var choosing := (Time.get_ticks_usec() - began) / 1000.0 / TIMES
	print("        with %d zombies: a look around %.2f ms, choosing a place %.2f ms, once in %.0f s" % [main.population.count(), idle, choosing, Population.LOOK_MINUTES / main.clock.get_speed()])
	check(idle < 4.0 and choosing < 16.0, "%.2f ms, %.2f ms" % [idle, choosing])


## Somebody who is after him, or right before his eyes, has not suddenly set out for the house.
func test_a_visitor_is_somebody_with_nothing_better_to_do() -> void:
	var main := await start_story()
	var home := main.sister.home
	main.clock.minutes = 36.0 * 60.0
	put(main.player, Vector2(33.0, 21.0))
	main.camera.snap_to_target()
	main.camera.force_update_scroll()
	var near := main.spawn_zombie(PathFollower.nearest_walkable(main.player, main.player.global_position + Iso.to_screen(Vector2(4.0, 0.0))), load(WALKER))
	await seconds(0.1)
	var from := near.global_position
	for i in 10:
		main.home_watch.send()
		check(Iso.distance(near.global_position, from) < 0.5, "it does not vanish before his eyes")
	near.perception.alert(main.player.global_position)
	near.change_state(&"chase")
	check(main.home_watch.send() == null and near.state_id == &"chase", "a hunter goes on hunting: %s" % near.state_id)
