extends TestSuite
## What he does is counted, what is counted teaches him something, and what he has learned
## makes a difference that one can feel.


func after_each() -> void:
	SandboxSettings.active = SandboxSettings.new()
	await super()


func _armed(weapon: StringName) -> Player:
	var player := add_player()
	player.inventory.grid.add(ItemDatabase.make(weapon))
	player.inventory.equip(player.inventory.grid.stacks[0])
	player.melee.rng.seed = 5
	return player


func _add_clock(hour: float) -> GameClock:
	var clock := GameClock.new()
	clock.start_hour = hour
	add_child(clock)
	return clock


func _teach(player: Player, skill: StringName, level: int) -> void:
	player.deeds.add(StringName("taught_" + skill), Skill.POINTS[level - 1] - player.skills.get_points(Skill.find(skill)))


# --- data ----------------------------------------------------------------------------------------

func test_every_skill_is_sound() -> void:
	var ids := {}
	check(Skill.get_all().size() == 6, "six skills")
	for skill in Skill.get_all():
		check(not ids.has(skill.id), "%s is there once" % skill.id)
		ids[skill.id] = true
		check(skill.icon != null, "%s has a picture" % skill.id)
		check(not skill.deeds.is_empty() and not skill.effects.is_empty(), "%s can be learned and is good for something" % skill.id)
		check(skill.deeds.has(StringName("taught_" + skill.id)), "%s can be taught" % skill.id)
		for deed in skill.deeds:
			check(deed in DeedsComponent.ALL, "%s: somebody counts %s" % [skill.id, deed])
		for effect in skill.effects:
			check(SkillsComponent.EFFECTS.has(effect), "%s: %s is a known effect" % [skill.id, effect])
	for language: String in ["en", "mn"]:
		TranslationServer.set_locale(language)
		for skill in Skill.get_all():
			for key: String in [skill.name_key, skill.about_key]:
				check(tr(key) != key, "%s in %s" % [key, language])
			for effect in skill.effects:
				var key := "EFFECT_" + effect.to_upper()
				check(tr(key) != key and SkillsComponent.write(effect, skill.effects[effect] * 2).length() >= 2, "%s in %s" % [key, language])
			for deed in skill.deeds:
				var key := "DEED_TAUGHT" if deed.begins_with("taught_") else "DEED_" + deed.to_upper()
				check(tr(key) != key and HeroReport.ICONS.has(deed) != deed.begins_with("taught_"), "%s has a name and a picture in %s" % [key, language])
	TranslationServer.set_locale("en")
	for i in range(1, Skill.POINTS.size()):
		check(Skill.POINTS[i] > Skill.POINTS[i - 1], "level %d takes more than the one before" % (i + 1))


func test_levels_follow_from_points() -> void:
	check(Skill.get_level_for(0.0) == 0, "nobody is born with it")
	check(Skill.get_level_for(19.9) == 0 and Skill.get_level_for(20.0) == 1, "the first one")
	check(Skill.get_level_for(500.0) == 5 and Skill.get_level_for(99999.0) == 5, "there are five")


func test_the_beginner_is_the_one_everybody_knows() -> void:
	var player := add_player()
	for effect: StringName in SkillsComponent.EFFECTS:
		check(player.skills.get_bonus(effect) == 0.0, "%s begins at nothing" % effect)
	check(player.stamina.maximum == 100.0 and player.inventory.base_capacity_kg == 12.0, "as strong as before")


# --- counting --------------------------------------------------------------------------------------

func test_deeds_are_counted_and_the_day_begins_anew() -> void:
	var clock := _add_clock(12.0)
	var player := add_player()
	player.deeds.add(&"search", 3)
	check(player.deeds.get_total(&"search") == 3.0 and player.deeds.get_today(&"search") == 3.0, "three today")
	clock.minutes += 10.0 * 60.0
	check(player.deeds.get_today(&"search") == 3.0, "late in the evening it is still today")
	clock.minutes += 4.0 * 60.0
	check(player.deeds.get_today(&"search") == 3.0, "and at two in the night")
	clock.minutes += 4.0 * 60.0
	check(player.deeds.get_today(&"search") == 0.0, "in the morning the page is empty")
	check(player.deeds.get_total(&"search") == 3.0, "but nothing is forgotten")


func test_steps_blows_and_dodges_count() -> void:
	var player := _armed(&"hammer")
	var zombie := add_zombie(Iso.to_screen(Vector2(1.0, 0)), Vector2(1.0, 0))
	zombie.set_physics_process(false)
	zombie.health.current = 5.0
	await seconds(0.1)
	player.try_attack(Vector2.RIGHT)
	await seconds(0.8)
	check(player.deeds.get_total(&"hit") == 1.0, "one hit")
	check(player.deeds.get_total(&"kill") == 1.0, "one fell")
	check(player.deeds.get_total(&"ambush") == 1.0, "and never knew why")
	Input.action_press(&"move_right")
	await seconds(1.5)
	check(player.deeds.get_total(&"walk") >= 2.0, "steps are counted")
	check(player.deeds.get_total(&"sneak") == 0.0, "for what they are")
	Input.action_release(&"move_right")


func test_a_blow_against_somebody_who_suspects_nothing() -> void:
	var player := _armed(&"hammer")
	var zombie := add_zombie(Iso.to_screen(Vector2(1.0, 0)), Vector2(1.0, 0))
	zombie.set_physics_process(false)
	await seconds(0.1)
	var weapon := player.melee.get_weapon()
	player.melee.strike(Vector2.RIGHT)
	check(100.0 - zombie.health.current >= weapon.damage_min * Damage.CRITICAL_FACTOR - 0.01, "it goes home (%.0f)" % (100.0 - zombie.health.current))
	check(not zombie.is_unaware() or zombie.state_id == &"down", "now it knows")
	zombie.health.current = 100.0
	zombie.change_state(&"chase")
	player.melee.rng.seed = 1
	weapon = weapon.duplicate()
	var ambushes := player.deeds.get_total(&"ambush")
	player.melee.strike(Vector2.RIGHT)
	check(player.deeds.get_total(&"ambush") == ambushes, "whoever comes for him is not surprised")


# --- learning --------------------------------------------------------------------------------------

func test_learning_is_told_once() -> void:
	var player := add_player()
	var heard: Array[String] = []
	player.skills.learned.connect(func(skill: Skill, level: int) -> void: heard.append("%s %d" % [skill.id, level]))
	for _i in 25:
		player.deeds.add(&"search")
	check(heard.size() == 1 and heard[0] == "search 1", "told once: %s" % [heard])
	check(player.skills.get_level(&"search") == 1, "level one")
	check(player.skills.get_progress(Skill.find(&"search")) > 0.0 and player.skills.get_progress(Skill.find(&"search")) < 1.0, "and on the way to the next")
	_teach(player, &"search", 5)
	check(heard[-1] == "search 5" and player.skills.get_progress(Skill.find(&"search")) == 1.0, "until there is nothing left to learn")


func test_a_stronger_man() -> void:
	var player := add_player()
	player.stamina.restore(50.0, false)
	_teach(player, &"endurance", 5)
	check(player.stamina.maximum == 135.0, "more breath: %.0f" % player.stamina.maximum)
	check_near(player.stamina.current, 67.5, 0.1, "not rested all of a sudden")
	check_near(player.inventory.grid.capacity_kg, 18.0, 0.01, "carries more")


func test_a_better_fighter() -> void:
	var player := _armed(&"hammer")
	var stamina_before := player.stamina.current
	await seconds(0.1)
	player.try_attack(Vector2.RIGHT)
	var cost := stamina_before - player.stamina.current
	await seconds(1.0)
	_teach(player, &"fight", 5)
	player.stamina.restore(player.stamina.maximum, false)
	player.try_attack(Vector2.RIGHT)
	check_near(player.stamina.maximum - player.stamina.current, cost * 0.8, 0.2, "a blow costs a fifth less")
	await seconds(1.0)
	var hammer := player.inventory.get_equipped(ItemDefinition.Slot.HAND)
	var before := hammer.durability
	player.melee.wear(10.0)
	check_near(before - hammer.durability, 6.0, 0.01, "and the hammer lasts longer")
	var taught := await _damage_done(player)
	player.deeds.load_state({})
	player.skills.refresh()
	check_near(taught / await _damage_done(player), 1.25, 0.01, "a quarter more damage")


## What one blow takes from somebody who knows that he is there.
func _damage_done(player: Player) -> float:
	var zombie := add_zombie(player.global_position + Iso.to_screen(Vector2(1.0, 0)), Vector2(-1.0, 0))
	zombie.set_physics_process(false)
	zombie.state_id = &"chase"
	await seconds(0.1)
	player.melee.rng.seed = 7
	player.stamina.restore(player.stamina.maximum, false)
	player.melee.strike(Vector2.RIGHT)
	var lost := 100.0 - zombie.health.current
	zombie.queue_free()
	await seconds(0.1)
	return lost


func test_quieter_and_quicker_on_soft_feet() -> void:
	var player := add_player()
	player.set_crouching(true)
	var plain := await _way(player)
	_teach(player, &"quiet", 5)
	var better := await _way(player)
	check_near(better / plain, 1.2, 0.06, "sneaks a fifth faster")
	check_near(player.skills.get_factor(&"noise"), 0.65, 0.001, "and is heard a third less far")


func _way(player: Player) -> float:
	Input.action_press(&"move_right")
	await seconds(0.5)
	var from := player.global_position
	await seconds(1.0)
	var result := Iso.distance(from, player.global_position)
	Input.action_release(&"move_right")
	await seconds(0.3)
	return result


func test_a_dressing_that_sits() -> void:
	var player := add_player()
	var bandage := ItemDatabase.get_item(&"bandage").find(ConsumableProperties) as ConsumableProperties
	player.health.current = 20.0
	player.inventory.grid.add(ItemDatabase.make(&"bandage", 2))
	player.item_use.start(player.inventory.grid.stacks[0], player.inventory.grid)
	await seconds(bandage.use_seconds + 0.3)
	var plain := player.health.current - 20.0
	check(player.deeds.get_total(&"heal") == 1.0, "that counts")
	_teach(player, &"care", 5)
	player.health.current = 20.0
	player.item_use.start(player.inventory.grid.stacks[0], player.inventory.grid)
	await seconds(bandage.use_seconds + 0.3)
	check_near((player.health.current - 20.0) / plain, 1.4, 0.05, "helps more")


# --- saving --------------------------------------------------------------------------------------------

func test_nothing_learned_is_lost() -> void:
	_add_clock(12.0)
	var player := add_player()
	player.deeds.add(&"search", 70)
	player.deeds.add(&"walk", 123)
	_teach(player, &"endurance", 2)
	player.stamina.restore(110.0, false)
	var saved: Dictionary = JSON.parse_string(JSON.stringify(player.save_state()))
	var other := add_player()
	var heard := [0]
	other.skills.learned.connect(func(_skill: Skill, _level: int) -> void: heard[0] += 1)
	other.load_state(saved)
	check(other.skills.get_level(&"search") == 2 and other.skills.get_level(&"endurance") == 2, "as good as before")
	check(heard[0] == 0, "without telling it again")
	check(other.deeds.get_today(&"search") == 70.0, "and the day goes on")
	check_near(other.stamina.current, 110.0, 0.1, "with all of his breath")


func test_an_old_game_starts_to_count() -> void:
	var player := add_player()
	var saved := player.save_state()
	saved.erase("deeds")
	player.deeds.add(&"search", 100)
	player.load_state(saved)
	check(player.skills.get_level(&"search") == 0 and player.deeds.get_total(&"search") == 0.0, "from nothing")
	player.load_state({deeds = {day = "x", totals = {nonsense = 5, search = 21.0}, today = []}})
	check(player.skills.get_level(&"search") == 1, "and what it does not know it passes over")


# --- one skill from close up -----------------------------------------------------------------------------

## Every number on the page is worked out a second time here, from the deeds alone.
func test_the_page_of_a_skill_tells_the_truth() -> void:
	var main := await start_story()
	var panel := main.hero_panel
	var player := main.player
	for language: String in ["en", "mn"]:
		TranslationServer.set_locale(language)
		for with_touch: bool in [false, true]:
			main.set_touch_mode(with_touch)
			for points: float in [0.0, 7.0, 19.95, 20.0, 47.5, 139.0, 300.0, 500.0, 900.0]:
				player.load_state({deeds = {}})
				for skill in Skill.get_all():
					player.deeds.add(StringName("taught_" + skill.id), points)
				panel.open()
				panel.turn_to(HeroPanel.SKILLS)
				for skill in Skill.get_all():
					panel.choose(skill.id)
					await get_tree().process_frame
					await get_tree().process_frame
					var view := _get_view(panel)
					var texts := _get_texts(view)
					var what := "%s with %s points (%s, touch %s): %s" % [skill.id, points, language, with_touch, texts]
					var level := Skill.POINTS.filter(func(from: float) -> bool: return points >= from).size()
					check(tr(skill.name_key) in texts and tr(skill.about_key) in texts and tr("SKILL_LEVEL") % [level, 5] in texts, "name, text and level: " + what)
					var bar := view._bar
					if level < 5:
						var before := Skill.POINTS[level - 1] if level > 0 else 0.0
						check("%d / %d XP" % [floori(points - before), roundi(Skill.POINTS[level] - before)] in texts, "points: " + what)
						check(tr("SKILL_TO_LEVEL") % (level + 1) in texts, "what they are for: " + what)
						check_near(bar._ratio, (points - before) / (Skill.POINTS[level] - before), 0.001, "the bar says the same: " + what)
					else:
						check(tr("SKILL_TOP") in texts and bar._ratio == 1.0, "nothing above it: " + what)
					for deed in skill.deeds:
						check(tr("DEED_TAUGHT" if deed.begins_with("taught_") else "DEED_" + deed.to_upper()) in texts, "%s: what teaches it: %s" % [deed, what])
					for effect in skill.effects:
						var row := view._rows.filter(func(one: SkillView.Row) -> bool: return one.visible and one.title.text == tr("EFFECT_" + effect.to_upper()))[0] as SkillView.Row
						var worth := player.skills.get_bonus(effect) if Skill.get_all().filter(func(one: Skill) -> bool: return one.effects.has(effect)).size() == 1 else player.skills.get_value(skill, effect)
						check(row.now.text == ("–" if worth == 0.0 else SkillsComponent.write(effect, worth)), "%s is worth %s: %s" % [effect, worth, row.now.text])
						check((row.next.text == "") == (level == 5), "%s: what comes next: %s" % [effect, row.next.text])
					var side := (panel.get_node(^"%Side") as Control).get_global_rect().grow(1.0)
					check(side.encloses(view.get_global_rect()) and main.get_viewport().get_visible_rect().encloses(panel.get_area()), "nothing leaves the panel: %s in %s, %s" % [view.get_global_rect(), side, what])
				panel.close()
	TranslationServer.set_locale("en")
	main.set_touch_mode(false)


## What he has done today stands out, and it adds up.
func test_one_sees_what_is_getting_better() -> void:
	var main := await start_story()
	var player := main.player
	var panel := main.hero_panel
	player.load_state({deeds = {}})
	player.deeds.add(&"kill", 2.0)
	player.deeds.add(&"hit", 10.0)
	player.deeds.add(&"walk", 2500.0)
	panel.open()
	panel.turn_to(HeroPanel.SKILLS)
	var fight := Skill.find(&"fight")
	var gained := 2.0 * fight.deeds[&"kill"] + 10.0 * fight.deeds[&"hit"]
	check_near(player.skills.get_points_today(fight), gained, 0.001, "blows and falls")
	check(panel._chosen == "fight", "the page opens where he learns the most")
	check(panel._find("fight").gain == SkillView.write_points(gained), "the list says so: %s" % panel._find("fight").gain)
	check(panel._find("craft").gain == "" and panel._find("care").gain == "", "and nothing where nothing happened")
	var texts := _get_texts(_get_view(panel))
	check(tr("SKILL_TODAY") % SkillView.write_points(gained) in texts, "so does the page: %s" % [texts])
	check(tr("SKILL_TODAY_SHORT") % SkillView.write_points(2.0 * fight.deeds[&"kill"]) in texts, "and every deed for itself")


func test_a_new_level_lights_up_once() -> void:
	var main := await start_story()
	var panel := main.hero_panel
	main.player.load_state({deeds = {}})
	panel.open()
	panel.turn_to(HeroPanel.SKILLS)
	panel.choose("craft")
	var pips := _get_view(panel)._pips
	check(not pips.is_celebrating(), "nothing new")
	panel.close()
	_teach(main.player, &"craft", 2)
	panel.open()
	panel.turn_to(HeroPanel.SKILLS)
	if panel._chosen != "craft":
		check(panel._find("craft").gain == tr("SKILL_NEW_LEVEL"), "the list tells of it: %s" % panel._find("craft").gain)
		panel.choose("craft")
	check(pips.is_celebrating(), "two levels at once light up")
	await seconds(LevelPips.UNLOCK_SECONDS + 0.2)
	check(not pips.is_celebrating(), "for a moment")
	panel.choose("care")
	panel.choose("craft")
	check(not pips.is_celebrating() and panel._find("craft").gain != tr("SKILL_NEW_LEVEL"), "once is enough")


func _get_view(panel: HeroPanel) -> SkillView:
	return panel.find_children("*", "SkillView", true, false)[0] as SkillView


func _get_texts(root: Node) -> Array:
	return root.find_children("*", "Label", true, false).filter(func(label: Label) -> bool: return label.is_visible_in_tree()).map(func(label: Label) -> String: return label.text)


# --- his own page and his own words -----------------------------------------------------------------------

func test_his_page() -> void:
	var main := await start_story()
	var panel := main.hero_panel
	tap_key(KEY_H)
	await seconds(0.1)
	check(panel.is_open() and panel.get_page() == HeroPanel.TODAY, "H opens his page")
	main.clock.minutes = 32.0 * 60.0
	main.day_plan.look()
	panel.turn_to(HeroPanel.TODAY)
	check(panel.get_entry_ids() == main.day_plan.get_entries().map(func(entry: DayPlan.Entry) -> String: return entry.id), "what he wants to do today: %s" % [panel.get_entry_ids()])
	main.player.deeds.add(&"hit", 100.0)
	for page: StringName in [HeroPanel.TODAY, HeroPanel.SKILLS, HeroPanel.DEEDS]:
		panel.turn_to(page)
		var ids := panel.get_entry_ids()
		check(not ids.is_empty(), "%s has something in it" % page)
		for id: String in ids:
			panel.choose(id)
			var entry := panel._find(id)
			check(not entry.lines.is_empty() and entry.lines.all(func(line: Condition.Line) -> bool: return line.text.length() > 1 and not line.text.contains("_")), "%s says something: %s" % [id, entry.lines.map(func(line: Condition.Line) -> String: return line.text)])
			check(not (panel.get_node(^"%Action") as Control).visible, "there is nothing to press at %s" % id)
	panel.turn_to(HeroPanel.SKILLS)
	check(panel.get_entry_ids().size() == Skill.get_all().size(), "every skill")
	check(panel._find("fight").progress == main.player.skills.get_progress(Skill.find(&"fight")), "with how far he is")
	main.inventory_screen.open()
	panel.close()
	main.inventory_screen.close()
	main.inventory_screen.open()
	(main.inventory_screen.get_node(^"%Self") as Button).pressed.emit()
	check(panel.is_open() and not main.inventory_screen.visible, "and out of the bag")
	tap_key(KEY_H)
	await seconds(0.1)
	check(not panel.is_open(), "a second time closes it")


func test_every_deed_has_a_name() -> void:
	for deed in HeroReport.DEEDS:
		check(deed in DeedsComponent.ALL and HeroReport.ICONS.has(deed) and Mark.get_texture(HeroReport.ICONS[deed]) != null, "%s" % deed)
		for locale: String in ["en", "mn"]:
			TranslationServer.set_locale(locale)
			check(tr("DEED_" + deed.to_upper()) != "DEED_" + deed.to_upper(), "%s in %s" % [deed, locale])
	TranslationServer.set_locale("en")
	check(HeroReport.get_number(&"walk", 3420.0).begins_with("3.4") and HeroReport.get_number(&"kill", 3.0) == "3", "in kilometres and in numbers")


func test_his_face() -> void:
	var sheet := HeroFace.SHEET.get_size()
	check(sheet == Vector2(3, HeroFace.EXPRESSIONS.size()) * HeroFace.CELL, "a row for every expression: %s" % sheet)
	var main := await start_story()
	var player := main.player
	main.sister.needs.is_paused = true
	main.sister.needs.joy = 50.0
	for zombie: Node in get_tree().get_nodes_in_group(&"zombies"):
		zombie.free()
	check(HeroReport.get_expression(player) == &"calm", "well: %s" % HeroReport.get_expression(player))
	player.rest.set_value(30.0)
	check(HeroReport.get_expression(player) == &"tired", "%s" % HeroReport.get_expression(player))
	player.needs.set_values(5.0, 80.0)
	check(HeroReport.get_expression(player) == &"hungry", "%s" % HeroReport.get_expression(player))
	player.body_temperature.set_value(33.0)
	check(HeroReport.get_expression(player) == &"cold", "%s" % HeroReport.get_expression(player))
	player.health.restore(10.0)
	check(HeroReport.get_expression(player) == &"hurt", "%s" % HeroReport.get_expression(player))
	player.health.restore(100.0)
	player.body_temperature.set_value(37.0)
	player.needs.set_values(100.0, 100.0)
	player.rest.set_value(100.0)
	main.sister.needs.is_paused = false
	main.sister.needs.satiety = 3.0
	main.sister.needs.refresh()
	check(HeroReport.get_expression(player) == &"worried", "about her: %s" % HeroReport.get_expression(player))


func test_both_faces_in_a_talk() -> void:
	var main := await start_story()
	var his := main.talk_panel.get_node(^"%HisFace") as HeroFace
	var line: DialogueLine = DialogueBook.get_topics()[&"talk"].filter(func(it: DialogueLine) -> bool: return it.id == "HER_TALK_VOICE")[0]
	main.talk_panel.show_line(line, "SPEAKER_HER")
	check(his.is_visible_in_tree() and not his.is_speaking(), "he listens")
	main.talk_panel.answer(0)
	check(his.is_speaking(), "and answers")
	main.talk_panel.go_on()
	main.talk_panel.close()


func test_he_thinks_aloud() -> void:
	var main := await start_story()
	main.events.is_paused = true
	main.sister.set_physics_process(false)
	for zombie: Node in get_tree().get_nodes_in_group(&"zombies"):
		zombie.free()
	var said: Array[String] = []
	main.story.remarked.connect(func(who: StringName, key: String) -> void:
		if who == &"him" and not key.begins_with("HIM_LEAVING"):       # that is about her, see test_sister
			said.append(key))
	var teller := main.player.get_meta(&"hero_teller") as HeroTeller
	main.clock.minutes = 32.0 * 60.0
	teller._on_ticked()
	check(said.is_empty(), "not at home: %s" % [said])
	main.player.global_position = Iso.tile_to_screen(Vector2(20.0, 20.0))
	await seconds(0.1)
	said.clear()
	teller._on_ticked()
	check(said.size() == 1 and said[0].begins_with("HIM_ALONE_"), "outside, alone: %s" % [said])
	teller._on_ticked()
	check(said.size() == 1, "and then nothing for a while")
	main.clock.minutes += HeroTeller.THINKS_EVERY + 1.0
	teller._on_ticked()
	check(said.size() == 2 and said[1] != said[0], "something else: %s" % [said])
	said.clear()
	main.player.body_temperature.set_value(37.0)
	main.player.body_temperature.set_value(35.8)
	check(said.size() == 1 and said[0].begins_with("HIM_CHILL_"), "the cold: %s" % [said])
	said.clear()
	main.player.melee.weapon_broke.emit(ItemDatabase.get_item(&"axe"))
	check(said.size() == 1 and said[0].begins_with("HIM_BROKE_"), "a broken weapon: %s" % [said])
	said.clear()
	main.player.deeds.add(&"make")
	check(said.size() == 1 and said[0].begins_with("HIM_MADE_"), "his own work: %s" % [said])
	said.clear()
	for number in 3:
		check(said.is_empty(), "not in the middle of it")
		main.player.melee.killed.emit(null)
	await seconds(HeroTeller.AFTER_FIGHT_SECONDS + 0.4)
	check(said.size() == 1 and said[0].begins_with("HIM_FIGHT_"), "after a fight: %s" % [said])
