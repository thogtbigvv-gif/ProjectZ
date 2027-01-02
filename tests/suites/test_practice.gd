extends TestSuite
## Fighting is learned with the body: blows flow into one another, he recovers sooner, keeps
## his eyes on them. But he stays a boy of sixteen who gets cold, tired, hurt and nervous.

const LINKED := {&"hammer": [&"swing", &"swing_back"], &"kitchen_knife": [&"stab", &"stab_back"], &"crowbar": [&"swipe", &"swipe_back"]}


func _armed(weapon: StringName, level := 0) -> Player:
	var player := add_player()
	if not weapon.is_empty():
		player.inventory.grid.add(ItemDatabase.make(weapon))
		player.inventory.equip(player.inventory.grid.stacks[0])
	player.melee.rng.seed = 5
	_teach(player, level)
	return player


func _teach(player: Player, level: int, skill := &"fight") -> void:
	if level > 0:
		player.deeds.add(StringName("taught_" + skill), Skill.POINTS[level - 1] - player.skills.get_points(Skill.find(skill)))


## Somebody who is after him and does not move.
func _hunter(offset: Vector2) -> Zombie:
	var zombie := add_zombie(Iso.to_screen(offset), -offset.normalized())
	zombie.set_physics_process(false)
	zombie.state_id = &"chase"
	return zombie


## Clicks all the time for so long. Returns the movements in the order in which they began.
func _hammer_away(player: Player, duration: float, has_breath := true) -> Array[StringName]:
	var shown: Array[StringName] = []
	var last := -1.0
	for _i in roundi(duration * 60.0):
		if has_breath:
			player.stamina.current = player.stamina.maximum
		player.try_attack(Vector2.RIGHT)
		if player.state == Player.State.ATTACK and (shown.is_empty() or player.get_state_time() <= last):
			shown.append(player.strikes.action)
		last = player.get_state_time() if player.state == Player.State.ATTACK else INF
		await get_tree().physics_frame
	return shown


# --- blows that flow ------------------------------------------------------------------------------------

func test_every_link_is_drawn() -> void:
	var player := add_player()
	var frames := player.animator.sprite_frames
	var hits: Dictionary = frames.get_meta(&"hits")
	var actions: Array[StringName] = [PlayerStrikes.HOOK.blow]
	var heavy: Array[StringName] = []
	for id in ItemDatabase.get_all():
		var weapon := ItemDatabase.get_item(id).find(WeaponProperties) as WeaponProperties
		if weapon == null:
			continue
		if weapon.link.is_empty():
			heavy.append(id)
			continue
		actions.append(weapon.link)
		var held := load(OverlaySprite.FRAMES % ("held/%s" % weapon.look)) as SpriteFrames
		var name_e := StringName("%s_e" % weapon.link)
		check(held.has_animation(name_e) and held.get_frame_count(name_e) == frames.get_frame_count(name_e), "%s is drawn with %s" % [weapon.look, weapon.link])
	check(heavy == ([&"axe"] as Array[StringName]), "only the axe cannot be turned round in the air: %s" % [heavy])
	for action in actions:
		check(hits.has(action), "%s lands somewhere" % action)
		for suffix in Facing.SUFFIXES:
			check(frames.has_animation(StringName("%s_%s" % [action, suffix])), "%s_%s" % [action, suffix])


func test_a_beginner_strikes_one_by_one() -> void:
	for id: StringName in LINKED:
		var player := _armed(id)
		await seconds(0.1)
		var shown := await _hammer_away(player, 2.5)
		check(shown.size() >= 3 and shown.all(func(action: StringName) -> bool: return action == LINKED[id][0]), "%s: %s" % [id, shown])
		player.free()


func test_with_practice_one_blow_follows_out_of_the_other() -> void:
	for id: StringName in LINKED:
		var counts: Array[int] = []
		for level: int in [0, 1, 3]:
			var player := _armed(id, level)
			await seconds(0.1)
			var shown := await _hammer_away(player, 3.0)
			counts.append(shown.size())
			var there: StringName = LINKED[id][0]
			var back: StringName = LINKED[id][1]
			if level == 1:
				check(shown.slice(0, 4) == [there, back, there, back], "%s, two and two: %s" % [id, shown])
				check(player.strikes.link <= 1, "no third")
			elif level == 3:
				check(shown.slice(0, 4) == [there, back, there, there], "%s, three in a row: %s" % [id, shown])
			player.free()
		check(counts[0] < counts[1] and counts[1] <= counts[2], "%s, blows in three seconds: %s" % [id, counts])


func test_an_axe_is_an_axe() -> void:
	var player := _armed(&"axe", 5)
	await seconds(0.1)
	var shown := await _hammer_away(player, 2.5)
	check(shown.all(func(action: StringName) -> bool: return action == &"chop"), "%s" % [shown])


func test_fists() -> void:
	var player := _armed(&"", 3)
	await seconds(0.1)
	var shown := await _hammer_away(player, 1.4)
	check(shown.slice(0, 3) == [&"jab", &"cross", &"hook"], "left, right, left hook: %s" % [shown])
	check(shown.size() > 3 and shown[3] == &"jab", "and from the beginning: %s" % [shown])


## Nothing is struck for nothing: each blow costs its strength, and one out of the swing has less behind it.
func test_a_linked_blow_has_its_price() -> void:
	var player := _armed(&"hammer", 1)
	var zombie := _hunter(Vector2(0.9, 0))
	zombie.health.maximum = 1000.0
	zombie.health.current = 1000.0
	await seconds(0.1)
	var lost: Array[float] = []
	var spent: Array[float] = []
	player.melee.struck.connect(func(_targets: int, _is_critical: bool) -> void:
		lost.append(1000.0 - zombie.health.current)
		zombie.health.current = 1000.0
		player.melee.rng.seed = 7)
	player.melee.rng.seed = 7
	for _i in 60:
		player.stamina.current = player.stamina.maximum
		player.try_attack(Vector2.RIGHT)
		if player.get_state_time() == 0.0 and player.state == Player.State.ATTACK:
			spent.append(player.stamina.maximum - player.stamina.current)
		await get_tree().physics_frame
	check(lost.size() >= 2, "two have landed")
	check_near(lost[1] / lost[0], PlayerStrikes.LINK_POWER, 0.01, "the second is weaker")


func test_the_second_one_comes_from_the_other_side() -> void:
	var player := _armed(&"crowbar", 1)
	var sides: Array[bool] = []
	player.melee.swept.connect(func(_direction: Vector2, _reach: float, _half_angle: float, _has_hit: bool, is_back: bool) -> void: sides.append(is_back))
	await seconds(0.1)
	await _hammer_away(player, 2.2)
	check(sides.slice(0, 3) == ([false, true, false] as Array[bool]), "there and back: %s" % [sides])


func test_what_lands_is_what_is_shown() -> void:
	var player := _armed(&"crowbar", 5)
	var hits: Dictionary = player.animator.sprite_frames.get_meta(&"hits")
	await seconds(0.1)
	for _i in 180:
		player.stamina.current = player.stamina.maximum
		player.try_attack(Vector2.RIGHT)
		if player.state == Player.State.ATTACK:
			check(player.animator.action == player.strikes.action and (player.animator.frame >= int(hits[player.strikes.action])) == player.strikes.has_landed,
					"%s, frame %d" % [player.animator.action, player.animator.frame])
		await get_tree().physics_frame


func test_a_hit_ends_the_row() -> void:
	var player := _armed(&"hammer", 3)
	var zombie := _hunter(Vector2(0.9, 0))
	await seconds(0.1)
	player.try_attack(Vector2.RIGHT)
	await seconds(0.25)
	player.receive_hit(5.0, zombie)
	player.try_attack(Vector2.RIGHT)
	await wait_for(func() -> bool: return player.state == Player.State.ATTACK, 1.0)
	check(player.strikes.action == &"swing" and player.strikes.link == 0, "from the beginning: %s" % player.strikes.action)


# --- a little better every time ---------------------------------------------------------------------------

func test_it_grows_with_every_deed() -> void:
	var player := add_player()
	check(player.practice.get_factor(&"recovery") == 1.0 and player.practice.get_factor(&"agility") == 1.0 and player.practice.get_calm() == 0.0, "the beginner is the one everybody knows")
	var before := 1.0
	for _i in 8:
		player.deeds.add(&"kill")
		var now := player.practice.get_factor(&"recovery")
		check(now < before, "quicker than before: %.3f" % now)
		before = now
	check(player.skills.get_level(&"fight") == 1, "and only one level so far")
	_teach(player, 5)
	check_near(player.practice.get_factor(&"recovery"), 0.75, 0.001, "a quarter at most")
	player.deeds.add(&"kill", 1000.0)
	check_near(player.practice.get_factor(&"recovery"), 0.75, 0.001, "and never more")


func test_he_is_sooner_on_his_feet() -> void:
	var took: Array[float] = []
	for level: int in [0, 5]:
		var player := _armed(&"", level)
		var zombie := _hunter(Vector2(1.0, 0))
		await seconds(0.1)
		player.receive_hit(1.0, zombie)
		took.append(await wait_for(func() -> bool: return player.state == Player.State.MOVE, 1.0))
		player.free()
		zombie.free()
	check_near(took[0], 0.28, 0.04, "the beginner as before")
	check(took[1] < took[0] * 0.75, "%s" % [took])


func test_lighter_steps() -> void:
	var ways: Array[float] = []
	for level: int in [0, 5]:
		var player := add_player()
		_teach(player, level, &"endurance")
		Input.action_press(&"move_right")
		await seconds(0.12)
		ways.append(player.ground_velocity.length())
		await seconds(0.6)
		check_near(player.ground_velocity.length(), player.config.walk_speed, 0.05, "but not faster")
		Input.action_release(&"move_right")
		await seconds(0.3)
		player.free()
	check(ways[1] > ways[0] * 1.1, "gets going sooner: %s" % [ways])


# --- eyes and hands -----------------------------------------------------------------------------------------

func test_he_keeps_his_eyes_on_them() -> void:
	for level: int in [0, 1]:
		var player := _armed(&"hammer", level)
		player.face(Vector2.RIGHT)
		var zombie := _hunter(Vector2(-2.5, 0))
		await seconds(0.1)
		player.raise_guard(3.0)
		await seconds(0.6)
		check(player.facing == (Facing.E if level == 0 else Facing.W), "level %d: %d" % [level, player.facing])
		player.free()
		zombie.free()


func test_his_hands_are_up_before_it_begins() -> void:
	for level: int in [1, 2]:
		var player := _armed(&"hammer", level)
		var zombie := _hunter(Vector2(3.0, 0))
		await seconds(0.6)
		check(player.is_on_guard() == (level == 2), "level %d" % level)
		if level == 2:
			check(player.animator.action == &"ready", "one sees it: %s" % player.animator.action)
			zombie.state_id = &"idle"
			await seconds(1.2)
			check(not player.is_on_guard(), "and down again when nobody is there")
		player.free()
		zombie.free()


func test_busy_hands_stay_where_they_are() -> void:
	var player := _armed(&"hammer", 3)
	player.begin_task("TASK_PRY", 3.0, func() -> void: pass)
	_hunter(Vector2(3.0, 0))
	await seconds(0.6)
	check(player.task.is_busy() and not player.is_on_guard(), "goes on with it")


# --- not perfect --------------------------------------------------------------------------------------------

func test_the_body_does_not_always_obey() -> void:
	var player := _armed(&"hammer", 3)
	await seconds(0.2)
	check(player.practice.get_form() == 1.0 and player.practice.get_reasons().is_empty() and player.practice.get_links() == 2, "fresh and warm")
	var best := player.practice.get_bonus(&"recovery")
	var spoil: Dictionary[StringName, Callable] = {
		&"breath": func() -> void: player.stamina.current = 5.0,
		&"cold": func() -> void: player.body_temperature.set_value(34.5),
		&"tired": func() -> void: player.rest.set_value(5.0),
		&"hurt": func() -> void: player.health.current = 20.0}
	for reason in spoil:
		player.stamina.restore(player.stamina.maximum, false)
		player.body_temperature.set_value(37.0)
		player.rest.set_value(100.0)
		player.health.current = player.health.maximum
		spoil[reason].call()
		check(player.practice.get_reasons() == ([reason] as Array[StringName]), "%s: %s" % [reason, player.practice.get_reasons()])
		check(player.practice.get_bonus(&"recovery") > best * 0.9 and player.practice.get_bonus(&"recovery") < 0.0, "%s costs him some of it, not all" % reason)
	for reason in spoil:
		spoil[reason].call()
	check(player.practice.get_form() == PracticeComponent.LEAST_FORM and player.practice.get_links() == 1, "all at once: %.2f" % player.practice.get_form())


func test_too_many_of_them() -> void:
	var forms: Array[float] = []
	for level: int in [1, 4]:
		var player := _armed(&"hammer", level)
		var zombies: Array[Zombie] = []
		for i in 4:
			zombies.append(_hunter(Vector2.from_angle(i * TAU / 4.0) * 3.0))
		await seconds(0.3)
		forms.append(player.practice.get_form())
		check(player.practice.get_reasons() == ([&"crowd"] as Array[StringName]), "%s" % [player.practice.get_reasons()])
		player.free()
		for zombie in zombies:
			zombie.free()
	check(forms[0] < forms[1] and forms[1] < 1.0, "the longer he has done it, the calmer: %s" % [forms])


func test_a_beginner_has_nothing_to_lose() -> void:
	var player := _armed(&"hammer")
	player.body_temperature.set_value(34.5)
	player.rest.set_value(5.0)
	for effect in SkillsComponent.GRADUAL:
		check(player.practice.get_factor(effect) == 1.0, "%s" % effect)


## Better, not invincible. He is done with one of them sooner; but whoever strikes without a
## pause is soon out of breath, master or not.
func test_no_superman() -> void:
	var fells := {}
	var done := {}
	for level: int in [0, 1, 3, 5]:
		var player := _armed(&"hammer", level)
		var zombie := _hunter(Vector2(0.9, 0))
		zombie.health.maximum = 100000.0
		zombie.health.current = 100000.0
		await seconds(0.1)
		var took := 0.0
		for frame in 600:
			player.try_attack(Vector2.RIGHT)
			await get_tree().physics_frame
			if took == 0.0 and zombie.health.current <= 99900.0:
				took = frame / 60.0
		fells[level] = snappedf(took, 0.01)
		done[level] = roundi(100000.0 - zombie.health.current)
		player.free()
		zombie.free()
	print("        seconds for 100 health: ", fells, ", damage in ten seconds without a pause: ", done)
	check(fells[1] < fells[0] and fells[3] <= fells[1] and fells[5] <= fells[3], "done sooner: %s" % fells)
	check(fells[5] > fells[0] * 0.45, "but it still takes him a while")
	check(done[1] > done[0] * 0.95 and done[3] > done[0] and done[5] > done[3], "and has more left in the long run: %s" % done)
	check(done[5] < done[0] * 1.8, "but he is no machine")


# --- what teaches him ---------------------------------------------------------------------------------------

func test_making_them_miss() -> void:
	var player := _armed(&"hammer", 2)
	var zombie := add_zombie(Iso.to_screen(Vector2(0.9, 0)), Vector2.LEFT)
	await seconds(0.05)
	zombie.change_state(&"attack")
	await seconds(maxf(zombie.config.attack_hit_time - 0.25, 0.0))
	player.face(Vector2.RIGHT)
	check(player.try_dodge(), "a step back")
	await seconds(0.6)
	check(player.health.current == player.health.maximum and player.deeds.get_total(&"evade") == 1.0, "it hit the air: %.0f" % player.deeds.get_total(&"evade"))
	check_near(player.practice.take_opening(), 0.06 * player.skills.get_growth(&"fight") * 5.0, 0.03, "an opening")
	check(player.practice.take_opening() == 0.0, "for one blow")
	player.practice.on_missed(zombie)
	check(player.deeds.get_total(&"evade") == 1.0, "walking past is no art")


func test_getting_away_counts() -> void:
	var player := add_player()
	var zombie := _hunter(Vector2(3.0, 0))
	await seconds(0.5)
	check(player.deeds.get_total(&"faced") == 0.0, "not over yet")
	zombie.global_position = Iso.to_screen(Vector2(20.0, 0))
	await seconds(PracticeComponent.OVER_SECONDS * 0.5)
	check(player.deeds.get_total(&"faced") == 0.0, "nobody can be sure")
	await seconds(PracticeComponent.OVER_SECONDS * 0.5 + 0.6)
	check(player.deeds.get_total(&"faced") == 1.0, "now it is")
	zombie.global_position = Iso.to_screen(Vector2(3.0, 0))
	await seconds(0.5)
	zombie.global_position = Iso.to_screen(Vector2(20.0, 0))
	await seconds(PracticeComponent.OVER_SECONDS + 0.6)
	check(player.deeds.get_total(&"faced") == 1.0, "teasing the same one teaches nothing")


func test_it_is_still_there_after_loading() -> void:
	var player := _armed(&"hammer", 3)
	player.deeds.add(&"kill", 5.0)
	var saved: Dictionary = JSON.parse_string(JSON.stringify(player.save_state()))
	var other := add_player()
	other.load_state(saved)
	check(other.practice.get_links() == 2, "three in a row")
	check_near(other.practice.get_factor(&"recovery"), player.practice.get_factor(&"recovery"), 0.0001, "to the last deed")


# --- told -----------------------------------------------------------------------------------------------------

func test_his_page_says_what_he_can_do() -> void:
	var main := await start_story()
	_teach(main.player, 2)
	for locale: String in ["en", "mn"]:
		TranslationServer.set_locale(locale)
		for skill in Skill.get_all():
			for level: int in skill.milestones:
				check(level >= 1 and level <= 5 and tr(skill.milestones[level]) != skill.milestones[level], "%s in %s" % [skill.milestones[level], locale])
		for key: String in PracticeComponent.REASONS.values():
			check(tr(key) != key, "%s in %s" % [key, locale])
	TranslationServer.set_locale("en")
	main.player.rest.set_value(5.0)
	main.hero_panel.open()
	main.hero_panel.turn_to(HeroPanel.SKILLS)
	main.hero_panel.choose("fight")
	var view := main.hero_panel.find_children("*", "SkillView", true, false)[0] as SkillView
	var texts := view.find_children("*", "Label", true, false).filter(func(label: Label) -> bool: return label.is_visible_in_tree()).map(func(label: Label) -> String: return label.text)
	for key: String in ["SKILL_FIGHT_1", "SKILL_FIGHT_2", "SKILL_FIGHT_3", "FORM_TIRED"]:
		check(texts.any(func(text: String) -> bool: return text.contains(tr(key))), "%s: %s" % [key, texts])
	check(texts.find(tr("SKILL_FROM") % 4) > texts.find(tr("SKILL_FIGHT_4")) and tr("SKILL_FROM") % 2 not in texts, "what he cannot do yet says from when on: %s" % [texts])


## The longest page there is, in the longer language, on both screens: nothing may leave the screen.
func test_his_page_fits_on_the_screen() -> void:
	var main := await start_story()
	main.player.rest.set_value(5.0)
	TranslationServer.set_locale("mn")
	for level: int in [2, 4, 5]:
		_teach(main.player, level)
		for touch: bool in [false, true]:
			main.hero_panel.set_touch(touch)
			main.hero_panel.open()
			main.hero_panel.turn_to(HeroPanel.SKILLS)
			main.hero_panel.choose("fight")
			await seconds(0.5)
			var area := main.hero_panel.get_area()
			check(main.get_viewport().get_visible_rect().encloses(area), "level %d, touch %s: %s" % [level, touch, area])
			main.hero_panel.close()
	TranslationServer.set_locale("en")


func test_the_morning_after() -> void:
	var main := await start_story()
	main.events.is_paused = true
	main.sister.set_physics_process(false)
	for zombie: Node in get_tree().get_nodes_in_group(&"zombies"):
		zombie.free()
	var said: Array[String] = []
	main.story.remarked.connect(func(_who: StringName, key: String) -> void: said.append(key))
	var teller := main.player.get_meta(&"hero_teller") as HeroTeller
	main.clock.minutes = 15.0 * 60.0
	teller._on_ticked()
	for _i in HeroTeller.SORE_FROM:
		main.player.deeds.add(&"kill")
	said.clear()
	main.clock.minutes = 33.0 * 60.0
	teller._on_ticked()
	check(said.any(func(key: String) -> bool: return key.begins_with("HIM_PRACTISED_")), "he feels it: %s" % [said])
	said.clear()
	main.clock.minutes = 57.0 * 60.0
	teller._on_ticked()
	check(not said.any(func(key: String) -> bool: return key.begins_with("HIM_PRACTISED_")), "not after a quiet day: %s" % [said])


## A cupboard that he has emptied himself is no surprise, also not after loading.
func test_he_remembers_what_he_has_searched() -> void:
	var main := await start_story()
	var said: Array[String] = []
	main.story.remarked.connect(func(_who: StringName, text: String) -> void: said.append(text))
	var place: LootContainer = null
	for container: LootContainer in get_tree().get_nodes_in_group(&"containers"):
		if Renewal.can_refill(container):
			place = container
			break
	main.player.deeds.add(&"search", 5.0)
	place.get_grid().load_array([])
	check(main.save_game() and main.load_game(), "saved and loaded")
	for container: LootContainer in get_tree().get_nodes_in_group(&"containers"):
		if Renewal.can_refill(container):
			place = container
			break
	check(place.is_spent(), "the same one")
	main.player.container_opened.emit(place)
	check(said.is_empty(), "he knew that it was empty: %s" % [said])
	main.player.deeds.add(&"search")
	main.player.container_opened.emit(place)
	check(said.size() == 1 and said[0].begins_with("HIM_EMPTY"), "one that he has just searched is a disappointment: %s" % [said])
	var teller := main.player.get_meta(&"hero_teller") as HeroTeller
	said.clear()
	put(main.player, Vector2(26.0, 24.0))
	main.clock.minutes = 5.0 * 24.0 * 60.0 + 12.0 * 60.0
	check(main.save_game() and main.load_game(), "once more, days later")
	teller = main.player.get_meta(&"hero_teller") as HeroTeller
	teller._on_ticked()
	check(said.filter(func(text: String) -> bool: return text.begins_with("HIM_ALONE")).is_empty(), "no thoughts in the very first moment: %s" % [said])
