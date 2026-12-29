extends TestSuite
## Weather, the temperature outside and in every room, clothes, the survivor's body, and
## fires with their fuel.

const GER := "ger_a@5.60,32.40"
const GER_TILE := Vector2(5.6, 32.4)


func after_each() -> void:
	SandboxSettings.active = SandboxSettings.new()
	await super()
	NoiseBus.carry = 1.0


func _weather(main: Main, id: StringName) -> void:
	main.weather.set_type(WeatherType.find(id), 10000.0, true)


func _fire(id: String) -> HeatSource:
	for fire: HeatSource in get_tree().get_nodes_in_group(&"heat_sources"):
		if EntityId.of(fire).begins_with(id):
			return fire
	check(false, "no fire " + id)
	return null


func _building(id: String) -> Building:
	for building: Building in get_tree().get_nodes_in_group(&"buildings"):
		if EntityId.of(building) == id:
			return building
	check(false, "no building " + id)
	return null


func _wear(player: Player, ids: Array[StringName]) -> void:
	player.inventory.load_dict({})
	for id in ids:
		player.inventory.grid.add(ItemDatabase.make(id))
		check(player.inventory.equip(player.inventory.grid.stacks[0]), "%s is worn" % id)


func _carry(player: Player, items: Dictionary) -> void:
	player.inventory.load_dict({})
	for id: StringName in items:
		check(player.inventory.grid.add(ItemDatabase.make(id, items[id])), "room for %s" % id)


## Lets the body feel the place it is in for some minutes of real time.
func _expose(player: Player, minutes: float) -> void:
	for _i in int(minutes * 60.0 / BodyTemperatureComponent.TICK_SECONDS):
		player.body_temperature.advance(BodyTemperatureComponent.TICK_SECONDS)


## Stands still outside, in the middle of the street.
func _start_outside(weather: StringName, hour := 12.0) -> Main:
	var main := await start_game()
	await remove_zombies(main)
	main.clock.minutes = hour * 60.0
	_weather(main, weather)
	put(main.player, Vector2(20.0, 20.5))
	main.player.inventory.load_dict({})
	await get_tree().process_frame
	await get_tree().process_frame                # daylight follows the clock in _process()
	return main


# --- weather ----------------------------------------------------------------------------------

func test_outside_is_coldest_before_dawn() -> void:
	var main := await _start_outside(&"overcast")
	var temperatures := {}
	for hour in 24:
		main.clock.minutes = hour * 60.0
		_weather(main, &"overcast")
		temperatures[hour] = main.weather.outdoor_temperature
		check(temperatures[hour] < -8.0 and temperatures[hour] > -40.0, "%d:00 is winter: %.1f" % [hour, temperatures[hour]])
	check(temperatures.find_key(temperatures.values().max()) == 15, "warmest at 15:00")
	check(temperatures.find_key(temperatures.values().min()) == 3, "coldest at 3:00")
	check_near(temperatures[15] - temperatures[3], 12.0, 0.1, "day and night differ")


func test_every_world_has_its_own_weather() -> void:
	var main := await start_game()
	var histories: Array[Array] = []
	for world: int in [7, 7, 8]:
		SandboxSettings.active.world_seed = world
		main.clock.load_state({})
		main.weather.load_state({})
		var history: Array[String] = []
		var note := func(type: WeatherType) -> void: history.append("%s %.1f" % [type.id, main.weather.minutes_left])
		main.weather.changed.connect(note)
		main.clock.advance(GameClock.MINUTES_PER_DAY * 12.0)
		main.weather.changed.disconnect(note)
		histories.append(history)
	check(histories[0] == histories[1], "the same world, the same weather")
	check(histories[0] != histories[2], "another world, other weather")
	check(histories[0].size() > 20, "the weather changes: %d times in 12 days" % histories[0].size())
	for type in WeatherType.get_all():
		var happens := histories[0].any(func(entry: String) -> bool: return entry.begins_with(type.id))
		if type.weight > 0.0:
			check(happens, "%s happens within 12 days" % type.id)
		else:                                           # that is up to WorldEvents
			check(not happens, "%s never comes by itself" % type.id)


func test_a_new_game_begins_calm_and_weather_glides() -> void:
	var main := await start_game()
	main.weather.load_state({})
	check(main.weather.minutes_left > 6.0 * 60.0 and main.weather.type.wind < 0.5, "hours to get ready")
	main.weather.set_type(WeatherType.find(&"snowstorm"), 100.0)
	var last := main.weather.wind
	var lowest := main.weather.outdoor_temperature
	for _i in 80:
		main.clock.advance(1.0)
		check(main.weather.wind - last < 0.12 and main.weather.wind >= last, "no jump: %.2f to %.2f" % [last, main.weather.wind])
		last = main.weather.wind
		lowest = minf(lowest, main.weather.outdoor_temperature)
	check(last > 0.95, "the storm is there after an hour: %.2f" % last)
	check(main.weather.sight < 0.5 and main.weather.snowfall > 0.95, "one hardly sees anything")


func test_a_storm_swallows_noise_and_sight() -> void:
	var main := await _start_outside(&"clear")
	var heard: Array[float] = []
	var listen := func(_at: Vector2, radius: float, _source: Node) -> void: heard.append(radius)
	NoiseBus.noise_made.connect(listen)
	var zombie := main.spawn_zombie(Iso.tile_to_screen(Vector2(20.0, 12.0)), load("res://entities/zombie/walker.tres") as ZombieConfig)
	await get_tree().physics_frame
	var calm := {}
	for weather: StringName in [&"clear", &"snowstorm"]:
		_weather(main, weather)
		heard.clear()
		NoiseBus.emit_noise(Vector2.ZERO, 10.0, null)
		main.player.exposure.update()
		if weather == &"clear":
			calm = {noise = heard[0], range = zombie.get_vision_range()}
			check_near(calm.noise, 10.0, 0.01, "in calm air noise carries fully")
		else:
			check_near(heard[0], 5.0, 0.01, "in a storm half as far")
			check(zombie.get_vision_range() < calm.range * 0.5, "zombies see %.1f m instead of %.1f m" % [zombie.get_vision_range(), calm.range])
	put(main.player, Vector2(9.5, 9.0))
	main.player.exposure.update()
	check(main.player.exposure.clarity == 1.0, "no snow falls indoors")
	NoiseBus.noise_made.disconnect(listen)


func test_a_storm_is_announced_seen_and_heard() -> void:
	var main := await _start_outside(&"clear")
	var ambience := main.get_node(^"Ambience") as Ambience
	var snow := main.get_node(^"Sky/Snowfall") as Snowfall
	await seconds(1.0)
	check(not snow.visible, "no snow from a clear sky")
	main.weather.set_type(WeatherType.find(&"snowstorm"), 100.0, true)
	await seconds(1.0)
	check(_texts(main).has(tr("NOTICE_STORM")), "the storm is announced")
	check(snow.visible and snow.amount == 1.0, "snow falls")
	check_near(ambience.wind, 1.0, 0.01, "the wind howls")
	put(main.player, Vector2(9.5, 9.0))
	await seconds(1.0)
	check(not snow.visible, "not inside")


func _texts(main: Main) -> PackedStringArray:
	var texts := PackedStringArray()
	for label: Label in main.find_children("*", "Label", true, false):
		if label.is_visible_in_tree():
			texts.append(label.text)
	return texts


# --- clothes and the body -----------------------------------------------------------------------

func test_clothes_insulate() -> void:
	var player := add_player()
	player.inventory.load_dict({})
	check(player.inventory.get_insulation() == 0.0, "nothing on")
	var expected := {&"winter_deel": 16.0, &"leather_jacket": 7.0, &"fur_hat": 7.0, &"hard_hat": 0.0, &"rucksack": 0.0}
	for id: StringName in expected:
		_wear(player, [id])
		check_near(player.inventory.get_insulation(), expected[id], 0.01, String(id))
		var wearable := ItemDatabase.get_item(id).find(WearableProperties) as WearableProperties
		var says := "\n".join(wearable.describe())
		check((tr("STAT_INSULATION") in says) == (expected[id] > 0.0), "%s says so: %s" % [id, says])
	_wear(player, [&"winter_deel", &"fur_hat"])
	check_near(player.inventory.get_insulation(), 23.0, 0.01, "deel and hat together")
	player.inventory.grid.add(ItemDatabase.make(&"leather_jacket"))
	check_near(player.inventory.get_insulation(), 23.0, 0.01, "a jacket in the bag warms nobody")


## What the winter clothes are worth, in minutes of real time.
func test_winter_clothes_decide_how_long_one_can_stay_out() -> void:
	var main := await _start_outside(&"clear", 21.0)
	var player := main.player
	var minutes := {}
	for outfit: Array[StringName] in [[] as Array[StringName], [&"leather_jacket"] as Array[StringName], [&"winter_deel", &"fur_hat"] as Array[StringName]]:
		_wear(player, outfit)
		player.health.current = 100.0
		player.body_temperature.set_value(BodyTemperatureComponent.NORMAL)
		var until_cold := 0.0
		while player.body_temperature.stage < BodyTemperatureComponent.Stage.COLD and until_cold < 60.0:
			_expose(player, 0.1)
			until_cold += 0.1
		minutes[outfit.size()] = until_cold
	print("        minutes until cold on a clear night: bare %.1f, leather jacket %.1f, deel and fur hat %.1f" % [minutes[0], minutes[1], minutes[2]])
	check(minutes[0] > 1.5 and minutes[0] < 5.0, "without clothes minutes count: %.1f" % minutes[0])
	check(minutes[1] > minutes[0] * 1.15, "a jacket helps a little: %.1f" % minutes[1])
	check(minutes[2] > minutes[0] * 3.0, "winter clothes help a lot: %.1f" % minutes[2])
	main.clock.minutes = 12.0 * 60.0
	_weather(main, &"overcast")
	player.body_temperature.set_value(BodyTemperatureComponent.NORMAL)
	_expose(player, 60.0)
	check(player.body_temperature.stage == BodyTemperatureComponent.Stage.WARM, "dressed for winter one can be out all day: %.1f" % player.body_temperature.value)


func test_cold_takes_stamina_then_speed_then_life() -> void:
	var main := await _start_outside(&"snowstorm", 3.0)
	var player := main.player
	var body := player.body_temperature
	var stages: Array[int] = []
	body.stage_changed.connect(func(stage: int) -> void: stages.append(stage))
	check(player.stamina.regen_multiplier == 1.0 and body.get_speed_factor() == 1.0, "warm: no handicap")
	var last := body.value
	while body.stage < BodyTemperatureComponent.Stage.COLD:
		_expose(player, 0.05)
		check(body.value < last, "it gets colder")
		last = body.value
	check(player.stamina.regen_multiplier < 0.8, "cold: stamina comes back slowly, %.2f" % player.stamina.regen_multiplier)
	check(body.get_speed_factor() == 1.0 and player.health.current == 100.0, "but nothing worse yet")
	while body.stage < BodyTemperatureComponent.Stage.FREEZING:
		_expose(player, 0.05)
	check(body.get_speed_factor() < 0.95, "freezing: slower, %.2f" % body.get_speed_factor())
	check(player.health.current == 100.0, "still no damage")
	while body.stage < BodyTemperatureComponent.Stage.DYING:
		_expose(player, 0.05)
	var minutes := 0.0
	while not player.health.is_dead and minutes < 30.0:
		_expose(player, 0.1)
		minutes += 0.1
	check(player.health.is_dead and minutes > 1.5, "dies after %.1f more minutes" % minutes)
	check(stages == ([1, 2, 3, 4] as Array[int]), "one stage after the other: %s" % [stages])


func test_warmth_brings_the_body_back() -> void:
	var main := await _start_outside(&"snowstorm")
	var player := main.player
	player.body_temperature.set_value(32.0)
	player.needs.set_values(100.0, 100.0)
	player.health.take_damage(50.0)
	var hurt := player.health.current
	player.needs.advance(60.0)
	check(player.health.current == hurt, "a frozen body does not heal")
	var climate := _building(GER).get_climate()
	climate.temperatures[0] = 24.0
	put(player, GER_TILE + Vector2(0.7, 0.7))
	_expose(player, 4.0)
	check(player.body_temperature.value > 35.8, "warm again after four minutes: %.1f" % player.body_temperature.value)
	_expose(player, 6.0)
	check(player.body_temperature.stage == BodyTemperatureComponent.Stage.WARM, "and all is well")
	player.needs.advance(60.0)
	check(player.health.current > hurt, "and heals")


func test_wind_and_running_count() -> void:
	var main := await _start_outside(&"clear")
	var player := main.player
	var body := player.body_temperature
	body.advance(0.5)
	var calm := body.felt
	check_near(body.air, main.weather.outdoor_temperature, 0.01, "the air outside")
	main.clock.set_physics_process(false)         # keeps the wind as it is set here
	main.weather.wind = 1.0
	body.advance(0.5)
	check_near(calm - body.felt, 12.0 * (1.0 - 0.12), 0.05, "wind makes it feel colder")
	put(player, Vector2(9.5, 9.0))
	body.advance(0.5)
	check_near(body.felt, body.air, 0.01, "no wind indoors")
	put(player, Vector2(20.0, 20.5))
	main.weather.wind = 0.0
	Input.action_press(&"move_right")
	Input.action_press(&"run")
	await seconds(0.8)
	body.advance(0.5)
	check_near(body.felt - body.air, body.running_warms, 0.05, "running warms")
	Input.action_release(&"run")
	await seconds(0.5)
	body.advance(0.5)
	check_near(body.felt - body.air, body.walking_warms, 0.05, "walking a little")


func test_cold_is_a_setting() -> void:
	var main := await _start_outside(&"snowstorm")
	SandboxSettings.active.cold = 0.0
	main.player.body_temperature.set_value(BodyTemperatureComponent.NORMAL)     # may have cooled while the map was built
	_expose(main.player, 30.0)
	check(main.player.body_temperature.value == BodyTemperatureComponent.NORMAL, "switched off")
	var values: Array[float] = []
	for cold: float in SandboxSettings.CHOICES.cold.values():
		SandboxSettings.active.cold = cold
		main.player.body_temperature.set_value(BodyTemperatureComponent.NORMAL)
		_expose(main.player, 3.0)
		values.append(main.player.body_temperature.value)
	for i in range(1, values.size()):
		check(values[i] < values[i - 1], "each level is colder: %s" % [values])


func test_freezing_uses_up_food() -> void:
	var main := await _start_outside(&"snowstorm")
	var used: Array[float] = []
	for tile: Vector2 in [Vector2(20.0, 20.5), GER_TILE + Vector2(0.7, 0.7)]:
		_building(GER).get_climate().temperatures[0] = 22.0
		put(main.player, tile)
		main.player.body_temperature.set_value(BodyTemperatureComponent.NORMAL)
		main.player.body_temperature.advance(0.5)
		main.player.needs.set_values(80.0, 80.0)
		main.player.needs.advance(120.0)
		used.append(80.0 - main.player.needs.satiety)
	check(used[0] > used[1] * 1.3, "in the storm %.2f, by the stove %.2f" % used)


# --- rooms --------------------------------------------------------------------------------------

func test_every_indoor_place_belongs_to_a_room() -> void:
	var main := await start_game()
	check(main.district.get_node_or_null(^"Buildings") != null or get_tree().get_node_count_in_group(&"buildings") == 11, "eleven buildings: %d" % get_tree().get_node_count_in_group(&"buildings"))
	for building: Building in get_tree().get_nodes_in_group(&"buildings"):
		var climate := building.get_climate()
		check(climate != null, "%s has a climate" % building.entity_id)
		var area := building.get_tile_rect()
		for x in range(int(area.position.x), int(area.end.x)):
			for y in range(int(area.position.y), int(area.end.y)):
				var point := building.global_position + Iso.tile_to_screen(Vector2(x + 0.5, y + 0.5))
				if building.contains(point):
					check(climate.get_room(point) != RoomClimate.OUTSIDE, "%s: tile %d,%d is in a room" % [building.entity_id, x, y])


func test_walls_shelter_and_fires_warm() -> void:
	var main := await _start_outside(&"overcast", 14.0)
	main.clock.advance(600.0)
	var report := PackedStringArray()
	var goals := {"apartment_block@3.00,4.00/stove": [12.0, 34.0], "corner_shop@27.00,10.00/fireplace": [6.0, 34.0], GER + "/ger_stove": [16.0, 34.0]}
	for id: String in goals:
		var fire := _fire(id)
		var climate := District.building_at(fire).get_climate()
		var room := climate.get_room(fire.global_position)
		check(room != RoomClimate.OUTSIDE, "%s stands in a room" % id)
		var cold := climate.temperatures[room]
		check_near(cold - main.weather.outdoor_temperature, RoomClimate.SHELTER_DEGREES, 4.0, "unheated, %s is only sheltered" % id)
		main.clock.minutes = 14.0 * 60.0
		_weather(main, &"overcast")
		fire.add_fuel(2000.0)
		fire.ignite()
		var line := "%s: %.0f" % [id.get_slice("/", 1), cold]
		for hour in 6:
			main.clock.advance(60.0)
			line += " %.0f" % climate.temperatures[room]
			if hour == 1:
				check(climate.temperatures[room] > cold + 12.0, "%s: clearly warmer after two hours: %.1f" % [id, climate.temperatures[room]])
		report.append(line)
		check(climate.temperatures[room] > goals[id][0] and climate.temperatures[room] < goals[id][1], "%s: cosy after six hours, %.1f" % [id, climate.temperatures[room]])
	print("        room temperatures, hour by hour: %s" % "; ".join(report))


func test_open_doors_share_warmth_and_broken_windows_lose_it() -> void:
	var main := await _start_outside(&"overcast", 14.0)
	var fire := _fire("apartment_block@3.00,4.00/stove")
	var building := District.building_at(fire)
	var climate := building.get_climate()
	var kitchen := climate.get_room(fire.global_position)
	fire.add_fuel(5000.0)
	fire.ignite()
	main.clock.advance(300.0)
	var warm := climate.temperatures[kitchen]
	var doors: Array[Door] = []
	for door: Door in building.find_children("*", "Door", true, false):
		for step: Vector2 in [Vector2(0, 0.4), Vector2(0.4, 0)]:
			if (climate.get_room(door.get_centre() + Iso.tile_to_screen(step)) == kitchen) != (climate.get_room(door.get_centre() - Iso.tile_to_screen(step)) == kitchen):
				doors.append(door)
				break
	check(doors.size() == 1, "one door leads into the kitchen: %d" % doors.size())
	var next := -1
	for step: Vector2 in [Vector2(0, 0.4), Vector2(0, -0.4), Vector2(0.4, 0), Vector2(-0.4, 0)]:
		var room := climate.get_room(doors[0].get_centre() + Iso.tile_to_screen(step))
		if room != kitchen:
			next = room
	var next_before := climate.temperatures[next]
	doors[0].set_open(true)
	main.clock.advance(60.0)
	check(climate.temperatures[next] > next_before + 1.5, "the next room warms up: %.1f to %.1f" % [next_before, climate.temperatures[next]])
	check(climate.temperatures[kitchen] < warm - 2.0, "the kitchen pays for it: %.1f to %.1f" % [warm, climate.temperatures[kitchen]])
	doors[0].set_open(false)
	main.clock.minutes = 14.0 * 60.0
	main.clock.advance(300.0)
	warm = climate.temperatures[kitchen]
	var broken := 0
	for window: WindowPane in get_tree().get_nodes_in_group(&"windows"):
		if building.is_ancestor_of(window) and climate.get_room(window.get_centre() + Iso.tile_to_screen(Vector2(0.4, 0.4))) == kitchen:
			window.receive_hit(10.0, main.player)
			broken += 1
	check(broken > 0, "the kitchen has a window")
	main.clock.minutes = 14.0 * 60.0
	main.clock.advance(180.0)
	check(climate.temperatures[kitchen] < warm - 4.0, "a broken window lets the cold in: %.1f to %.1f" % [warm, climate.temperatures[kitchen]])


func test_temperature_where_one_stands() -> void:
	var main := await _start_outside(&"overcast")
	var climate := _building(GER).get_climate()
	climate.temperatures[0] = 21.0
	put(main.player, GER_TILE + Vector2(0.7, 0.7))
	check_near(Air.temperature_at(main.player), 21.0, 0.01, "inside the ger")
	put(main.player, GER_TILE + Vector2(3.0, 3.0))
	check_near(Air.temperature_at(main.player), main.weather.outdoor_temperature, 0.01, "in front of it")
	main.player.body_temperature.advance(0.5)
	await seconds(0.1)
	var expected := "%d°" % roundi(main.weather.outdoor_temperature)
	check("\n".join(_texts(main)).contains(expected), "the screen says %s" % expected)


# --- fires -----------------------------------------------------------------------------------------

func test_making_a_fire() -> void:
	var main := await _start_outside(&"overcast")
	var fire := _fire(GER)
	put(main.player, GER_TILE + Vector2(0.3, 0.75))
	_carry(main.player, {})
	check(tr("HEAT_NO_FUEL") in fire.get_prompt(), "nothing to burn: %s" % fire.get_prompt())
	fire.interact(main.player)
	check(fire.fuel_minutes == 0.0 and not fire.is_burning, "nothing happens")
	_carry(main.player, {&"wooden_plank": 1, &"firewood": 2})
	check(tr("ITEM_FIREWOOD") in fire.get_prompt(), "firewood goes first: %s" % fire.get_prompt())
	fire.interact(main.player)
	check(main.player.inventory.grid.count_of(&"firewood") == 1 and fire.fuel_minutes == 90.0, "one piece goes in")
	check(tr("HEAT_NO_LIGHTER") in fire.get_prompt(), "no lighter: %s" % fire.get_prompt())
	fire.interact(main.player)
	check(not fire.is_burning, "it stays dark")
	main.player.inventory.grid.add(ItemDatabase.make(&"lighter"))
	check(tr("ACTION_LIGHT") in fire.get_prompt(), "now it can be lit: %s" % fire.get_prompt())
	fire.interact(main.player)
	check(fire.is_burning and Sounds.has_loop(fire), "it burns and crackles")
	check((fire.get_node(^"Light") as WorldLight).is_lit and (fire.get_node(^"Flame") as CanvasItem).visible, "and shines")
	for stack in main.player.inventory.grid.stacks:
		if stack.item.id == &"lighter":
			check_near(stack.durability, stack.item.max_durability - 1.0, 0.01, "the lighter wears")
	fire.interact(main.player)
	fire.interact(main.player)
	check(main.player.inventory.grid.count_of(&"firewood") == 0 and main.player.inventory.grid.count_of(&"wooden_plank") == 0, "then the rest, the plank last")
	check_near(fire.fuel_minutes, 90.0 + 90.0 + 60.0, 1.0, "all of it counts")


func test_a_lighter_runs_out_and_a_stove_is_full() -> void:
	var main := await _start_outside(&"overcast")
	var fire := _fire(GER)
	_carry(main.player, {&"lighter": 1, &"firewood": 4})
	main.player.inventory.grid.stacks[0].durability = 1.0
	fire.add_fuel(10.0)
	fire.interact(main.player)
	check(fire.is_burning and main.player.inventory.grid.count_of(&"lighter") == 0, "its last flame")
	fire.fuel_minutes = fire.type.capacity_minutes - 1.0
	fire.interact(main.player)
	check(main.player.inventory.grid.count_of(&"firewood") == 3, "one more fits")
	fire.interact(main.player)
	check(main.player.inventory.grid.count_of(&"firewood") == 3, "then it is full")


func test_fires_burn_down() -> void:
	var main := await _start_outside(&"overcast")
	for fire: HeatSource in get_tree().get_nodes_in_group(&"heat_sources"):
		fire.add_fuel(90.0)
		fire.ignite()
		var gone := [false]
		fire.went_out.connect(func() -> void: gone[0] = true, CONNECT_ONE_SHOT)
		var burned := 0.0
		while fire.is_burning and burned < 500.0:
			main.clock.advance(1.0)
			burned += 1.0
		check_near(burned, 90.0 / fire.type.burn_rate, 1.5, "%s burns one log for so long" % fire.type.id)
		check(gone[0] and fire.fuel_minutes == 0.0 and not Sounds.has_loop(fire), "%s goes out" % fire.type.id)
		check(fire.get_warmth() == 0.0 and not (fire.get_node(^"Light") as WorldLight).is_lit, "and gives no more warmth or light")


func test_an_open_fire_warms_who_stands_close() -> void:
	var main := await _start_outside(&"clear", 22.0)
	var barrel := _fire("fire_barrel@28.40,24.40")
	var player := main.player
	put(player, Vector2(28.4, 25.1))
	player.body_temperature.advance(0.5)
	var dark := player.body_temperature.felt
	player.exposure.update()
	var light := player.exposure.light
	barrel.add_fuel(300.0)
	barrel.ignite()
	player.body_temperature.advance(0.5)
	player.exposure.update()
	check(player.body_temperature.felt > dark + 30.0, "much warmer: %.1f instead of %.1f" % [player.body_temperature.felt, dark])
	check(player.exposure.light > light + 0.3, "but easy to see: %.2f instead of %.2f" % [player.exposure.light, light])
	var last := INF
	for distance: float in [0.5, 1.0, 1.5, 2.0, 2.5]:
		var felt := barrel.get_radiance_at(barrel.global_position + Iso.tile_to_screen(Vector2(distance, 0)))
		check(felt <= last, "less further away")
		last = felt
	check(last == 0.0, "nothing at 3.5 m")
	_wear(player, [&"winter_deel"])
	player.body_temperature.set_value(34.0)
	_expose(player, 3.0)
	check(player.body_temperature.value > 35.5, "one can warm up here at night: %.1f" % player.body_temperature.value)


func test_a_fire_does_not_warm_through_walls() -> void:
	var main := await _start_outside(&"overcast")
	var fire := _fire(GER)
	fire.add_fuel(500.0)
	fire.ignite()
	put(main.player, GER_TILE + Vector2(0.0, 1.95))
	check(District.building_at(main.player) == null, "just outside the ger")
	main.player.body_temperature.advance(0.5)
	check(main.player.body_temperature.felt <= main.player.body_temperature.air, "nothing to feel outside")


func test_water_from_snow() -> void:
	var main := await _start_outside(&"clear")
	var player := main.player
	var grid := player.inventory.grid
	_carry(player, {&"water_bottle": 1})
	var use := func(id: StringName) -> void:
		var stack := grid.stacks[grid.stacks.find_custom(func(each: ItemStack) -> bool: return each.item.id == id)]
		check(player.item_use.start(stack, grid), "using %s: %s" % [id, player.item_use.refusal(stack)])
		await seconds((stack.item.find(UsableProperties) as UsableProperties).use_seconds + 0.2)
	player.needs.set_values(80.0, 40.0)
	await use.call(&"water_bottle")
	check(player.needs.hydration > 80.0 and grid.count_of(&"empty_bottle") == 1 and grid.count_of(&"water_bottle") == 0, "drinking leaves the bottle")
	var stove := _fire("apartment_block@3.00,4.00/stove")
	var beside := stove.global_position + Iso.to_screen(Vector2(0, 0.4))
	player.global_position = beside
	check(player.item_use.refusal(grid.stacks[0]) == "NOTICE_NEEDS_SNOW", "no snow in the kitchen")
	put(player, Vector2(10.0, 12.6))
	await use.call(&"empty_bottle")
	check(grid.count_of(&"snow_bottle") == 1 and grid.count_of(&"empty_bottle") == 0, "filled with snow")
	check(player.item_use.refusal(grid.stacks[0]) == "NOTICE_NEEDS_FIRE", "it does not melt out here")
	player.global_position = beside
	stove.add_fuel(100.0)
	check(player.item_use.refusal(grid.stacks[0]) == "NOTICE_NEEDS_FIRE", "nor at a cold stove")
	stove.ignite()
	var fuel := stove.fuel_minutes
	await use.call(&"snow_bottle")
	check(grid.count_of(&"water_bottle") == 1 and grid.stacks.size() == 1, "water again")
	check(fuel - stove.fuel_minutes >= 15.0, "melting takes fuel: %.1f" % (fuel - stove.fuel_minutes))
	_carry(player, {&"frozen_buuz": 2, &"canned_beef": 1})
	player.item_use.start(grid.stacks[0], grid)
	player.global_position = Iso.tile_to_screen(Vector2(10.0, 12.6))
	await seconds(0.2)
	check(not player.item_use.is_busy() and grid.count_of(&"frozen_buuz") == 2, "walking away from the fire stops it")


func test_woodpiles_hold_firewood() -> void:
	var main := await start_game()
	var piles := 0
	for container: LootContainer in get_tree().get_nodes_in_group(&"containers"):
		if container.type.id == &"woodpile":
			piles += 1
			if container.loot != null:
				continue                    # timber for building
			var pieces := 0
			for world in 20:                # others may have helped themselves to it
				SandboxSettings.active.world_seed = world
				container._grid = null
				pieces += container.get_grid().count_of(&"firewood")
			check(pieces >= 6 * 20, "%s: %.1f pieces" % [EntityId.of(container), pieces / 20.0])
	SandboxSettings.active = SandboxSettings.new()
	check(piles == 8 and main != null, "eight woodpiles: %d" % piles)


# --- the ger ---------------------------------------------------------------------------------------

func test_walking_into_a_ger() -> void:
	var main := await _start_outside(&"overcast")
	var ger := _building(GER) as Ger
	var door := ger.find_children("*", "Door", true, false)[0] as Door
	var player := main.player
	put(player, GER_TILE + Vector2(0.0, 2.7))
	await seconds(0.3)
	check(ger.view == Building.View.OUTSIDE and not (ger.get_node(^"Furniture") as CanvasItem).visible, "from outside one sees a closed tent")
	await _walk(player, Vector2(0, -1), 1.5)
	check(not ger.contains(player.global_position), "the door is closed")
	door.set_open(true)
	put(player, GER_TILE + Vector2(0.0, 2.7))
	await _walk(player, Vector2(0, -1), 1.0)
	check(ger.contains(player.global_position), "and leads inside: %s" % (Iso.screen_to_tile(player.global_position) - GER_TILE))
	await seconds(0.3)
	check(ger.view == Building.View.INSIDE and (ger.get_node(^"Furniture") as CanvasItem).visible, "one sees the inside")
	for direction: Vector2 in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, -1)]:
		put(player, GER_TILE + Vector2(0.0, 1.0))
		await _walk(player, direction, 2.0)
		check(ger.contains(player.global_position), "the wall holds towards %s" % direction)


## `direction` along the tile axes.
func _walk(player: Player, direction: Vector2, duration: float) -> void:
	var on_screen := Iso.tile_to_screen(direction)
	var actions := {&"move_right": on_screen.x, &"move_left": -on_screen.x, &"move_down": on_screen.y, &"move_up": -on_screen.y}
	var strongest := maxf(absf(on_screen.x), absf(on_screen.y))
	for action: StringName in actions:
		if actions[action] > 0.0:
			Input.action_press(action, actions[action] / strongest)
	await seconds(duration)
	for action: StringName in actions:
		Input.action_release(action)


func test_zombies_find_the_way_into_every_ger() -> void:
	var main := await _start_outside(&"overcast")
	var map := main.player.get_world_2d().navigation_map
	for ger: Building in get_tree().get_nodes_in_group(&"buildings"):
		if not ger is Ger:
			continue
		var door := ger.find_children("*", "Door", true, false)[0] as Door
		var inside := ger.global_position + (door.get_centre() - ger.global_position) * 0.55
		var path := NavigationServer2D.map_get_path(map, Iso.tile_to_screen(Vector2(20.0, 20.5)), inside, true, 3)
		check(not path.is_empty() and Iso.distance(path[-1], inside) < 0.4, "%s can be reached" % ger.entity_id)
		check(Array(path).any(func(point: Vector2) -> bool: return Iso.distance(point, door.get_centre()) < 0.9), "%s: through its door" % ger.entity_id)


# --- saving -----------------------------------------------------------------------------------------

func test_the_screen_is_right_before_time_goes_on() -> void:
	var main := await _start_outside(&"snowstorm", 14.0)
	main.player.body_temperature.set_value(33.5)
	var state := SessionState.capture(main)
	main.start_session(SandboxSettings.new(), state)
	main.set_paused(true)                         # as when the game is opened again
	check((main.hud.get_node(^"%Clock") as Label).text.ends_with("14:00") and "14:00" in "\n".join(_texts(main)) and "%d°" % roundi(main.weather.outdoor_temperature) in "\n".join(_texts(main)), "hour and temperature: %s" % " | ".join(_texts(main)))
	check((main.hud.get_node(^"Frost") as CanvasItem).visible, "and ice for a freezing survivor")
	main.set_paused(false)


func test_an_old_player_state_is_warm() -> void:
	var player := add_player()
	var state := player.save_state()
	check(state.has("body_temperature"), "saved")
	state.erase("body_temperature")
	player.body_temperature.set_value(33.0)
	player.load_state(state)
	check(player.body_temperature.value == BodyTemperatureComponent.NORMAL, "a save without it: warm")
	state.body_temperature = 34.25
	player.load_state(state)
	check_near(player.body_temperature.value, 34.25, 0.001, "a save with it")


func test_every_stage_and_fire_has_words() -> void:
	for locale: String in ["en", "mn"]:
		TranslationServer.set_locale(locale)
		for stage: String in ["CHILLED", "COLD", "FREEZING", "DYING"]:
			check(tr("NOTICE_" + stage) != "NOTICE_" + stage, "%s in %s" % [stage, locale])
		for file in ResourceLoader.list_directory("res://data/heat/"):
			var type := load("res://data/heat/" + file) as HeatSourceType
			check(tr(type.name_key) != type.name_key, "%s in %s" % [type.id, locale])
	TranslationServer.set_locale("en")


func test_a_storm_goes_on_where_it_was_saved() -> void:
	var main := await _start_outside(&"clear")
	var said: Array[String] = []
	main.weather.passed.connect(func(type: WeatherType) -> void: said.append(String(type.id)))
	main.weather.set_type(WeatherType.find(&"snowstorm"), 5.0)
	check(said == ["clear"], "the clear sky is over: %s" % [said])
	for _i in 8:
		main.clock.advance(GameClock.TICK_MINUTES)
	var before := [main.weather.wind, main.weather.sight, main.weather.outdoor_temperature]
	check(before[0] > 0.2 and before[0] < 0.9, "half way there: %s" % [before])
	var state: Dictionary = JSON.parse_string(JSON.stringify(main.weather.save_state()))
	main.weather.load_state({})
	main.weather.load_state(state)
	check_near(main.weather.wind, before[0], 0.01, "the wind")
	check_near(main.weather.sight, before[1], 0.01, "what one sees")
	check_near(main.weather.outdoor_temperature, before[2], 0.05, "the cold")
	state.erase("now")
	main.weather.load_state(state)
	check(main.weather.wind == 1.0, "a save from before 0.6.4 has all of the storm")
	main.weather.set_type(WeatherType.find(&"clear"), 5.0)
	check(main.notices.get_toast() == tr("NOTICE_STORM_OVER") and said[-1] == "snowstorm", "one is told when it is over")


func test_hot_food_warms_him_too() -> void:
	var main := await _start_outside(&"overcast")
	var player := main.player
	var body := player.body_temperature
	for id: StringName in [&"hot_soup", &"buuz", &"roast_hare", &"canned_beef"]:
		var food := ItemDatabase.get_item(id).find(ConsumableProperties) as ConsumableProperties
		player.inventory.load_dict({})
		player.inventory.grid.add(ItemDatabase.make(id))
		body.set_value(34.0)
		body.set_physics_process(false)
		var before := body.get_ratio()
		check(player.item_use.start(player.inventory.grid.stacks[0], player.inventory.grid), "he eats %s" % id)
		await wait_for(func() -> bool: return not player.item_use.is_busy(), 6.0)
		check_near(body.get_ratio() - before, food.warmth / 100.0, 0.001, "%s: as much as it says" % id)
	body.warm_by(100.0)
	check(body.value == BodyTemperatureComponent.NORMAL, "nobody gets a fever from soup")
