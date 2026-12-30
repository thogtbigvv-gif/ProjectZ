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
			for key: String in [skill.name_key, skill.text_key]:
				check(tr(key) != key, "%s in %s" % [key, language])
			for line in SkillsComponent.describe(skill, 2):
				check(not line.contains("EFFECT_"), "%s in %s" % [line, language])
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
