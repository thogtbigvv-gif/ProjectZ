extends TestSuite
## What is told: that every text, condition and effect in data/story means something, that
## the chapters can be reached by playing, and that nothing is forgotten or said twice.

const WINDOWS: Array[Vector2i] = [Vector2i(1280, 720), Vector2i(1024, 768), Vector2i(2400, 1080)]
## What Story.run() and StoryTeller understand, with the number of words that have to follow.
const EFFECTS := {"flag": 1, "unflag": 1, "count": 1, "mark": 1, "joy": 1, "fear": 1, "bond": 1, "energy": 1, "illness": 1, "moment": 1, "remark": 1,
	"note": 1, "card": 1, "notice": 1, "learn": 2, "storm": 1, "give": 1, "nightmare": 0,
	"shots": 2, "blast": 1, "weather": 3, "voice": 2, "trail": 2, "door": 1, "leave": 3, "herd": 1, "steps": 0, "behind_the_wall": 0, "indoors": 0, "pane": 0, "lamp": 2, "crate": 0, "later": 3,
	"shut": 0, "thaw": 0, "tell": 1, "draught": 1, "spoil": 1, "portions": 2, "his": 2, "her": 2, "burst": 0, "basket": 0, "visitor": 0, "chill": 1}
## Topics that the code asks for by name; those it puts together are tested below.
const TOPICS: Array[StringName] = [&"talk", &"tale", &"tale_end", &"do_wrap_up", &"ask_yes", &"ask_no", &"comfort", &"comfort_calm", &"together", &"fed", &"fed_warm", &"fed_full", &"gift",
	&"medicine", &"left", &"leaving", &"greet", &"greet_late", &"harmed", &"built", &"drawing_done", &"visitor", &"tins", &"fire_low", &"helped_him", &"promise_kept", &"promise_late", &"spotted", &"looked_in", &"scared_window", &"drawn_together",
	&"race_start", &"race_her_good", &"race_her_none", &"race_his_good", &"race_his_none", &"race_won", &"race_lost", &"race_let", &"nightmare", &"scared_noise", &"scared_intruder", &"neighbour",
	&"radio", &"radio_dead", &"hare",
	&"shots", &"shots_signal", &"blast", &"steps_above", &"steps_below", &"behind_the_wall", &"in_that_house", &"pane", &"lamp", &"lost_things",
	&"day_well_spent", &"errand", &"alone", &"after_fight", &"hurt", &"weapon_broke", &"chilled", &"worn_out", &"empty", &"been_here", &"evaded", &"practised", &"made", &"mended", &"horde_signs", &"horde_here", &"horde_over", &"crate", &"salvaged",
	&"learned_endurance", &"learned_fight", &"learned_quiet", &"learned_search", &"learned_craft", &"learned_care", &"read_alone", &"read_together"]


func before_each() -> void:
	SandboxSettings.active = SandboxSettings.new()


func after_each() -> void:
	SandboxSettings.active = SandboxSettings.new()
	TranslationServer.set_locale("en")
	await super()


# --- what is written ---------------------------------------------------------------------------------

func test_every_text_exists_in_both_languages() -> void:
	var keys := _all_texts()
	check(keys.size() > 200, "%d texts" % keys.size())
	for locale: String in ["en", "mn"]:
		TranslationServer.set_locale(locale)
		for key in keys:
			check(tr(key) != key and not tr(key).is_empty(), "%s has no text in %s" % [key, locale])
	for key: String in ["SPEAKER_HER", "SPEAKER_HIM", "SPEAKER_RADIO", "SPEAKER_NEIGHBOUR", "TALE_TITLE", "TALK_NEXT", "TALK_END", "ENDING_TITLE", "ENDING_1", "ENDING_2", "ENDING_LIVED", "WOKE_SISTER", "WOKE_TINS"]:
		for locale: String in ["en", "mn"]:
			TranslationServer.set_locale(locale)
			check(tr(key) != key, "%s in %s" % [key, locale])


func test_every_condition_can_be_answered() -> void:
	var main := await start_story()
	var facts := Facts.of(main.story)
	for condition in _all_conditions():
		for part: Array in Conditions.parse(condition):
			check(Facts.is_known(part[0]), "nobody knows '%s' in '%s'" % [part[0], condition])
			var value: Variant = facts.get_value(part[0])
			check(value != null and (value is String) == (part[0] in ["part", "doing", "weather", "he_does", "horde", "season"]), "%s is %s" % [part[0], value])
		Conditions.is_met(condition, facts)
	var words := _all_words("flag.")
	var is_set := _all_effects().filter(func(effect: String) -> bool: return effect.begins_with("flag ")).map(func(effect: String) -> String: return effect.trim_prefix("flag "))
	for memento: Memento in get_tree().get_nodes_in_group(&"mementos"):
		is_set.append("looked_" + memento.id)
	is_set.append("birthday_gift")                  # SisterCare
	is_set.append("window_broke")                   # StoryTeller
	for flag in words:
		check(flag in is_set, "flag '%s' is asked for but never set" % flag)


func test_every_effect_does_something() -> void:
	for effect in _all_effects():
		var words := effect.split(" ", false)
		check(EFFECTS.has(words[0]) and words.size() - 1 >= EFFECTS[words[0]], "nobody understands '%s'" % effect)
		match words[0]:
			"remark", "tell":
				check(DialogueBook.get_topics().has(StringName(words[1])), "no lines about %s" % words[1])
			"give":
				check(ItemDatabase.get_item(StringName(words[1])) != null, "there is no %s" % words[1])
			"card":
				check(not StoryBook.get_card(words[1]).is_empty(), "there is no card %s" % words[1])


func test_there_is_something_to_say_about_everything() -> void:
	var main := await start_story()
	var topics := DialogueBook.get_topics()
	var needed := TOPICS.duplicate()
	for id in SisterActivity.get_all():
		if not SisterActivity.find(id).says.is_empty():
			needed.append(SisterActivity.find(id).says)
	for trouble: String in ["hungry", "cold", "weak", "ill", "afraid", "tired", "sad"]:
		needed.append(StringName("trouble_" + trouble))
	var mementos: Array[Node] = []
	mementos.assign(get_tree().get_nodes_in_group(&"mementos"))
	for plan in main.district.storeys.plans.slice(1):
		var storey := (load(plan.scene) as PackedScene).instantiate()
		add_child(storey)
		mementos.append_array(storey.find_children("*", "Memento", true, false))
	for memento: Memento in mementos:
		if memento.id != &"radio":
			needed.append(StringName("look_" + memento.id))
		check(tr(memento.name_key) != memento.name_key, "%s has a name" % memento.id)
	for topic in needed:
		check(topics.has(topic), "nothing is said about %s" % topic)
	for effect in _all_effects():
		if effect.begins_with("remark ") or effect.begins_with("tell "):
			needed.append(StringName(effect.get_slice(" ", 1)))
		elif effect.begins_with("voice "):
			needed.append(StringName(effect.get_slice(" ", 1)))
		elif effect.get_slice(" ", 0) in ["trail", "door", "leave"]:       # the last word is what is said about it
			needed.append(StringName(effect.get_slice(" ", effect.get_slice_count(" ") - 1)))
	for topic in topics:
		check(topic in needed, "nobody ever talks about %s" % topic)
	for topic in topics:
		if topic not in [&"harmed", &"sick_brother", &"radio", &"birthday_soon"]:       # only when it is so
			check(topics[topic].any(func(line: DialogueLine) -> bool: return line.when.all(func(condition: String) -> bool: return not condition.contains("flag.") or condition.begins_with("not"))), "%s: something for everybody" % topic)
	check(topics[&"talk"].size() >= 20 and topics[&"tale"].size() >= 4, "enough to talk about: %d, %d" % [topics[&"talk"].size(), topics[&"tale"].size()])
	check(main.story != null, "")


func test_nothing_is_said_twice_in_a_row() -> void:
	var main := await start_story()
	var said: Array[String] = []
	main.story.told.connect(func(line: DialogueLine, _title: String) -> void: said.append(line.id))
	for _i in 12:
		main.story.tell(&"talk", "SPEAKER_HER")
		main.clock.minutes += 45.0
	var different := {}
	for id in said:
		different[id] = true
	check(said.size() == 12 and different.size() == 12, "twelve conversations: %s" % [said])
	check(said[0] == "HER_TALK_FIRST", "the first one is about what happened")


func test_what_fits_goes_first() -> void:
	var main := await start_story()
	main.story.tell(&"talk", "SPEAKER_HER")
	main.sister.needs.satiety = 5.0
	var facts := Facts.of(main.story)
	for _i in 20:
		check(main.story.book.pick(&"talk", facts, 0.0).id == "HER_TALK_HUNGRY", "a hungry child talks about food")
	main.story.tell(&"talk", "SPEAKER_HER")
	for _i in 20:
		check(main.story.book.pick(&"talk", facts, 60.0).id != "HER_TALK_HUNGRY", "but not all the time")
	main.talk_panel.close()


# --- how it goes ---------------------------------------------------------------------------------------

func test_the_prologue() -> void:
	var main := await start_game(true)
	await wait_for(func() -> bool: return main.card.visible, 1.0)
	check(main.card.visible and get_tree().paused, "it starts with a page")
	var time := main.clock.minutes
	var pages := StoryBook.find_chapter(0).pages.size() + StoryBook.find_chapter(1).pages.size()
	for i in pages:
		check(main.card.visible, "page %d of %d" % [i + 1, pages])
		await seconds(0.7)
		await tap_key(KEY_E)
	await seconds(0.2)
	check(not main.card.visible and not get_tree().paused, "then one plays")
	check(main.clock.minutes < time + 2.0, "no time has passed")
	check(main.story.chapter == 1, "chapter one")
	await _pass(main, 6.0)
	check(_open(main) == ["talk"], "there is one thing on his mind: %s" % [_open(main)])


func test_the_first_day() -> void:
	var main := await start_story()
	await _pass(main, 6.0)
	SisterCare.new(main.sister, main.player).talk()
	main.talk_panel.close()
	await _pass(main, 6.0)
	check(not main.story.get_open_objectives().is_empty() and "phone" in _open(main) and "talk" not in _open(main), "one thing leads to the next: %s" % [_open(main)])
	for memento: Memento in get_tree().get_nodes_in_group(&"mementos"):
		if memento.id == &"telephone":
			main.player.global_position = memento.global_position
			memento.interact(main.player)
	check(main.talk_panel.is_open() and main.story.has_flag(&"looked_telephone"), "the telephone is dead")
	main.talk_panel.close()
	await _pass(main, 6.0)
	check("phone" not in _open(main) and "gate" in _open(main), "then the gate: %s" % [_open(main)])
	for door in main.sister.home.get_doors():
		door.repair()
	Stores.around(main.player).put(ItemDatabase.make(&"firewood", 10))
	main.sister.home.get_stove().add_fuel(600.0)
	await _pass(main, 6.0)
	check("gate" not in _open(main) and "wood" not in _open(main), "done, however it was done: %s" % [_open(main)])
	check(main.story.count_done(1) >= 4, "%d of them" % main.story.count_done(1))


func test_from_chapter_to_chapter() -> void:
	var main := await start_story()
	var story := main.story
	var chapters: Array[int] = []
	story.chapter_began.connect(func(chapter: StoryBook.Chapter) -> void: chapters.append(chapter.number))
	_care_for(main)
	SisterCare.new(main.sister, main.player).talk()
	main.talk_panel.answer(0)
	main.talk_panel.close()
	# Chapter two comes to those who did much on the first day, and to the others too.
	_wake_up_at(main, 2, 7.5)
	await _look(main)
	check(chapters.is_empty(), "not yet: there is still something to do")
	_wake_up_at(main, 4, 7.5)
	await _look(main)
	check(chapters == ([2] as Array[int]) and main.card.visible, "the first winter: %s" % [chapters])
	main.card.close()
	# The storm.
	story.set_flag(&"storm_warning")
	_wake_up_at(main, 4, 18.0)
	await _look(main)
	check(story.has_flag(&"storm_on") and main.weather.type.id == &"snowstorm", "the storm is there")
	main.weather.set_type(WeatherType.find(&"clear"), 20.0, true)
	_care_for(main)
	_wake_up_at(main, 5, 8.0)
	await _look(main)
	await _look(main)
	check(story.has_flag(&"storm_over") and story.objectives.get(&"storm", false), "and over: %s" % [story.objectives])
	_wake_up_at(main, 8, 8.0)
	await _look(main)
	check(chapters == ([2, 3] as Array[int]) and story.has_flag(&"neighbour_smoke"), "smoke over the last ger: %s" % [chapters])
	main.card.close()
	# The neighbour.
	var door := get_tree().get_nodes_in_group(&"doors").filter(func(one: Door) -> bool: return one.is_sealed)[0] as Door
	door.call(&"_on_interacted", main.player)
	check(story.has_flag(&"knocked") and main.talk_panel.is_open(), "somebody answers")
	main.talk_panel.close()
	var basket := get_tree().get_nodes_in_group(&"containers").filter(func(one: LootContainer) -> bool: return EntityId.of(one).contains("basket"))[0] as LootContainer
	for visit in 2:
		main.player.global_position = basket.global_position
		basket.get_grid().restore([])
		basket.get_grid().add(ItemDatabase.make(&"canned_beef"))
		for _i in 30:
			main.clock.advance(5.0)
		check(basket.get_grid().count_of(&"canned_beef") == 1, "nothing happens while he watches")
		main.player.global_position = main.sister.home.get_centre()
		_care_for(main)
		for _i in 24:
			main.clock.advance(5.0)
		check(basket.get_grid().count_of(&"canned_beef") == 0, "it was taken")
		for _i in 120:
			main.clock.advance(5.0)
		check(not basket.get_grid().is_empty(), "and something is there for them: %s" % [basket.get_grid().to_array()])
		_care_for(main)
		main.card.close()
	check(story.get_count(&"basket_given") == 2, "twice")
	for _i in 3:
		door.call(&"_on_interacted", main.player)
		main.talk_panel.close()
	check(story.has_flag(&"neighbour_talks"), "now there is trust")
	_wake_up_at(main, 9, 18.0)
	await _look(main)
	check(story.chapter == 4, "the lost signal: %d" % story.chapter)
	main.card.close()
	# The radio, at night.
	var radio := get_tree().get_nodes_in_group(&"mementos").filter(func(one: Memento) -> bool: return one.id == &"radio")[0] as Memento
	check(_letters() == 0, "nobody knows about the van")
	main.player.global_position = radio.global_position
	main.player.inventory.grid.add(ItemDatabase.make(&"battery"))
	_wake_up_at(main, 9, 23.5)
	radio.interact(main.player)
	check(story.has_flag(&"signal") and main.talk_panel.is_open(), "a voice")
	main.talk_panel.close()
	await seconds(0.1)
	check(_letters() == 1, "there is something under the seat")
	await _look(main)
	check("van" in _open(main), "he has to go there: %s" % [_open(main)])
	var letter := get_tree().get_nodes_in_group(&"upgrade_parts").filter(func(part: UpgradePart) -> bool: return part.upgrade == &"signal")[0] as UpgradePart
	var note := letter.find_children("*", "Note", true, false)[0] as Note
	note.interact(main.player)
	check("NOTE_LETTER" in main.player.notes_read, "he reads it")
	main.note_panel.close()
	_wake_up_at(main, 10, 12.0)
	_care_for(main)
	await _look(main)
	check("letter" in _open(main), "she should hear it: %s" % [_open(main)])
	main.player.global_position = main.sister.home.get_centre()
	SisterCare.new(main.sister, main.player).talk()
	check(main.talk_panel.is_open() and not main.talk_panel.line.choices.is_empty(), "he decides how: %s" % main.talk_panel.line.id)
	while main.talk_panel.is_open() and (main.talk_panel.get_node(^"%Next") as Button).visible:
		main.talk_panel.go_on()
	main.talk_panel.answer(0)
	while main.talk_panel.is_open():
		main.talk_panel.go_on()
	check(story.has_flag(&"letter_told"), "it is told")
	check(main.card.visible, "one more page")
	main.card.close()
	await _look(main)
	check(story.objectives.get(&"letter", false), "for now that is all")
	_wake_up_at(main, 12, 12.0)
	_care_for(main)
	await _look(main)
	check(story.chapter == 4 and not main.card.visible and not get_tree().paused, "life goes on")


func test_the_radio_eats_batteries() -> void:
	var main := await start_story()
	var radio := get_tree().get_nodes_in_group(&"mementos").filter(func(one: Memento) -> bool: return one.id == &"radio")[0] as Memento
	while Stores.around(main.player).take(&"battery"):
		pass
	main.player.global_position = radio.global_position
	radio.interact(main.player)
	check(main.talk_panel.line.topic == &"radio_dead", "silence")
	main.player.inventory.grid.add(ItemDatabase.make(&"battery", 1))
	var heard := {}
	for _i in 4:
		main.talk_panel.close()
		radio.interact(main.player)
		check(main.talk_panel.line.topic == &"radio", "a programme")
		heard[main.talk_panel.line.id] = true
	check(Stores.around(main.player).count(&"battery") == 0 and heard.size() >= 3, "four for one battery: %s" % [heard.keys()])
	main.talk_panel.close()
	radio.interact(main.player)
	check(main.talk_panel.line.topic == &"radio_dead", "then silence again")
	main.talk_panel.close()


func test_her_birthday() -> void:
	for is_remembered: bool in [true, false]:
		var main := await start_story()
		main.story.set_flag(&"birthday_soon")
		main.story.marks[&"birthday"] = main.clock.day
		main.player.global_position = main.sister.home.get_centre()
		await _look(main)
		check("birthday" in _open(main), "he remembers: %s" % [_open(main)])
		if is_remembered:
			main.player.inventory.grid.add(ItemDatabase.make(&"toy_horse"))
			SisterCare.new(main.sister, main.player).give(ItemDatabase.get_item(&"toy_horse"))
			check(main.story.has_flag(&"birthday_gift"), "a wooden horse")
		var bond := main.sister.needs.bond
		_care_for(main)
		_wake_up_at(main, 3, 12.0)
		await _look(main)
		check(main.story.has_flag(&"birthday_over") != is_remembered and (main.sister.needs.bond < bond) != is_remembered, "remembered: %s, bond %.0f, %.0f" % [is_remembered, bond, main.sister.needs.bond])
		main.free()
		await get_tree().physics_frame


func test_nightmares_wake_them() -> void:
	var main := await start_story()
	main.clock.advance((23.0 - main.clock.hour) * 60.0)
	_care_for(main)
	main.sister.mind.begin(&"sleep")
	await wait_for(func() -> bool: return main.sister.needs.is_asleep, 12.0)
	main.story.run(["nightmare"] as Array[String])
	check(not main.sister.needs.is_asleep and main.sister.needs.fear > 45.0, "she sits up: %.0f" % main.sister.needs.fear)
	check(not main.speech.get_text_of(main.sister).is_empty() or not main.sister.senses.is_with_brother, "and calls for him")


# --- keeping it -----------------------------------------------------------------------------------------

func test_the_story_is_saved() -> void:
	var main := await start_story()
	var story := main.story
	story.start_chapter(4)
	main.card.close()
	story.set_flag(&"signal")
	story.add(&"basket_given", 2)
	story.marks[&"birthday"] = 6
	story.objectives[&"battery"] = true
	story.objectives[&"van"] = false
	story.tell(&"talk", "SPEAKER_HER")
	story.happened[&"song"] = 700.0
	main.talk_panel.close()
	story.is_paused = true
	var before := JSON.stringify(story.save_state())
	check(main.save_game(), "saved")
	main.start_session(SandboxSettings.new())
	await seconds(0.1)
	check(main.story.chapter <= 1 and not main.story.has_flag(&"signal") and _letters() == 0, "a new game knows nothing of it")
	main.card.close()
	check(main.load_game(), "loaded")
	await seconds(0.2)
	check(JSON.stringify(main.story.save_state()) == before, "word for word:\n%s\n%s" % [JSON.stringify(main.story.save_state()), before])
	check(_letters() == 1, "the letter lies there")
	check(not main.card.visible, "and nobody reads the prologue twice")


func test_an_old_save_gets_the_story() -> void:
	var main := await start_story()
	main.save_game()
	var file := FileAccess.open(SaveFile.file_path(), FileAccess.READ)
	var data: Dictionary = JSON.parse_string(file.get_as_text())
	file.close()
	for section: String in ["story", "home", "sister", "traps", "snares"]:
		check(data.has(section), "the save has a section %s" % section)
		data.erase(section)
	file = FileAccess.open(SaveFile.file_path(), FileAccess.WRITE)
	file.store_string(JSON.stringify(data))
	file.close()
	check(main.load_game(), "it still loads")
	await seconds(0.3)
	check(main.sister != null and main.sister.needs.health == 100.0, "she is there")
	check(main.card.visible and main.story.chapter == 1, "and the prologue is shown")
	main.card.close()
	check(main.sister.home.get_stove().fuel_minutes > 0.0, "with a fire in the stove")


## Recorded with 0.6.0. The format is still 3; the story lies in sections of its own.
func test_a_real_save_with_the_story_loads() -> void:
	DirAccess.make_dir_recursive_absolute(SaveFile.directory)
	check(DirAccess.copy_absolute("res://tests/data/save_v3_story.json", SaveFile.file_path()) == OK, "put in place")
	var main := await start_story()
	check(main.load_game(), "it loads")
	await seconds(0.2)
	check(main.story.chapter == 2 and main.story.has_flag(&"looked_telephone") and not main.card.visible, "the second chapter, in the middle of it")
	check(main.story.get_open_objectives().any(func(it: StoryBook.Objective) -> bool: return it.id == &"fuel"), "with its thoughts")
	var needs := main.sister.needs
	check_near(needs.satiety, 30.9, 1.5, "her hunger")
	check_near(needs.health, 72.0, 1.0, "her health")
	check_near(needs.illness, 25.0, 1.5, "she is still ill")
	var home := main.sister.home
	for id: StringName in [&"door", &"insulation", &"nails", &"snares"]:
		check(home.get_level(id) == 1, "%s was built" % id)
	check(home.get_level(&"stove") == 0 and home.drawings == 1, "and nothing else")
	check(home.get_front_door().health.maximum > 200.0 and home.get_front_door().health.current < home.get_front_door().health.maximum, "a strong door with a dent")
	check(get_tree().get_nodes_in_group(&"snares").filter(func(it: Snare) -> bool: return it.has_catch).size() == 1, "a hare")


func test_reading_it_again() -> void:
	var main := await start_story()
	main.set_paused(true)
	await seconds(0.1)
	main.menu.story_requested.emit()
	await seconds(0.1)
	check(main.card.visible, "from the menu")
	main.card.close()
	await seconds(0.1)
	check(main.menu.visible and get_tree().paused, "back in the menu")
	main.set_paused(false)


# --- on the screen --------------------------------------------------------------------------------------

func test_every_line_fits_the_screen() -> void:
	var main := await start_story()
	for locale: String in ["en", "mn"]:
		TranslationServer.set_locale(locale)
		for touch_mode: bool in [false, true]:
			main.set_touch_mode(touch_mode)
			for window in WINDOWS:
				get_window().size = window
				await get_tree().process_frame
				var worst := {}
				for topic: StringName in DialogueBook.get_topics():
					for line: DialogueLine in DialogueBook.get_topics()[topic]:
						for text in line.texts + line.choices.reduce(func(all: Array, choice: DialogueLine.Choice) -> Array: return all + choice.then, []):
							if tr(text).length() > tr(worst.get("text", "")).length():
								worst = {text = text, line = line}
				for line: DialogueLine in [worst.line] + DialogueBook.get_topics()[&"talk"].filter(func(one: DialogueLine) -> bool: return not one.choices.is_empty()):
					main.talk_panel.show_line(line, "SPEAKER_HER")
					var is_fitting := true
					for _page in 8:
						for _i in 2:
							await get_tree().process_frame
						var screen := (main.talk_panel.get_node(^"Safe") as Control).get_global_rect()
						var there := (main.talk_panel.get_node(^"Safe/Panel") as Control).get_global_rect()
						is_fitting = is_fitting and screen.encloses(there)
						if not (main.talk_panel.get_node(^"%Next") as Button).visible:
							break
						main.talk_panel.go_on()
						if not main.talk_panel.is_open():
							break
					check(is_fitting, "%s touch %s %s: %s" % [locale, touch_mode, window, line.id])
					main.talk_panel.close()


func test_every_page_fits_the_screen() -> void:
	var main := await start_story()
	for locale: String in ["en", "mn"]:
		TranslationServer.set_locale(locale)
		for window in WINDOWS:
			get_window().size = window
			await get_tree().process_frame
			var pages: Array[String] = ["ENDING_1", "ENDING_2", "VERDICT_GOOD", "VERDICT_FAIR", "VERDICT_POOR", "THAW_GOOD", "THAW_FAIR", "THAW_HARD", "THAW_LAST"]
			for id in Readiness.PARTS:
				main.long_night.verdict[id] = 0.5
			pages.append(main.long_night.get_verdict_text())
			for chapter in StoryBook.get_chapters():
				pages.append_array(chapter.pages)
			pages.append_array(StoryBook.get_card("hope") + StoryBook.get_card("winter"))
			for page in pages:
				main.card.open("CHAPTER_0", [page] as Array[String])
				for _i in 2:
					await get_tree().process_frame
				for label: Label in main.card.find_children("*", "Label", true, false):
					if label.is_visible_in_tree():
						check(get_viewport().get_visible_rect().encloses(label.get_global_rect()), "%s %s %s: %s" % [locale, window, page, label.get_global_rect()])
				main.card.close()


# --- helpers --------------------------------------------------------------------------------------------

func _all_lines() -> Array[DialogueLine]:
	var result: Array[DialogueLine] = []
	for lines: Array in DialogueBook.get_topics().values():
		result.append_array(lines)
	return result


func _all_texts() -> Array[String]:
	var keys: Array[String] = []
	for line in _all_lines():
		keys.append_array(line.texts)
		for choice in line.choices:
			keys.append(choice.text)
			keys.append_array(choice.then)
	for chapter in StoryBook.get_chapters():
		keys.append(chapter.title)
		keys.append_array(chapter.pages)
	for objective in StoryBook.get_objectives():
		keys.append(objective.text)
	for goal in StoryBook.get_goals():
		keys.append_array([goal.text, goal.text + "_TEXT"])
	keys.append_array(["CARD_HOPE", "CARD_WINTER", "VERDICT_TITLE", "VERDICT_GOOD", "VERDICT_FAIR", "VERDICT_POOR", "THAW_GOOD", "THAW_FAIR", "THAW_HARD", "THAW_LAST"])
	keys.append_array(StoryBook.get_card("hope") + StoryBook.get_card("winter"))
	for effect in _all_effects():
		if effect.begins_with("notice ") or effect.begins_with("note "):
			keys.append(effect.get_slice(" ", 1))
	return keys


func _all_conditions() -> Array[String]:
	var result: Array[String] = []
	for line in _all_lines():
		result.append_array(line.when)
		for choice in line.choices:
			result.append_array(choice.when)
	for goal in StoryBook.get_goals():
		result.append("%s >= %s" % [goal.fact, goal.goal])
	for chapter in StoryBook.get_chapters():
		result.append_array(chapter.when)
	for objective in StoryBook.get_objectives():
		result.append_array(objective.when)
		result.append_array(objective.done)
	for event in StoryBook.get_events():
		result.append_array(event.when)
	for event in WorldEvent.get_all():
		result.append_array(event.when)
	return result


func _all_effects() -> Array[String]:
	var result: Array[String] = []
	for line in _all_lines():
		result.append_array(line.does)
		for choice in line.choices:
			result.append_array(choice.does)
	for chapter in StoryBook.get_chapters():
		result.append_array(chapter.does)
	for objective in StoryBook.get_objectives():
		result.append_array(objective.does)
	for goal in StoryBook.get_goals():
		result.append_array(goal.does)
	for event in StoryBook.get_events():
		result.append_array(event.does)
	for event in WorldEvent.get_all():
		result.append_array(event.does)
	return result


## The names after `prefix` in all conditions.
func _all_words(prefix: String) -> Array[String]:
	var result: Array[String] = []
	for condition in _all_conditions():
		for part: Array in Conditions.parse(condition):
			if (part[0] as String).begins_with(prefix):
				result.append((part[0] as String).trim_prefix(prefix))
	return result


func _open(main: Main) -> Array:
	return main.story.get_open_objectives().map(func(objective: StoryBook.Objective) -> String: return String(objective.id))


func _letters() -> int:
	return get_tree().get_nodes_in_group(&"upgrade_parts").filter(func(part: UpgradePart) -> bool: return part.upgrade == &"signal" and part.thing != null and not part.thing.is_queued_for_deletion()).size()


func _pass(main: Main, minutes: float) -> void:
	var left := minutes
	while left > 0.0:
		main.clock.advance(minf(left, 5.0))
		left -= 5.0
		await get_tree().physics_frame


## The clock jumps; nobody has to live through the days in between.
func _wake_up_at(main: Main, day: int, hour: float) -> void:
	main.clock.minutes = (day - 1) * 1440.0 + hour * 60.0


func _look(main: Main) -> void:
	main.story.look(5.0)
	await get_tree().physics_frame


func _care_for(main: Main) -> void:
	main.sister.needs.load_state({satiety = 90.0, warmth = 90.0, health = 100.0, joy = 60.0, fear = 5.0, energy = 90.0, illness = 0.0, bond = main.sister.needs.bond})
	main.player.needs.satiety = 90.0
	main.player.needs.hydration = 90.0
	main.player.health.restore(100.0)
	main.player.rest.set_value(90.0)
	main.player.body_temperature.value = BodyTemperatureComponent.NORMAL
	main.sister.home.get_stove().add_fuel(600.0)


# --- on the screen ----------------------------------------------------------------------------

func test_a_finished_thought_is_told() -> void:
	var main := await start_story()
	var story := main.story
	story.look(1.0)
	await get_tree().process_frame
	var thought := story.get_open_objectives()[0]
	main.notices.clear()
	var done := thought.done
	thought.done = []                                # nothing is missing any more
	story.look(1.0)
	thought.done = done
	var texts := main.notices.find_children("*", "Label", true, false).map(func(label: Label) -> String: return label.text)
	check(tr("NOTICE_OFF_HIS_MIND") % tr(thought.text) in texts, "one is told: %s" % [texts])
	check(thought not in story.get_open_objectives(), "and it is gone")


## The whole panel is the button, except where there is something to choose.
func test_a_tap_anywhere_goes_on() -> void:
	var main := await start_story()
	var talks: Array = DialogueBook.get_topics().values().reduce(func(all: Array, lines: Array) -> Array: return all + lines, [])
	var long: DialogueLine = talks.filter(func(it: DialogueLine) -> bool: return it.texts.size() >= 3 and it.choices.is_empty())[0]
	var question: DialogueLine = talks.filter(func(it: DialogueLine) -> bool: return not it.choices.is_empty())[0]
	var label := main.talk_panel.get_node(^"%Text") as Label
	for is_touch: bool in [true, false]:
		main.set_touch_mode(is_touch)
		main.talk_panel.show_line(long, "HER_NAME")
		for i in long.texts.size():
			check(main.talk_panel.is_open() and label.text == tr(long.texts[i]), "%s: text %d" % [long.id, i])
			await _tap(label)
		check(not main.talk_panel.is_open(), "%s: that was all" % long.id)
		main.talk_panel.show_line(question, "HER_NAME")
		for _i in question.texts.size() + 2:
			await _tap(label)
		check(main.talk_panel.is_open() and label.text == tr(question.texts[-1]), "%s: a question waits for its answer" % question.id)
		main.talk_panel.close()
	main.set_touch_mode(false)


func _tap(control: Control) -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	var at := control.get_global_transform_with_canvas() * (control.size * 0.5)
	touch(0, at, true)
	touch(0, at, false)
	await get_tree().process_frame


func test_one_thing_at_a_time_on_the_screen() -> void:
	var main := await start_story()
	main.inventory_screen.open()
	main.story.tell(&"talk", "SPEAKER_HER")
	check(main.talk_panel.is_open() and not main.inventory_screen.visible, "the bag makes room for a voice")
	main.inventory_screen.open()
	check(main.inventory_screen.visible and not main.talk_panel.is_open(), "and the other way round")


## What comes to his mind while he looks into the bag stands above it, not on its buttons.
func test_thoughts_do_not_cover_the_bag() -> void:
	var main := await start_story()
	main.set_touch_mode(true)
	main.inventory_screen.open()
	for locale: String in ["en", "mn"]:
		TranslationServer.set_locale(locale)
		await get_tree().process_frame
		await get_tree().process_frame
		var close_button := main.inventory_screen.get_node(^"%Close") as Control
		for objective in StoryBook.get_objectives():
			for key_text: String in ["NOTICE_ON_HIS_MIND", "NOTICE_OFF_HIS_MIND"]:
				main.notices.clear()
				main.notices.show_toast(tr(key_text) % tr(objective.text))
				await get_tree().process_frame
				check(not main.notices.get_area().intersects(close_button.get_global_rect().grow(-2.0)), "%s: %s covers the button" % [locale, tr(objective.text)])
	TranslationServer.set_locale("en")
	main.set_touch_mode(false)


## Whoever has nothing left still has something to answer.
func test_every_question_can_be_answered() -> void:
	var asked := 0
	for topic: StringName in DialogueBook.get_topics():
		for line: DialogueLine in DialogueBook.get_topics()[topic]:
			if not line.choices.is_empty():
				asked += 1
				check(line.choices.any(func(choice: DialogueLine.Choice) -> bool: return choice.costs.is_empty() and choice.when.is_empty()), "%s: an answer that is always there" % line.id)
	check(asked > 20, "%d questions" % asked)
