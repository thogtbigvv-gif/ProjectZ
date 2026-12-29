extends TestSuite
## The clock, daylight, lights, and what darkness means for zombies.


func after_each() -> void:
	SandboxSettings.active = SandboxSettings.new()
	await super()


func _set_time(main: Main, hour: float) -> void:
	main.clock.minutes = hour * 60.0
	await get_tree().process_frame
	await get_tree().process_frame              # the signal comes before anybody's _process()
	main.player.exposure.update()


func _daylight(main: Main) -> Daylight:
	return main.get_node(^"Daylight") as Daylight


func _hold(main: Main, id: StringName) -> void:
	main.player.inventory.load_dict({})
	main.player.inventory.grid.add(ItemDatabase.make(id))
	check(main.player.inventory.equip(main.player.inventory.grid.stacks[0]), "%s in hand" % id)
	main.player.exposure.update()


# --- the clock ------------------------------------------------------------------------------

func test_clock_counts_days_and_hours() -> void:
	var clock := GameClock.new()
	add_child(clock)
	clock.set_physics_process(false)
	check(clock.day == 1 and clock.hour == 10.0 and clock.get_time_text() == "10:00", "begins on day 1 at 10:00")
	clock.advance(125.0)
	check(clock.get_time_text() == "12:05" and clock.day == 1, "125 minutes later: %s" % clock.get_time_text())
	clock.advance(12.0 * 60.0)
	check(clock.get_time_text() == "00:05" and clock.day == 2, "past midnight: day %d %s" % [clock.day, clock.get_time_text()])
	clock.advance(GameClock.MINUTES_PER_DAY * 9.0)
	check(clock.day == 11 and clock.get_time_text() == "00:05", "nine days later")
	clock.minutes = 1439.99
	check(clock.get_time_text() == "23:59" and clock.day == 1, "one breath before midnight: %s" % clock.get_time_text())


func test_length_of_a_day() -> void:
	var clock := GameClock.new()
	add_child(clock)
	for length: float in [30.0, 60.0, 120.0]:
		SandboxSettings.active.day_minutes = length
		var before := clock.minutes
		await seconds(2.0)
		check_near(clock.minutes - before, 2.0 * 1440.0 / (length * 60.0), 0.05, "two seconds of a day of %d minutes" % length)


func test_ticks_come_evenly() -> void:
	var clock := GameClock.new()
	add_child(clock)
	clock.set_physics_process(false)
	var times: Array[float] = []
	clock.ticked.connect(func() -> void: times.append(clock.minutes))
	for step: float in [0.1, 0.3, 0.05, 7.0, 0.049, 60.0, 0.5]:
		clock.advance(step)
	check(times.size() == int(67.999 / GameClock.TICK_MINUTES), "%d ticks in 68 minutes" % times.size())
	for i in times.size():
		check_near(times[i], 600.0 + (i + 1) * GameClock.TICK_MINUTES, 0.0001, "tick %d" % i)


func test_time_stands_still_in_a_pause() -> void:
	var main := await start_game()
	main.set_paused(true)
	var before := main.clock.minutes
	await seconds(1.0)
	check(main.clock.minutes == before, "paused")
	main.set_paused(false)
	await seconds(1.0)
	check(main.clock.minutes > before, "and goes on")


func test_time_is_saved() -> void:
	var main := await start_game()
	check(main.clock.day == 1 and main.clock.hour < 10.1, "a new game begins in the morning")
	SandboxSettings.active.day_minutes = 120.0
	main.clock.minutes = 3.0 * 1440.0 + 21.0 * 60.0 + 34.0
	check(main.save_game(), "saved")
	main.start_session(SandboxSettings.new())
	check(main.clock.day == 1 and SandboxSettings.active.day_minutes == 60.0, "another game has its own time")
	check(main.load_game(), "loaded")
	check(main.clock.day == 4 and main.clock.get_time_text() == "21:34" and SandboxSettings.active.day_minutes == 120.0,
			"day %d %s" % [main.clock.day, main.clock.get_time_text()])
	await get_tree().process_frame
	await get_tree().process_frame
	check(_daylight(main).brightness == 0.0, "and it is dark at once")


func test_time_on_the_screen() -> void:
	var main := await start_game()
	var label := main.hud.get_node(^"%Clock") as Label
	main.clock.minutes = 1440.0 + 7.0 * 60.0 + 5.0
	for locale: String in ["en", "mn"]:
		TranslationServer.set_locale(locale)
		for touch_mode: bool in [false, true]:
			main.set_touch_mode(touch_mode)
			await get_tree().process_frame
			await get_tree().process_frame
			check("2" in label.text and "07:05" in label.text and "HUD" not in label.text, "shows '%s'" % label.text)
			var panel := (main.hud.get_node(^"%Time") as Control).get_global_rect()
			check(get_viewport().get_visible_rect().encloses(panel), "on the screen: %s" % panel)
			for other: NodePath in [^"%Bars", ^"%Weapon"]:
				check(not panel.intersects((main.hud.get_node(other) as Control).get_global_rect()), "clear of %s" % other)
	TranslationServer.set_locale("en")


# --- light ------------------------------------------------------------------------------------

func test_daylight_over_a_day() -> void:
	var main := await start_game()
	var daylight := _daylight(main)
	main.weather.set_type(WeatherType.find(&"clear"), 1000.0, true)
	for hour: float in [10.0, 12.0, 15.0]:
		await _set_time(main, hour)
		check(daylight.color.is_equal_approx(Color.WHITE) and daylight.brightness == 1.0, "%d:00 is full day: %s" % [hour, daylight.color])
	for hour: float in [0.0, 3.0, 6.0, 20.5, 23.9]:
		await _set_time(main, hour)
		check(daylight.brightness == 0.0, "%.1f is night" % hour)
		check(daylight.color.b > 0.35, "but the player can still make something out")
	for hour: float in [8.2, 17.5]:
		await _set_time(main, hour)
		check(daylight.brightness > 0.1 and daylight.brightness < 0.9, "%.1f is twilight: %.2f" % [hour, daylight.brightness])
	var last := daylight.color
	for i in 24 * 12 + 1:                 # no jumps, midnight included
		await _set_time(main, fposmod(17.5 + i / 12.0, 24.0))
		var now := daylight.color
		check(absf(now.get_luminance() - last.get_luminance()) < 0.09, "jump at %.2f h" % fposmod(17.5 + i / 12.0, 24.0))
		last = now


func test_interface_is_not_tinted() -> void:
	var main := await start_game()
	check(_daylight(main).get_canvas() == main.district.get_canvas(), "daylight belongs to the world")
	for layer: CanvasLayer in [main.hud, main.inventory_screen, main.menu, main.notices, main.touch_controls]:
		check(layer.get_canvas() != main.district.get_canvas(), "%s has a canvas of its own" % layer.name)


func test_lights_matter_only_in_the_dark() -> void:
	var main := await start_game()
	await remove_zombies(main)
	var eyes := main.player.get_node(^"NightEyes") as WorldLight
	await _set_time(main, 12.0)
	await get_tree().process_frame
	check(not eyes.enabled, "nothing to add by day")
	await _set_time(main, 23.0)
	await get_tree().process_frame
	check(eyes.enabled and eyes.energy > 0.2, "a little at night")


func test_light_stays_on_its_side_of_the_wall() -> void:
	var main := await start_game()
	await remove_zombies(main)
	await _set_time(main, 23.0)
	var eyes := main.player.get_node(^"NightEyes") as WorldLight
	var building := get_tree().get_nodes_in_group(&"buildings").filter(func(node: Building) -> bool: return "apartment" in node.entity_id)[0] as Building
	var inside := [building.get_node(^"Floor"), building.get_node(^"BackWalls"), building.get_node(^"BackWalls/West"), building.get_node(^"Furniture").get_child(0).get_node(^"Visual")]
	var outside := [main.district.get_node(^"Ground"), building.get_node(^"FrontWalls"), building.get_node(^"Upper")]
	put(main.player, Vector2(12.0, 14.0))
	await seconds(0.4)
	check(inside.all(func(node: CanvasItem) -> bool: return node.light_mask & eyes.range_item_cull_mask == 0), "from the yard nothing indoors is lit")
	check(outside.all(func(node: CanvasItem) -> bool: return node.light_mask & eyes.range_item_cull_mask != 0), "but the yard and the facade are")
	put(main.player, Vector2(9.5, 9.0))
	await seconds(0.4)
	check(inside.all(func(node: CanvasItem) -> bool: return node.light_mask & eyes.range_item_cull_mask != 0), "indoors it is the room")
	check(outside.all(func(node: CanvasItem) -> bool: return node.light_mask & eyes.range_item_cull_mask == 0), "and not the street")
	for part: String in ["Animator", "Animator/HeldItem", "Animator/Coat", "Animator/Bag", "Shadow"]:
		check((main.player.get_node(NodePath(part)) as CanvasItem).light_mask == WorldLight.ANYWHERE, "%s is lit everywhere" % part)


func test_flashlight() -> void:
	var main := await start_game()
	await remove_zombies(main)
	put(main.player, Vector2(10.0, 12.6))
	var beam := main.player.get_node(^"HeldLight") as HeldLight
	await _set_time(main, 23.0)
	_hold(main, &"hammer")
	await get_tree().process_frame
	check(not beam.enabled and main.player.exposure.light == 0.0, "a hammer gives no light")
	_hold(main, &"flashlight")
	await get_tree().process_frame
	await get_tree().process_frame
	check(beam.enabled and beam.energy > 0.7, "the flashlight does: %.2f" % beam.energy)
	check(main.player.exposure.light == 1.0, "and shows where its owner is")
	check((main.player.get_node(^"Animator/HeldItem") as CanvasItem).visible, "it is drawn in the hand")
	check_near(beam.texture.get_width() * beam.texture_scale / Iso.PX_PER_M * 0.5, 9.0, 0.01, "it reaches as far as it says")
	for facing in Facing.COUNT:
		main.player.face(Facing.to_ground(facing))
		await get_tree().process_frame
		await get_tree().process_frame
		check(beam.texture.resource_path.ends_with("_%s.png" % Facing.SUFFIXES[facing]), "points %s: %s" % [Facing.SUFFIXES[facing], beam.texture.resource_path])
	await _set_time(main, 12.0)
	await get_tree().process_frame
	check(not beam.enabled, "off by day")


func test_beams_point_the_right_way() -> void:
	for facing in Facing.COUNT:
		var image := (load("res://assets/prototype/fx/light_beam_%s.png" % Facing.SUFFIXES[facing]) as Texture2D).get_image()
		var sum := Vector2.ZERO
		for y in image.get_height():
			for x in image.get_width():
				var level := image.get_pixel(x, y).r
				sum += Vector2(x + 0.5 - image.get_width() * 0.5, y + 0.5 - image.get_height() * 0.5) * level
		check(absf(Iso.to_ground(sum).angle_to(Facing.to_ground(facing))) < 0.05, "%s points along %s" % [Facing.SUFFIXES[facing], sum])
		check(image.get_pixel(0, 0).r == 0.0 and image.get_pixel(image.get_width() - 1, image.get_height() - 1).r == 0.0, "ends before the edge")


# --- zombies ------------------------------------------------------------------------------------

func test_zombies_see_less_in_the_dark() -> void:
	var zombie := add_zombie(Vector2.ZERO, Vector2.RIGHT)
	var far := Iso.to_screen(Vector2(9.0, 0))
	check(zombie.perception.can_see(far, Vector2.RIGHT, 1.0), "9 m by day")
	check(not zombie.perception.can_see(far, Vector2.RIGHT, 0.0), "9 m at night")
	check(zombie.perception.can_see(Iso.to_screen(Vector2(4.5, 0)), Vector2.RIGHT, 0.0), "4.5 m at night")
	check(zombie.perception.can_see(Iso.to_screen(Vector2(-1.5, 0)), Vector2.RIGHT, 0.0), "right behind it, even at night")


func test_sneaking_past_at_night() -> void:
	var main := await start_game()
	for hour: float in [12.0, 23.0]:
		for item: StringName in [&"hammer", &"flashlight"]:
			await remove_zombies(main)
			put(main.player, Vector2(12.0, 21.0))
			await _set_time(main, hour)
			_hold(main, item)
			main.player.health.current = 100.0
			var zombie := main.spawn_zombie(Iso.tile_to_screen(Vector2(17.5, 21.0)), ZombieConfig.find(&"walker"))
			var noticed := false
			for _i in 120:                      # it would look around or walk off by itself
				noticed = noticed or zombie.state_id not in [&"idle", &"roam"]
				if not noticed:
					zombie.halt()
					zombie.face(Iso.direction(zombie.global_position, main.player.global_position))
				await get_tree().physics_frame
			check(noticed == (hour == 12.0 or item == &"flashlight"), "%.0f h with %s: %s" % [hour, item, zombie.state_id])


func test_firelight_gives_the_player_away() -> void:
	var main := await start_game()
	await remove_zombies(main)
	put(main.player, Vector2(10.0, 12.6))
	await _set_time(main, 23.0)
	_hold(main, &"hammer")
	var fire := WorldLight.new()
	fire.texture = load("res://assets/prototype/fx/light_pool.png")
	fire.radius_m = 5.0
	main.district.sorted.add_child(fire)
	fire.global_position = main.player.global_position + Iso.to_screen(Vector2(1, 0))
	main.player.exposure.update()
	check(main.player.exposure.light > 0.9, "next to the fire")
	fire.global_position = main.player.global_position + Iso.to_screen(Vector2(4, 0))
	main.player.exposure.update()
	check(main.player.exposure.light > 0.1 and main.player.exposure.light < 0.5, "at its edge: %.2f" % main.player.exposure.light)
	fire.is_lit = false
	main.player.exposure.update()
	check(main.player.exposure.light == 0.0, "when it is out")


func test_far_sounds_follow_the_hour() -> void:
	var main := await start_game()
	main.clock.minutes = 22.0 * 60.0
	await get_tree().process_frame
	await get_tree().process_frame
	check((main.get_node(^"Ambience") as Ambience).hour >= 22.0, "the city knows that it is night")


func test_figures_stand_out_in_the_dark() -> void:
	var main := await start_game()
	var edge := func() -> float: return (main.get_node(^"Daylight") as Daylight).figures.get_shader_parameter(&"strength")
	main.clock.advance(fposmod(12.0 - main.clock.hour, 24.0) * 60.0)
	await get_tree().process_frame
	check(edge.call() == 0.0, "no pale edges at noon")
	main.clock.advance(11.0 * 60.0)
	await get_tree().process_frame
	check(edge.call() > 0.9, "but at night: %.2f" % edge.call())


func test_the_street_steps_back_behind_a_room() -> void:
	var main := await start_game()
	var ground := main.district.get_node(^"Ground") as CanvasItem
	var inside := main.district.sorted.get_node(^"ApartmentBlock") as CanvasItem
	var other := main.district.sorted.get_node(^"GerA") as CanvasItem
	put(main.player, Vector2(10.0, 12.6))
	await seconds(0.8)
	check(ground.modulate == Color.WHITE, "full light outside")
	put(main.player, Vector2(7.0, 4.6))
	await seconds(0.7)
	check(ground.modulate.is_equal_approx(District.SEEN_FROM_INSIDE) and other.modulate.is_equal_approx(District.SEEN_FROM_INSIDE), "darker from inside")
	check(inside.modulate == Color.WHITE and main.player.modulate == Color.WHITE, "but not the room and who is in it")
	put(main.player, Vector2(10.0, 13.5))
	await seconds(0.7)
	check(ground.modulate.is_equal_approx(Color.WHITE) and other.modulate.is_equal_approx(Color.WHITE), "and back")
