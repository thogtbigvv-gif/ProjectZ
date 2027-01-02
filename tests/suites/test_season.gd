extends TestSuite
## The great cold: when it comes, what it does to the weather, the house and the body, and that a
## saved game goes on where it was. See Season.

const SETTINGS_SEED := 4711


func _go_to(main: Main, day: int, hour: float) -> void:
	main.clock.load_state({minutes = ((day - 1) * 24.0 + hour) * 60.0})
	main.season._update()
	main.weather._blend(1.0)


func _start() -> Main:
	var main := await start_story()
	main.season.is_paused = false
	main.story.is_paused = true
	return main


func test_a_week_as_always_then_worse_every_day() -> void:
	var main := await _start()
	var season := main.season
	_go_to(main, 1, 12.0)
	check(season.phase == Season.Phase.PREPARE and season.get_days_left() == 7, "seven days on the first")
	check(is_zero_approx(season.temperature) and is_equal_approx(season.sight, 1.0), "an ordinary winter")
	_go_to(main, 7, 8.0)
	check(season.get_days_left() == 1 and is_zero_approx(season.temperature), "the last morning is like every other")
	_go_to(main, 7, 21.0)
	check(season.temperature < -2.0 and season.phase == Season.Phase.PREPARE, "in the evening one feels it coming")
	var before := {}
	for day in [7, 8, 9, 10]:
		_go_to(main, day, 15.0)
		var now := {outside = main.weather.outdoor_temperature, wind = season.wind, snow = season.snowfall, sight = season.sight, bite = season.bite, depth = season.depth}
		if not before.is_empty():
			check(now.outside < before.outside - 2.0, "day %d is colder: %.1f after %.1f" % [day, now.outside, before.outside])
			check(now.wind > before.wind and now.snow > before.snow and now.sight < before.sight, "more wind and snow, less to see on day %d" % day)
			check(now.bite >= before.bite and now.depth > before.depth, "deeper snow on day %d" % day)
		before = now
	check(season.phase == Season.Phase.FREEZE and season.is_great_cold(), "it is the great cold")
	check(before.outside < -40.0, "nobody is outside at %.1f" % before.outside)


func test_it_says_when_it_begins() -> void:
	var main := await _start()
	var phases: Array[int] = []
	main.season.phase_changed.connect(func(phase: int) -> void: phases.append(phase))
	_go_to(main, 7, 23.5)
	check(phases.is_empty(), "not yet")
	_go_to(main, 8, 0.1)
	main.clock.ticked.emit()
	check(phases == [Season.Phase.FREEZE], "once: %s" % [phases])


func test_the_weather_has_no_mild_days_any_more() -> void:
	var main := await _start()
	_go_to(main, 10, 12.0)
	for type in WeatherType.get_all():
		main.weather.set_type(type, 5.0, true)
		check(main.weather.wind >= main.season.wind - 0.01 and main.weather.sight <= main.season.sight + 0.01, "%s is a storm as well" % type.id)
		check(main.weather.outdoor_temperature < -40.0, "%s: %.1f" % [type.id, main.weather.outdoor_temperature])


func test_it_holds_until_it_thaws() -> void:
	var main := await _start()
	var season := main.season
	_go_to(main, 10, 9.0)
	season.shut()
	check(season.is_shut_in() and is_equal_approx(season.get_days_until_thaw(), season.hold_days), "from now on")
	_go_to(main, 13, 9.0)
	check(is_equal_approx(season.get_days_held(), 3.0) and is_equal_approx(season.get_days_until_thaw(), season.hold_days - 3.0), "three days later")
	check(season.get_severity() > 0.9 and season.depth > 0.95, "nothing better yet")
	_go_to(main, 16, 9.0)
	season.thaw()
	check(season.phase == Season.Phase.THAW and not season.is_great_cold(), "over")
	var cold := season.temperature
	_go_to(main, 17, 9.0)
	check(season.temperature > cold * 0.6 and season.depth > 0.3, "milder the next day, but the snow is still there")
	_go_to(main, 22, 9.0)
	check(is_zero_approx(season.temperature) and is_zero_approx(season.depth) and is_equal_approx(season.sight, 1.0), "an ordinary winter again")


func test_saved_in_every_phase() -> void:
	var main := await _start()
	var season := main.season
	for moment: Array in [[3, 12.0, &""], [8, 14.0, &""], [10, 10.0, &"shut"], [12, 3.0, &""], [16, 12.0, &"thaw"], [17, 12.0, &""]]:
		_go_to(main, moment[0], moment[1])
		if not (moment[2] as StringName).is_empty():
			season.call(moment[2])
		var state: Dictionary = JSON.parse_string(JSON.stringify(season.save_state()))
		var was := [season.phase, season.get_days(), season.temperature, season.depth, season.get_days_until_thaw()]
		season.load_state({})
		season.load_state(state)
		var now := [season.phase, season.get_days(), season.temperature, season.depth, season.get_days_until_thaw()]
		for i in was.size():
			check(absf(float(was[i]) - float(now[i])) < 0.01, "day %d: value %d is %s, was %s" % [moment[0], i, now[i], was[i]])


func test_an_older_game_gets_time_to_prepare() -> void:
	var main := await _start()
	_go_to(main, 3, 12.0)
	main.season.begin_late()
	check(main.season.winter_day == 8, "whoever is on the third day has the whole week")
	_go_to(main, 30, 12.0)
	main.season.begin_late()
	check(main.season.phase == Season.Phase.PREPARE and main.season.get_days_left() == Season.GRACE_DAYS, "whoever has lived for a month has some days")


func test_bodies_and_rooms_feel_it() -> void:
	var main := await _start()
	var player := main.player
	put(player, Vector2(30, 30))
	var lost := {}
	for day in [6, 10]:
		_go_to(main, day, 12.0)
		player.body_temperature.set_value(BodyTemperatureComponent.NORMAL)
		for _i in 240:                               # two minutes
			player.body_temperature.advance(0.5)
		lost[day] = BodyTemperatureComponent.NORMAL - player.body_temperature.value
	check(lost[10] > lost[6] * 2.5, "two minutes outside cost %.2f degrees instead of %.2f" % [lost[10], lost[6]])
	var climate := Home.find(main).building.get_climate()
	_go_to(main, 6, 12.0)
	var usual := climate.get_shelter()
	_go_to(main, 11, 12.0)
	check(climate.get_shelter() > usual + 6.0, "the snow against the walls keeps some of the wind off")


func test_nothing_changes_while_it_is_paused() -> void:
	var main := await _start()
	main.season.is_paused = true
	_go_to(main, 20, 12.0)
	check(is_zero_approx(main.season.temperature) and main.season.phase == Season.Phase.PREPARE, "no great cold in tests about something else")


# --- what one sees and hears of it -----------------------------------------------------------------

func test_snow_rises() -> void:
	var main := await start_story()
	main.season.is_paused = false
	var cover := main.get_node(^"SnowCover") as SnowCover
	var layer := main.district.get_node(^"Decals/DeepSnow") as CanvasItem
	var road := Iso.tile_to_screen(Vector2(40.5, 22.5)) + main.district.global_position
	check(not layer.visible and cover.levels[SnowCover.WINTER] == 0, "the ground as it always was")
	check(main.district.get_ground(road).id != &"snow", "the street is bare")
	var seen: Array[int] = []
	var covers: Array[float] = []
	for day: float in [7.5, 9.0, 10.3, 10.9]:
		main.clock.load_state({minutes = (day - 1.0) * Season.MINUTES_PER_DAY})
		main.season._update()
		cover.refresh()
		seen.append(get_tree().get_nodes_in_group(&"upgrade_parts").filter(func(part: UpgradePart) -> bool: return part.upgrade == SnowCover.WINTER and part.is_there()).size())
		covers.append(cover.get_cover())
	check(seen[0] == 0 and seen[1] > 0 and seen[2] > seen[1] and seen[3] >= seen[2], "more and more lies against the house: %s" % [seen])
	check(covers[1] > covers[0] and covers[3] == 1.0 and layer.visible, "until nothing is bare any more: %s" % [covers])
	check(main.district.get_ground(road).id == &"snow" and main.district.is_snow_at(road), "he walks in snow, and leaves footprints, where the street was")
	main.season.shut()
	main.season.thaw()
	main.clock.minutes += Season.MINUTES_PER_DAY * (Season.MELT_DAYS + 1.0)
	main.season._update()
	cover.refresh()
	check(cover.levels[SnowCover.WINTER] == 0 and not layer.visible, "and it melts")


func test_frost_follows_the_fire() -> void:
	var main := await start_story()
	main.season.is_paused = false
	var cover := main.get_node(^"SnowCover") as SnowCover
	var climate := main.sister.home.building.get_climate()
	main.clock.load_state({minutes = 8.5 * Season.MINUTES_PER_DAY})
	main.season._update()
	var found: Array[int] = []
	for degrees: float in [20.0, 5.0, 12.0, 20.0]:
		climate.temperatures.fill(degrees)
		cover.refresh()
		found.append(cover.levels[SnowCover.FROST])
	check(found == [1, 2, 2, 1], "thick while it is cold inside, and it takes a while to melt: %s" % [found])
	climate.temperatures.fill(-8.0)
	cover.refresh()
	check(cover.levels[SnowCover.HOAR] == 1, "white walls in the store room")


func test_sounds_of_the_great_cold() -> void:
	var main := await start_story()
	var ambience := main.get_node(^"Ambience") as Ambience
	var heard := func(wind: float, severity: float) -> Array:
		ambience.wind = wind
		ambience.severity = severity
		ambience.is_indoors = true
		var found := {}
		for _i in 200:
			found[ambience.pick_event().sound] = true
		return found.keys()
	var before: Array = heard.call(0.9, 0.0)
	var after: Array = heard.call(0.9, 0.9)
	for sound: StringName in [&"house_groan", &"frost_crack", &"wind_howl"]:
		check(sound not in before and sound in after, "%s only in the great cold" % sound)
