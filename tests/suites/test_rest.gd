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
	var bar := main.hud.get_node(^"Safe/Bars/Rest") as StatBar
	main.player.rest.set_value(34.0)
	check(main.notices.get_toast() == tr("NOTICE_TIRED"), "tired: " + main.notices.get_toast())
	check_near(bar.get(&"_ratio"), 0.34, 0.001, "bar")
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
