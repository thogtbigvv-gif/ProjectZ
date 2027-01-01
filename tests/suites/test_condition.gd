extends TestSuite
## What the interface says about the survivor: levels, words, causes, forecasts and the
## parts that show them.


func after_each() -> void:
	SandboxSettings.active = SandboxSettings.new()
	TranslationServer.set_locale("en")
	get_window().size = Vector2i(1280, 720)
	await super()


func _calm_game() -> Main:
	var main := await start_game()
	await remove_zombies(main)
	return main


func _texts(lines: Array[Condition.Line]) -> Array:
	return lines.map(func(line: Condition.Line) -> String: return line.text)


# --- levels and words ----------------------------------------------------------------------------

func test_levels_follow_the_rules() -> void:
	var main := await _calm_game()
	var player := main.player
	check(Condition.get_alerts(player).is_empty(), "nothing to say about somebody who is well: %s" % [_texts(Condition.get_alerts(player))])
	player.needs.set_values(player.needs.weak_below - 1.0, 5.0)
	check(Condition.of_need(player, player.needs.satiety) == Condition.Level.WARN and Condition.of_need(player, player.needs.hydration) == Condition.Level.DANGER, "hungry, and nearly dead of thirst")
	player.health.current = player.config.limp_below - 1.0
	check(Condition.of_health(player) == Condition.Level.DANGER and player.is_limping(), "limping is danger")
	player.stamina.spend(1000.0)
	player.rest.set_value(1.0)
	player.body_temperature.set_value(33.0)
	var alerts := Condition.get_alerts(player)
	check(_texts(alerts).size() == 6, "every trouble has a word: %s" % [_texts(alerts)])
	for i in range(1, alerts.size()):
		check(not (alerts[i].level == Condition.Level.DANGER and alerts[i - 1].level != Condition.Level.DANGER), "the worst come first")
	var report := _texts(Condition.get_report(player))
	check(report.size() == 6 + 3, "and a sentence, with cold, supplies and daylight: %s" % [report])
	check(_texts(Condition.get_summary(player)).size() == 4, "the summary puts all troubles into one line")


func test_every_trouble_has_words_in_both_languages() -> void:
	for locale: String in ["en", "mn"]:
		TranslationServer.set_locale(locale)
		for trouble: String in ["WOUNDED", "BREATHLESS", "THIRSTY", "PARCHED", "HUNGRY", "STARVING", "CHILLED", "COLD", "FREEZING", "DYING", "TIRED", "WORN_OUT", "LOADED"]:
			for prefix: String in ["STATE_", "EFFECT_"]:
				check(tr(prefix + trouble) != prefix + trouble, "%s: %s%s" % [locale, prefix, trouble])
		for cause: String in ["ZOMBIE", "COLD", "THIRST", "HUNGER", "WOUNDS"]:
			check(tr("DEATH_BY_" + cause) != "DEATH_BY_" + cause, "%s: death by %s" % [locale, cause])


func test_being_hunted_comes_first() -> void:
	var main := await _calm_game()
	main.player.needs.set_values(20.0, 20.0)
	var zombie := main.spawn_zombie(main.player.global_position + Iso.to_screen(Vector2(6.0, 0.0)), ZombieConfig.find(&"walker"))
	zombie.set_physics_process(false)
	check(tr("STATE_HUNTED") not in _texts(Condition.get_alerts(main.player)), "it only stands there")
	zombie.change_state(&"search")
	check(tr("STATE_SEARCHED") in _texts(Condition.get_alerts(main.player)), "searching")
	zombie.change_state(&"chase")
	check(Condition.get_alerts(main.player)[0].text == tr("STATE_HUNTED"), "hunting")
	zombie.global_position = main.player.global_position + Iso.to_screen(Vector2(60.0, 0.0))
	check(tr("STATE_HUNTED") not in _texts(Condition.get_alerts(main.player)), "nobody knows of one that far away")


# --- on the HUD ----------------------------------------------------------------------------------

func _get_alert_rows(main: Main) -> Array:
	main.hud._alert_left = 0.0
	main.hud.refresh()
	return main.hud.get_node(^"%Alerts/Rows").get_children().filter(func(row: ReportLine) -> bool: return row.visible)


## Being out of breath passes in seconds. It must not hide that he is freezing.
func test_what_passes_is_named_last() -> void:
	var main := await _calm_game()
	var player := main.player
	player.set_physics_process(false)
	player.health.current = 20.0
	player.needs.set_values(20.0, 20.0)
	player.stamina.spend(1000.0)
	player.body_temperature.set_value(35.0)
	var texts := _texts(Condition.get_alerts(player))
	check(texts.size() == 5 and texts[-1] == tr("STATE_BREATHLESS"), "out of breath comes last: %s" % [texts])
	var shown := _get_alert_rows(main).map(func(row: ReportLine) -> String: return row.text)
	check(shown.size() == Hud.MOST_ALERTS and texts[3] in shown and tr("STATE_BREATHLESS") not in shown, "the cold is on the HUD: %s" % [shown])
	check((_get_alert_rows(main)[-1] as ReportLine)._aside.text == "+1", "and that there is one more")
	player.stamina.restore(player.stamina.maximum, false)
	check(not (_get_alert_rows(main)[-1] as ReportLine)._aside.visible, "four fit")


## The word and the gauge have the same icon and the same colour.
func test_every_word_has_the_icon_of_its_gauge() -> void:
	var main := await _calm_game()
	var player := main.player
	player.set_physics_process(false)
	var gauges := {&"food": main.hud.get_node(^"%Needs/Satiety"), &"water": main.hud.get_node(^"%Needs/Hydration"), &"warmth": main.hud.get_node(^"%Needs/Warmth"),
		&"rest": main.hud.get_node(^"%Needs/Rest"), &"health": main.hud.get_node(^"%Health"), &"stamina": main.hud.get_node(^"%Stamina")}
	for id in Condition.ICONS:
		check(Mark.get_texture(Condition.ICONS[id]) != null, id)
	for bad: float in [0.0, 1.0]:
		player.health.current = lerpf(20.0, 100.0, bad)
		player.needs.set_values(lerpf(20.0, 3.0, bad), lerpf(3.0, 20.0, bad))
		player.body_temperature.set_value(lerpf(35.6, 30.0, bad))
		player.rest.set_value(lerpf(2.0, 20.0, bad))
		main.hud.refresh()
		for line in Condition.get_alerts(player):
			check(not line.icon.is_empty(), "an icon for " + line.text)
			if line.icon in gauges:
				var bar := gauges[line.icon] as StatBar
				check(bar.icon == Mark.get_texture(line.icon), "%s: the icon of the gauge" % line.text)
				check(bar.level == line.level, "%s: and its colour, %d and %d" % [line.text, bar.level, line.level])


## What kills is not told by its colour alone.
func test_what_is_deadly_moves() -> void:
	var main := await _calm_game()
	var player := main.player
	player.needs.set_values(20.0, 5.0)
	await seconds(0.3)
	var water := main.hud.get_node(^"%Needs/Hydration") as StatBar
	var food := main.hud.get_node(^"%Needs/Satiety") as StatBar
	check(water.level == Condition.Level.DANGER and water._pulse > 0.0, "nearly dead of thirst: it glows")
	check(food.level == Condition.Level.WARN and food._pulse == 0.0, "only hungry: it does not")


## All troubles at once, in both languages, on small and long phones.
func test_the_words_fit_beside_everything_else() -> void:
	var main := await _calm_game()
	var player := main.player
	player.set_physics_process(false)
	player.health.current = 20.0
	player.needs.set_values(0.0, 0.0)
	player.stamina.spend(1000.0)
	player.rest.set_value(1.0)
	player.body_temperature.set_value(29.0)
	var before := get_window().size
	for is_touch: bool in [false, true]:
		main.set_touch_mode(is_touch)
		for locale: String in ["en", "mn"]:
			TranslationServer.set_locale(locale)
			for window: Vector2i in [Vector2i(1280, 720), Vector2i(800, 480), Vector2i(2400, 1080), Vector2i(1024, 768)]:
				get_window().size = window
				await get_tree().process_frame
				_get_alert_rows(main)
				await get_tree().process_frame
				await get_tree().process_frame
				var alerts := (main.hud.get_node(^"%Alerts") as Control).get_global_rect()
				var screen := (main.hud.get_node(^"Safe") as Control).get_global_rect()
				var about := "%s, touch %s, %s" % [locale, is_touch, window]
				check(screen.encloses(alerts), "%s: on the screen, %s in %s" % [about, alerts, screen])
				check(not alerts.intersects((main.hud.get_node(^"%Time") as Control).get_global_rect()), about + ": not over the time")
				for row: ReportLine in _get_alert_rows(main):
					check(row._label.get_line_count() == 1 and row._label.size.x >= row._label.get_minimum_size().x, "%s: whole words: %s" % [about, row.text])
				if is_touch:
					for button: Control in main.touch_controls.find_children("*", "TouchActionButton", true, false):
						check(not button.is_visible_in_tree() or not alerts.intersects(button.get_global_rect()), "%s: not over %s" % [about, button.name])
	get_window().size = before
	TranslationServer.set_locale("en")
	main.set_touch_mode(false)


# --- why it is cold ------------------------------------------------------------------------------

func test_what_the_cold_comes_from() -> void:
	var main := await _calm_game()
	var player := main.player
	put(player, Vector2(20.0, 20.0))
	main.weather.set_type(WeatherType.find(&"overcast"), 100.0, true)
	player.body_temperature.deficit = 20.0
	check(Condition.get_cause_of_cold(player) == "REPORT_COLD_CLOTHES", "thin clothes: " + Condition.get_cause_of_cold(player))
	player.body_temperature.deficit = 2.0
	player.needs.set_values(0.0, 100.0)
	main.weather.set_type(WeatherType.find(&"snowstorm"), 100.0, true)
	check(Condition.get_cause_of_cold(player) == "REPORT_COLD_WIND", "a storm: " + Condition.get_cause_of_cold(player))
	put(player, Vector2(7.0, 4.6))
	check(Condition.get_cause_of_cold(player) == "REPORT_COLD_HUNGER", "no wind in a room, but an empty stomach: " + Condition.get_cause_of_cold(player))
	player.body_temperature.deficit = 0.0
	check(tr("REPORT_WARM_ENOUGH") in Condition.get_warmth_line(player).text, "or nothing at all")


# --- forecasts -------------------------------------------------------------------------------------

## The forecast is only worth something if the survivor really gets that far.
func test_supplies_last_as_long_as_promised() -> void:
	var main := await _calm_game()
	var player := main.player
	player.inventory.load_dict({})
	check(Condition.get_supply_hours(player) == Vector2.ZERO, "an empty bag")
	player.inventory.grid.add(ItemDatabase.make(&"canned_beef", 2))
	var food := ItemDatabase.get_item(&"canned_beef").find(ConsumableProperties) as ConsumableProperties
	player.needs.hunger_factor = 1.0
	var in_the_warm := Condition.get_supply_hours(player).x
	player.needs.hunger_factor = 1.5
	var hours := Condition.get_supply_hours(player)
	check_near(hours.x, in_the_warm / 1.5, 0.01, "who freezes eats more")
	player.needs.set_values(food.satiety * 2.0, 100.0)
	var before := main.clock.minutes
	var seconds_needed := hours.x * 60.0 / main.clock.get_speed()
	player.needs.advance(seconds_needed * 0.98)
	check(player.needs.satiety > 0.0 and player.needs.satiety < 4.0, "after %.1f h there is %.1f left" % [hours.x * 0.98, player.needs.satiety])
	check(main.clock.minutes == before, "only the needs moved on")


func test_dawn_and_dusk() -> void:
	var main := await _calm_game()
	var daylight := main.get_node(^"Daylight") as Daylight
	check(daylight.dawn > 7.0 and daylight.dawn < 10.0 and daylight.dusk > 16.0 and daylight.dusk < 19.0, "a winter day: %.1f to %.1f" % [daylight.dawn, daylight.dusk])
	main.clock.minutes = 12.0 * 60.0
	check(daylight.is_day() and is_equal_approx(daylight.get_hours_left(), daylight.dusk - 12.0), "at noon")
	main.clock.minutes = 23.0 * 60.0
	check(not daylight.is_day(), "night")
	check_near(daylight.get_hours_left(), daylight.dawn + 1.0, 0.01, "counts past midnight")
	main.clock.minutes = (daylight.dusk - 1.0) * 60.0
	check(Condition.get_daylight_line(main.player).level == Condition.Level.WARN, "an hour before dark is a warning")


func test_durations() -> void:
	check(Condition.get_time_text(6.7) == "6:42" and Condition.get_time_text(0.0) == "0:00", "hours and minutes")
	check(Condition.get_time_text(1.9999) == "2:00", "no 1:60: " + Condition.get_time_text(1.9999))
	check(Condition.get_duration_text(5.2) == "5 h" and Condition.get_duration_text(60.0) == "2.5 days", "hours, then days")


# --- parts -----------------------------------------------------------------------------------------

func test_a_bar_shows_what_changed() -> void:
	var bar := StatBar.new()
	bar.size = Vector2(100, 6)
	add_child(bar)
	bar.reset(0.5)
	bar.set_value(50.5, 100.0)
	check(bar.get(&"_gain_left") == 0.0, "half a point is not worth a flash")
	bar.set_value(80.0, 100.0)
	check(bar.get(&"_gain_left") > 0.0, "a meal is")
	bar.set_value(40.0, 100.0)
	check(bar.get(&"_shown_loss") >= 0.8, "a loss stays for a moment")
	for _i in 180:
		await get_tree().process_frame
	check_near(bar.get(&"_shown_loss"), 0.4, 0.001, "and drains away")
	bar.set_value(900.0, 100.0)
	check(bar.get_ratio() == 1.0, "never more than full")


func test_notices_stack() -> void:
	var main := await _calm_game()
	var toasts := main.notices.get_node(^"%Toasts") as Control
	main.notices.clear()
	for text: String in ["one", "two", "one", "three"]:
		main.notices.show_toast(text)
	check(toasts.get_child_count() == 3 and main.notices.get_toast() == "three", "three, the newest last, none twice")
	main.notices.show_toast("four")
	check(toasts.get_child_count() == 3 and toasts.get_child(0).get_meta(&"text") == "one", "the oldest gives way")
	main.notices.set_raised(true)
	main.notices.show_toast("five")
	main.notices.show_toast("six")
	check(toasts.get_child_count() == 1 and main.notices.get_toast() == "six", "one at a time beside the bag")


func test_letters_have_whole_pixels() -> void:
	await start_game()
	for size: Vector2i in [Vector2i(1280, 720), Vector2i(1366, 768), Vector2i(1600, 900), Vector2i(1920, 1080), Vector2i(2560, 1440), Vector2i(2340, 1080)]:
		get_window().size = size
		await get_tree().process_frame
		await get_tree().process_frame
		var pixels := get_viewport().get_stretch_transform().get_scale().x
		check_near(pixels, roundf(pixels), 0.01, "%s: device pixels per letter pixel" % size)
		check(pixels >= 2.0, "%s: large enough" % size)


func test_touch_mode_changes_every_text_at_once() -> void:
	var main := await _calm_game()
	main.set_touch_mode(true)
	var label := main.inventory_screen.get_node(^"%Weight") as Label
	await get_tree().process_frame
	check(UiStyle.is_touch and label.get_theme_font_size(&"font_size") == UiStyle.TEXT_TOUCH, "large for thumbs, not %d" % label.get_theme_font_size(&"font_size"))
	main.set_touch_mode(false)
	await get_tree().process_frame
	check(not UiStyle.is_touch and label.get_theme_font_size(&"font_size") == UiStyle.TEXT_PC, "small for a mouse")


func test_supplies_at_home_are_for_two() -> void:
	var main := await _calm_game()
	var player := main.player
	var home := main.sister.home
	player.inventory.load_dict({})
	check(home.is_inside(player.global_position), "he is at home")
	var days := Facts.get_food_days(home.get_stores())
	check(Condition.get_supplies_line(player).text.contains(Condition.get_duration_text(days * 24.0)), "the cupboards count: %s, %.1f days" % [Condition.get_supplies_line(player).text, days])
	put(player, Vector2(20.0, 20.5))
	var line := Condition.get_supplies_line(player)
	check(line.text == tr("REPORT_SUPPLIES") % [Condition.get_duration_text(0.0), Condition.get_duration_text(0.0)] and line.level == Condition.Level.WARN, "outside only the bag: " + line.text)


func test_a_day_begins() -> void:
	var main := await start_story()
	var daylight := main.get_node(^"Daylight") as Daylight
	main.notices.clear()
	main.clock.minutes = 1440.0 + (daylight.dawn - 0.05) * 60.0
	await seconds(0.2)
	check(not main.notices.get_toast().contains("2.") and Condition.get_morning_line(main.player, main.sister.home).text != main.notices.get_toast(), "not before it is light")
	main.clock.minutes = 1440.0 + (daylight.dawn + 0.05) * 60.0
	var is_told := func() -> bool: return main.notices.get_node(^"%Toasts").get_children().any(func(toast: Control) -> bool: return toast.get_meta(&"text").begins_with((tr("NOTICE_MORNING") % [2, 0, "", ""]).left(6)))
	check(await wait_for(is_told, 1.5), "the second day is told: " + main.notices.get_toast())
	await wait_for(func() -> bool: return not is_told.call(), 6.0)
	await seconds(1.0)
	check(not is_told.call(), "once")


## Hunger and cold hurt again and again. What helps against them stays open.
func test_hunger_closes_no_panel() -> void:
	var main := await start_story()
	var stove := main.sister.home.get_stove()
	put(main.player, Iso.screen_to_tile(stand_before(stove)))
	stove.interact(main.player)
	check(main.stove_panel.is_open(), "the stove")
	main.player.health.take_damage(1.0)
	main.hud.refresh()
	check(main.stove_panel.is_open(), "still open")
	check((main.hud.get_node(^"Hurt") as CanvasItem).modulate.a < 0.5, "and the picture does not turn red as from a bite")
	var zombie := main.spawn_zombie(main.player.global_position + Vector2(20, 0), load("res://entities/zombie/walker.tres"), &"biter")
	main.player.health.take_damage(1.0, zombie)
	check(not main.stove_panel.is_open(), "a bite closes it")
