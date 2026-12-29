extends TestSuite
## Tiredness, load and wounds; sleeping and waiting.


func after_each() -> void:
	SandboxSettings.active = SandboxSettings.new()
	await super()


# --- tiredness ----------------------------------------------------------------------------------

func test_a_day_makes_tired() -> void:
	var player := add_player()
	await seconds(0.1)
	var notices: Array[RestComponent.Stage] = []
	player.rest.stage_changed.connect(func(stage: RestComponent.Stage) -> void: notices.append(stage))
	for _i in 2 * 60 * 12:
		player.rest.stay_awake(0.5)
	check(player.rest.stage == RestComponent.Stage.RESTED, "fit after 12 idle hours: %.0f" % player.rest.value)
	for _i in 2 * 60 * 3:
		player.rest.stay_awake(0.5)
	check(player.rest.stage == RestComponent.Stage.TIRED, "tired after 15: %.0f" % player.rest.value)
	for _i in 2 * 60 * 6:
		player.rest.stay_awake(0.5)
	check(player.rest.value == 0.0 and notices == [RestComponent.Stage.TIRED, RestComponent.Stage.WORN_OUT], "worn out after 21: %s" % [notices])
	player.rest.rate = 0.0
	player.rest.set_value(50.0)
	player.rest.stay_awake(600.0)
	check(player.rest.value == 50.0, "can be switched off with hunger")


func test_exertion_makes_tired_sooner() -> void:
	var player := add_player()
	await seconds(0.1)
	player.rest.stay_awake(60.0)
	var idle := 100.0 - player.rest.value
	player.rest.set_value(100.0)
	for _i in 20:
		player.stamina.current = 100.0
		player.stamina.spend(60.0)
	player.rest.stay_awake(60.0)
	check_near(100.0 - player.rest.value, idle + 1200.0 * player.rest.per_stamina, 0.01, "an hour of hard work")
	player.stamina.current = 10.0
	player.stamina.spend(5000.0)
	check(player.stamina.take_spent() == 10.0, "only what was really there counts")


func test_what_tiredness_does() -> void:
	var player := add_player()
	await seconds(0.1)
	player.rest.set_value(40.0)
	check(player.stamina.limit == 1.0 and player.rest.get_speed_factor() == 1.0, "nothing at first")
	player.rest.set_value(0.0)
	check_near(player.stamina.current, 55.0, 0.01, "less stamina")
	await seconds(3.0)
	check_near(player.stamina.current, 55.0, 0.01, "and no more to be had")
	check_near(player.stamina.regen_multiplier, 0.5, 0.01, "slower to come back")
	check_near(player.rest.get_speed_factor(), 0.85, 0.001, "slow")
	player.stamina.spend(1000.0)
	check(player.stamina.is_exhausted, "out of breath")
	var took := await wait_for(func() -> bool: return not player.stamina.is_exhausted, 10.0)
	check(took > 0.0, "one can still catch one's breath")
	player.rest.set_value(100.0)
	await seconds(9.0)
	check(player.stamina.current == 100.0, "all there again after resting")


func test_tea_keeps_awake() -> void:
	var player := add_player()
	await seconds(0.1)
	player.rest.set_value(30.0)
	player.inventory.grid.add(ItemDatabase.make(&"milk_tea"))
	player.item_use.start(player.inventory.grid.stacks[0], player.inventory.grid)
	await seconds(2.0)
	check(player.rest.value > 36.0, "tea helps a little: %.0f" % player.rest.value)
	check("+8" in ItemDatabase.get_item(&"milk_tea").find(ConsumableProperties).describe()[-1], "and says so")


# --- load, wounds, hunger ----------------------------------------------------------------------------

func test_a_heavy_load_makes_running_expensive() -> void:
	var player := add_player()
	await seconds(0.1)
	check(player.get_load_effort() == 1.0, "nothing to carry")
	player.inventory.grid.add(ItemDatabase.make(&"canned_beef", 3))
	for case: Array in [[0.5, 1.0], [0.8, 1.4], [1.0, 1.8]]:
		player.inventory.grid.capacity_kg = player.inventory.grid.get_weight() / case[0]
		check_near(player.get_load_effort(), case[1], 0.02, "carrying %.0f %% of what is possible" % (case[0] * 100.0))
	check(player.get_load_factor() < 0.65, "and walking slow: %.2f" % player.get_load_factor())


func test_the_badly_wounded_limp() -> void:
	var player := add_player()
	await seconds(0.1)
	player.health.take_damage(60.0)
	check(not player.is_limping() and player.get_speed_factor() == 1.0, "40 points: still on their feet")
	player.health.take_damage(25.0)
	check(player.is_limping(), "15 points")
	check_near(player.get_speed_factor(), 0.875, 0.001, "slower")
	player.health.heal(30.0)
	check(not player.is_limping(), "until it is looked after")


func test_the_hungry_freeze_sooner() -> void:
	var player := add_player()
	await seconds(0.1)
	player.body_temperature.feel()
	var fed := player.body_temperature.deficit
	player.needs.set_values(0.0, 100.0)
	player.body_temperature.feel()
	check_near(player.body_temperature.deficit - fed, player.body_temperature.hungry_chills, 0.01, "an empty stomach")


## One word each when it begins, none when it gets better.
func test_the_screen_tells() -> void:
	var main := await start_game()
	await remove_zombies(main)
	var bar := main.hud.get_node(^"%Needs/Rest") as StatBar
	main.player.rest.set_value(34.0)
	check(main.notices.get_toast() == tr("NOTICE_TIRED"), "tired: " + main.notices.get_toast())
	await get_tree().process_frame
	await get_tree().process_frame
	check_near(bar.get_ratio(), 0.34, 0.001, "bar")
	main.player.rest.set_value(5.0)
	check(main.notices.get_toast() == tr("NOTICE_WORN_OUT"), "worn out: " + main.notices.get_toast())
	main.player.health.take_damage(80.0)
	check(main.notices.get_toast() == tr("NOTICE_LIMPING"), "wounded: " + main.notices.get_toast())
	var before := main.player.rest.value
	main.player.rest.set_value(90.0)
	main.clock.advance(600.0)
	check(main.player.rest.value < 70.0 and before == 5.0, "the clock makes tired: %.0f" % main.player.rest.value)
	check(main.save_game() and main.load_game(), "saved")
	check_near(main.player.rest.value, 90.0 - 10.0 * 5.0, 1.0, "and that is remembered")


# --- sleeping and waiting ------------------------------------------------------------------------------


func _spots(main: Main, name_key := "") -> Array[RestSpot]:
	var result: Array[RestSpot] = []
	for spot: RestSpot in main.district.find_children("*", "RestSpot", true, false):
		if name_key.is_empty() or spot.name_key == name_key:
			result.append(spot)
	return result


func _go_to(main: Main, spot: RestSpot) -> void:
	var map := main.player.get_world_2d().navigation_map
	main.player.global_position = NavigationServer2D.map_get_closest_point(map, spot.global_position)
	main.player.reset_physics_interpolation()
	main.player.interactor.look = Iso.direction(main.player.global_position, spot.global_position)


## A bed in the first ger, warm enough, doors shut, tired survivor, nobody around.
func _bedtime(main: Main) -> RestSpot:
	await remove_zombies(main)
	var ger := main.district.find_child("GerA", true, false) as Building
	var spot := ger.find_children("*", "RestSpot", true, false)[0] as RestSpot
	for door: Door in ger.find_children("*", "Door", true, false):
		door.set_open(false)
	_go_to(main, spot)
	var climate := ger.get_climate()
	for i in climate.temperatures.size():
		climate.temperatures[i] = 18.0
	climate.holds_warmth_for = 1e9
	main.player.rest.set_value(20.0)
	await seconds(0.1)
	return spot


func test_every_spot_can_be_used() -> void:
	var main := await start_game()
	await remove_zombies(main)
	main.sister.process_mode = Node.PROCESS_MODE_DISABLED       # where she sits, he talks to her instead
	put(main.sister, Vector2(20.0, 20.5))
	var spots := _spots(main)
	check(spots.size() >= 15, "%d places to rest" % spots.size())
	for spot in spots:
		_go_to(main, spot)
		await seconds(0.05)
		check(await use(main.player) and main.rest_panel.is_open(), "%s at %s" % [spot.name_key, Iso.screen_to_tile(spot.global_position)])
		main.rest_panel.close()
		check(tr(spot.name_key) != spot.name_key, "has a name")


func test_a_night_in_a_bed() -> void:
	var main := await start_game()
	var spot := await _bedtime(main)
	var player := main.player
	var before := main.clock.hour + main.clock.day * 24.0
	var satiety := player.needs.satiety
	var hours := player.sleep.get_hours(spot)
	check(player.sleep.get_sleep_problem(Shelter.around(player)) == "", "nothing speaks against it: " + player.sleep.get_sleep_problem(Shelter.around(player)))
	check(player.sleep.fall_asleep(spot), "falls asleep")
	check(player.state == Player.State.REST, "lies still")
	var reasons: Array[String] = []
	player.sleep.ended.connect(func(reason: String) -> void: reasons.append(reason))
	var took := await wait_for(func() -> bool: return not player.sleep.is_active(), 30.0)
	check(took > 5.0 and took < 20.0, "takes %.1f s" % took)
	check(reasons == ["WOKE_RESTED"], "until rested: %s" % [reasons])
	check_near(main.clock.hour + main.clock.day * 24.0 - before, hours, 0.2, "that many hours later")
	check(player.rest.value > 99.0, "rested")
	check(player.needs.satiety < satiety - 3.0, "and hungrier: %.0f -> %.0f" % [satiety, player.needs.satiety])
	check(player.state == Player.State.MOVE and player.body_temperature.bedding == 0.0, "up again")
	check(player.sleep.get_sleep_problem(Shelter.around(player)) == "REST_NOT_TIRED", "and cannot do it again at once")


func test_a_worse_bed_takes_longer() -> void:
	var main := await start_game()
	await remove_zombies(main)
	main.player.rest.set_value(50.0)
	var hours := {}
	for spot in _spots(main):
		hours[spot.name_key] = main.player.sleep.get_hours(spot)
	check(hours.REST_BED < hours.REST_MATTRESS and hours.REST_MATTRESS < hours.REST_ARMCHAIR, "%s" % [hours])


func test_where_one_cannot_sleep() -> void:
	var main := await start_game()
	var spot := await _bedtime(main)
	var player := main.player
	var problem := func() -> String: return player.sleep.get_sleep_problem(Shelter.around(player))
	var door := District.building_at(player).find_children("*", "Door", true, false)[0] as Door
	door.set_open(true)
	check(problem.call() == "REST_OPEN", "with the door open: " + problem.call())
	check(not player.sleep.fall_asleep(spot), "refused")
	check(player.sleep.get_problem(Shelter.around(player)) == "", "waiting is possible")
	door.set_open(false)
	check(problem.call() == "", "with the door closed")
	player.needs.set_values(100.0, 3.0)
	check(problem.call() == "REST_NEEDS", "thirsty")
	player.needs.set_values(100.0, 100.0)
	player.body_temperature.set_value(31.5)
	check(problem.call() == "REST_FREEZING" and player.sleep.get_problem(Shelter.around(player)) == "REST_FREEZING", "freezing")
	player.body_temperature.set_value(37.0)
	var walker := load("res://entities/zombie/walker.tres") as ZombieConfig
	var zombie := main.spawn_zombie(player.global_position + Vector2(20, 10), walker)
	check(problem.call() == "REST_NOT_ALONE", "company: " + problem.call())
	zombie.global_position = player.global_position + Iso.to_screen(Vector2(20, 0))
	check(problem.call() == "", "one that is outside and knows nothing")
	zombie.perception.set_lead(player.global_position)
	zombie.change_state(&"search")
	check(problem.call() == "REST_HUNTED", "one that is searching")
	zombie.queue_free()
	await get_tree().physics_frame
	_go_to(main, _spots(main, "REST_BENCH")[0])
	check(problem.call() == "REST_OUTSIDE", "on a bench")
	check(not player.sleep.fall_asleep(_spots(main, "REST_BENCH")[0]), "never")


## The later rooms of the block have open doorways: what counts is whether one can walk in.
func test_rooms_that_belong_together() -> void:
	var main := await start_game()
	await remove_zombies(main)
	for building: Building in get_tree().get_nodes_in_group(&"buildings"):
		var climate := building.get_climate()
		if climate == null:
			continue
		for door: Door in building.find_children("*", "Door", true, false):
			door.set_open(false)
		for room in climate.rooms.size():
			var closed := climate.get_connected_rooms(room)
			check(RoomClimate.OUTSIDE not in closed, "%s, room %d is shut" % [building.entity_id, room])
			for door: Door in building.find_children("*", "Door", true, false):
				door.is_open = true
			check(RoomClimate.OUTSIDE in climate.get_connected_rooms(room), "%s, room %d with all doors open" % [building.entity_id, room])
			for door: Door in building.find_children("*", "Door", true, false):
				door.is_open = false


func test_what_wakes_a_sleeper() -> void:
	var main := await start_game()
	var spot := await _bedtime(main)
	var player := main.player
	var reasons: Array[String] = []
	player.sleep.ended.connect(func(reason: String) -> void: reasons.append(reason))
	# cold: the fire is out and it is far below zero
	var climate := District.building_at(player).get_climate()
	climate.temperatures[0] = -40.0
	check(player.sleep.fall_asleep(spot), "asleep")
	await wait_for(func() -> bool: return not player.sleep.is_active(), 30.0)
	check(reasons == ["WOKE_COLD"], "cold: %s" % [reasons])
	check(player.body_temperature.value > BodyTemperatureComponent.STAGE_BELOW[BodyTemperatureComponent.Stage.FREEZING], "in time: %.1f" % player.body_temperature.value)
	check(player.health.current == player.health.maximum, "unharmed")
	climate.temperatures[0] = 18.0
	player.body_temperature.set_value(37.0)
	# thirst
	reasons.clear()
	player.rest.set_value(5.0)
	player.needs.set_values(100.0, 12.0)
	check(player.sleep.fall_asleep(spot), "asleep")
	await wait_for(func() -> bool: return not player.sleep.is_active(), 30.0)
	check(reasons == ["WOKE_THIRST"], "thirst: %s" % [reasons])
	player.needs.set_values(100.0, 100.0)
	# a blow
	reasons.clear()
	player.rest.set_value(20.0)
	check(player.sleep.fall_asleep(spot), "asleep")
	await seconds(0.5)
	player.receive_hit(5.0, null)
	check(reasons == ["WOKE_PAIN"] and player.state != Player.State.REST, "pain: %s" % [reasons])
	await seconds(1.0)
	# somebody at the door who knows
	reasons.clear()
	check(player.sleep.fall_asleep(spot), "asleep")
	var walker := load("res://entities/zombie/walker.tres") as ZombieConfig
	var zombie := main.spawn_zombie(player.global_position + Iso.to_screen(Vector2(8, 0)), walker)
	zombie.perception.alert(player.global_position)
	zombie.change_state(&"chase")
	await wait_for(func() -> bool: return not player.sleep.is_active(), 5.0)
	check(reasons == ["WOKE_DANGER"], "danger: %s" % [reasons])


func test_visitors() -> void:
	var main := await start_game()
	await _bedtime(main)
	var player := main.player
	var shelter := Shelter.around(player)
	check(shelter.is_enclosed and shelter.get_risk() == 0.0, "nobody left, no risk")
	check(shelter.send_visitor(player.sleep.rng) == null, "and nobody comes out of thin air")
	var walker := load("res://entities/zombie/walker.tres") as ZombieConfig
	var map := player.get_world_2d().navigation_map
	var far := NavigationServer2D.map_get_closest_point(map, Iso.tile_to_screen(Vector2(20, 16)))
	var zombie := main.spawn_zombie(far, walker)
	await get_tree().physics_frame
	main.weather.wind = 0.0
	var one := shelter.get_risk()
	check(one > 0.0 and one < 0.03, "one far away: %.3f" % one)
	main.weather.wind = 1.0
	check_near(shelter.get_risk(), one * 0.5, 0.0001, "a storm hides")
	main.weather.wind = 0.0
	player.sleep.mode = SleepComponent.Mode.SLEEP           # whoever is awake would see it come
	var visitor := shelter.send_visitor(player.sleep.rng)
	player.sleep.mode = SleepComponent.Mode.NONE
	check(visitor == zombie, "the one that is there")
	var distance := Iso.distance(zombie.global_position, player.global_position)
	check(distance > 7.5 and distance < 15.5, "turns up %.1f m away" % distance)
	check(District.building_at(zombie) == null and zombie.state_id == &"search", "outdoors, searching")
	check(player.sleep.get_problem(Shelter.around(player)) == "REST_HUNTED", "no going back to sleep now")
	var door := District.building_at(player).find_children("*", "Door", true, false)[0] as Door
	var took := await wait_for(func() -> bool: return door.is_broken or door.health.current < door.health.maximum, 60.0)
	check(took > 0.0, "and is at the door after %.0f s" % took)


## How a night goes in the district as it is, in the first ger with the door shut.
func test_the_risk_of_a_night() -> void:
	var main := await start_game()
	var player := main.player
	var walkers := get_tree().get_nodes_in_group(&"zombies").size()
	for name_: String in ["GerA", "GerB", "ApartmentBlock"]:
		var building := main.district.find_child(name_, true, false) as Building
		for door: Door in building.find_children("*", "Door", true, false):
			door.is_open = false
		_go_to(main, building.find_children("*", "RestSpot", true, false)[0] as RestSpot)
		var shelter := Shelter.around(player)
		var night := 1.0 - pow(1.0 - shelter.get_risk(), 8.0)
		print("        %s, %d zombies in the district: %.1f %% an hour, %.0f %% a night" % [name_, walkers, shelter.get_risk() * 100.0, night * 100.0])
		check(night > 0.05 and night < 0.75, "worth thinking about, not hopeless")


func test_waiting() -> void:
	var main := await start_game()
	await remove_zombies(main)
	var player := main.player
	var spot := _spots(main, "REST_BUS_STOP")[0]
	_go_to(main, spot)
	main.weather.wind = 1.0
	check_near(Air.wind_at(player), 0.3, 0.01, "out of the wind")
	main.weather.wind = 0.0
	player.rest.set_value(80.0)
	var before := main.clock.day * 24.0 + main.clock.hour
	check(player.sleep.wait(spot, 60.0), "waits")
	await wait_for(func() -> bool: return not player.sleep.is_active(), 10.0)
	check_near(main.clock.day * 24.0 + main.clock.hour - before, 1.0, 0.1, "an hour")
	check(player.rest.value < 80.0, "which does not make rested")
	main.clock.advance(fposmod(20.0 - main.clock.hour, 24.0) * 60.0)
	check(player.sleep.is_night(), "at eight in the evening")
	check_near(player.sleep.get_minutes_until_morning(), 720.0, 1.0, "until eight")


## Those outdoors and far away go about their business meanwhile, the others stay put.
func test_the_world_goes_on() -> void:
	var main := await start_game()
	var player := main.player
	var before := {}
	for zombie: Zombie in get_tree().get_nodes_in_group(&"zombies"):
		zombie.change_state(&"idle")
		before[zombie] = [zombie.global_position, District.building_at(zombie) != null, Iso.distance(zombie.global_position, player.global_position)]
	for zombie: Zombie in before:
		zombie.pass_time(8.0, player.global_position)
	var moved := 0
	for zombie: Zombie in before:
		var info: Array = before[zombie]
		var distance := Iso.distance(zombie.global_position, info[0])
		if distance > 0.1:
			moved += 1
			check(not info[1] and info[2] >= 16.0, "only those outside and far away")
			check(Iso.distance(zombie.global_position, player.global_position) >= 16.0, "never close to the sleeper")
			check(District.building_at(zombie) == null, "and not into a house")
	check(moved > 0, "%d of %d moved" % [moved, before.size()])


## The question every evening: is there enough wood for the night?
func test_nights_with_and_without_a_fire() -> void:
	var slept := {}
	for case: Array in [["GerA", 0, false], ["GerA", 0, true], ["GerA", 3, false], ["GerA", 6, false], ["ApartmentBlock", 0, true]]:
		var main := await start_game()
		await remove_zombies(main)
		var player := main.player
		var building := main.district.find_child(case[0], true, false) as Building
		for door: Door in building.find_children("*", "Door", true, false):
			door.set_open(false)
		var climate := building.get_climate()
		var fire := building.find_children("*", "HeatSource", true, false)[0] as HeatSource
		var spot: RestSpot = null
		for candidate: RestSpot in building.find_children("*", "RestSpot", true, false):
			if candidate.quality == 1.0 and (spot == null or Iso.distance(candidate.global_position, fire.global_position) < Iso.distance(spot.global_position, fire.global_position)):
				spot = candidate
		main.clock.advance(fposmod(21.0 - main.clock.hour, 24.0) * 60.0)
		main.weather.set_type(WeatherType.find(&"overcast"), 100000.0, true)
		if case[1] > 0:
			fire.add_fuel(90.0 * case[1])
			fire.ignite()
			main.clock.advance(60.0)
		_go_to(main, spot)
		await seconds(0.2)
		if case[2]:
			for id: StringName in [&"winter_deel", &"fur_hat"]:
				player.inventory.grid.add(ItemDatabase.make(id))
				player.inventory.equip(player.inventory.grid.stacks.back())
			check(player.inventory.get_insulation() >= 23.0, "dressed for winter")
		player.needs.set_values(90.0, 90.0)
		player.body_temperature.set_value(37.0)
		player.rest.set_value(15.0)
		var reasons: Array[String] = []
		player.sleep.ended.connect(func(reason: String) -> void: reasons.append(reason))
		var before := main.clock.day * 24.0 + main.clock.hour
		check(player.sleep.fall_asleep(spot), "%s falls asleep: %s" % [case, player.sleep.get_sleep_problem(Shelter.around(player))])
		await wait_for(func() -> bool: return not player.sleep.is_active(), 30.0)
		var hours := main.clock.day * 24.0 + main.clock.hour - before
		slept[case] = hours
		print("        %s, %d pieces of wood, %s: %.1f h, %s; room %.0f, outside %.0f, body %.1f, food %.0f, water %.0f, rest %.0f" % [case[0], case[1], "deel and hat" if case[2] else "thin clothes", hours, reasons, climate.get_temperature_at(player.global_position),
			main.weather.outdoor_temperature, player.body_temperature.value, player.needs.satiety, player.needs.hydration, player.rest.value])
		main.free()
		await get_tree().physics_frame
	check(slept[["GerA", 0, false]] < 5.0, "no fire and no coat, no night")
	check(slept[["GerA", 0, true]] > 6.0, "warm clothes help")
	check(slept[["GerA", 6, false]] > 7.0, "enough wood for a whole one")


# --- the screen -----------------------------------------------------------------------------------------

func test_the_panel() -> void:
	var main := await start_game()
	var spot := await _bedtime(main)
	var panel := main.rest_panel
	var sleep := panel.get_node(^"Safe/Panel/Box/Sleep") as Button
	spot.interact(main.player)
	check(panel.is_open() and not sleep.disabled, "sleep is offered")
	spot.interact(main.player)
	check(not panel.is_open(), "a second time closes it")
	spot.interact(main.player)
	await tap_key(KEY_ESCAPE)
	check(not panel.is_open() and not get_tree().paused, "Esc closes it")
	spot.interact(main.player)
	sleep.pressed.emit()
	check(main.player.sleep.is_active() and not panel.is_open(), "asleep")
	await seconds(1.0)
	check((panel.get_node(^"Dark/Colour") as CanvasItem).modulate.a > 0.7, "dark")
	check(not (main.hud.get_node(^"%Prompt") as Control).visible, "nothing to use while asleep")
	await tap_key(KEY_ESCAPE)
	check(not main.player.sleep.is_active() and not get_tree().paused, "any key wakes, and does nothing else")
	await seconds(1.0)
	check((panel.get_node(^"Dark/Colour") as CanvasItem).modulate.a < 0.05, "bright again")
	spot.interact(main.player)
	main.player.global_position += Vector2(200, 0)
	await get_tree().process_frame
	await get_tree().process_frame
	check(not panel.is_open(), "walking away closes it")


func test_sleeping_with_fingers() -> void:
	var main := await start_game()
	var spot := await _bedtime(main)
	main.set_touch_mode(true)
	spot.interact(main.player)
	await get_tree().process_frame
	await get_tree().process_frame
	var button := main.rest_panel.get_node(^"Safe/Panel/Box/Sleep") as Button
	check(button.size.y >= 34.0, "large enough")
	var at := button.get_global_rect().get_center()
	touch(0, at, true)
	await get_tree().physics_frame
	touch(0, at, false)
	await get_tree().physics_frame
	check(main.player.sleep.is_active(), "a tap on the button")
	check(not main.touch_controls.visible, "no buttons while asleep")
	await seconds(0.5)
	touch(0, Vector2(100, 300), true)
	await get_tree().physics_frame
	touch(0, Vector2(100, 300), false)
	check(not main.player.sleep.is_active() and main.touch_controls.visible, "a tap wakes")


func test_the_panel_fits() -> void:
	var main := await start_game()
	await _bedtime(main)
	var screen := main.get_viewport().get_visible_rect()
	var control := main.rest_panel.get_node(^"Safe/Panel") as Control
	var pane := (District.building_at(main.player).find_children("*", "WindowPane", true, false) + [null])[0] as WindowPane
	if pane != null:
		pane.is_broken = true
	main.player.needs.set_values(100.0, 12.0)
	District.building_at(main.player).get_climate().temperatures[0] = -30.0
	main.clock.advance(fposmod(22.0 - main.clock.hour, 24.0) * 60.0)
	main.player.needs.set_values(100.0, 12.0)
	for touch_mode: bool in [false, true]:
		main.set_touch_mode(touch_mode)
		for locale: String in ["en", "mn"]:
			TranslationServer.set_locale(locale)
			main.rest_panel.close()
			main.rest_panel.open(District.building_at(main.player).find_children("*", "RestSpot", true, false)[0] as RestSpot)
			await get_tree().process_frame
			await get_tree().process_frame
			check(screen.encloses(control.get_global_rect()), "%s, touch %s: %s in %s" % [locale, touch_mode, control.get_global_rect(), screen])
	TranslationServer.set_locale("en")


func test_saving_a_sleeper() -> void:
	var main := await start_game()
	var spot := await _bedtime(main)
	check(main.player.sleep.fall_asleep(spot), "asleep")
	await seconds(2.0)
	var rest := main.player.rest.value
	check(main.save_game() and main.load_game(), "saved and loaded")
	check(not main.player.sleep.is_active() and main.player.state == Player.State.MOVE, "awake")
	check_near(main.player.rest.value, rest, 0.5, "as rested as before")
	check(main.player.body_temperature.bedding == 0.0 and not main.player.rest.is_asleep, "without blankets")
