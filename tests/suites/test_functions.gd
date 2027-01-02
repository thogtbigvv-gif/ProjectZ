extends TestSuite
## What the things of the house do (0.8.1): electricity that is made and used up, the lookout one can
## climb, and that everything says what it is good for.


func _begin(hour := 12.0) -> Main:
	SandboxSettings.active.needs_rate = 0.0
	SandboxSettings.active.cold = 0.0
	var main := await start_story()
	await remove_zombies(main)
	main.story.is_paused = true
	main.home_watch.is_paused = true
	main.clock.minutes = hour * 60.0
	main.player.global_position = main.sister.home.get_centre()
	await get_tree().process_frame
	return main


func _build(main: Main, id: StringName, times := 1) -> void:
	for _i in times:
		main.sister.home.build(Home.find_upgrade(id))
	main.sister.home.site.finish()


## Lets hours go by for the batteries only.
func _pass(power: HomePower, hours: float) -> void:
	for _i in ceili(hours * 60.0 / GameClock.TICK_MINUTES):
		power._on_ticked()


func _find(main: Main, type: String) -> Interactable:
	return main.find_children("*", type, true, false).filter(func(one: Node) -> bool: return not one.is_queued_for_deletion())[0] as Interactable


# --- what it is built from ---

## Nobody should look for a thing without knowing where.
func test_functional_parts() -> void:
	var main := await _begin()
	var stores := Stores.around(main.player)
	for locale: String in ["en", "mn"]:
		TranslationServer.set_locale(locale)
		for id: StringName in [&"solar_panel", &"car_battery", &"light_bulb", &"copper_pipe", &"camel_bell", &"lock", &"bricks"]:
			var item := ItemDatabase.get_item(id)
			check(tr(item.where_key) != item.where_key, "%s: where to look" % id)
			check(not main.sister.home.get_uses(id).is_empty(), "%s is good for something" % id)
			var lines := ListPanel.get_cost_lines({id: 9}, stores)
			check(lines.size() == 2 and lines[1].text.contains(tr(item.where_key)), "the panel says so while it is missing")
	TranslationServer.set_locale("en")
	for pair: Array in [[&"power", &"car_battery", 1], [&"power", &"solar_panel", 2], [&"watch", &"camel_bell", 1], [&"stove", &"bricks", 2], [&"stove", &"copper_pipe", 4]]:
		check(Home.find_upgrade(pair[0]).get_step(pair[2]).costs.has(pair[1]), "%s needs %s" % [pair[0], pair[1]])


## What stands outside for everybody to see has to be within reach.
func test_everything_to_take_apart_can_be_reached() -> void:
	var main := await _begin()
	var map := main.player.get_world_2d().navigation_map
	var kinds := {}
	for salvage: Salvage in get_tree().get_nodes_in_group(&"salvage"):
		for line in salvage.steps:
			for entry in line.split(", "):
				check(ItemDatabase.get_item(StringName(entry.get_slice(" ", 0))) != null, entry)
				kinds[entry.get_slice(" ", 0)] = true
		if Storeys.level_of(salvage, salvage.global_position) != 0:
			continue
		var stand := NavigationServer2D.map_get_closest_point(map, salvage.global_position)
		check(Iso.distance(stand, salvage.global_position) < 1.5, "a place to stand at %s: %.2f" % [EntityId.of(salvage), Iso.distance(stand, salvage.global_position)])
	check(kinds.has("solar_panel") and kinds.has("bricks") and kinds.has("car_battery"), "panels, bricks, batteries: %s" % [kinds.keys()])


# --- electricity --------------------------------------------------------------------------------------

func test_batteries_run_down_and_are_changed() -> void:
	var main := await _begin(22.0)
	var home := main.sister.home
	var told: Array[bool] = []
	home.power.switched.connect(func(has_come_back: bool) -> void: told.append(has_come_back))
	check(not home.power.is_on and home.power.get_room() == 0.0, "none at first")
	_build(main, &"power")
	check(home.power.is_on and home.power.get_share() == 1.0 and told.is_empty(), "new batteries are full")
	await seconds(0.8)
	var lamp := get_tree().get_nodes_in_group(&"home_lamps").filter(func(one: HomeLamp) -> bool: return one.is_electric)[0] as HomeLamp
	check(lamp.is_lit and home.power.get_use() == HomePower.LAMPS, "the lamp burns on them")
	var joy := home.get_value(&"joy")
	_pass(home.power, 10.0)
	check_near(home.power.charge, 20.0, 0.2, "ten hours less")
	_pass(home.power, 21.0)
	check(not home.power.is_on and told == [false], "until they are empty")
	check(main.notices.get_toast() == tr("NOTICE_POWER_OUT"), "he is told: " + main.notices.get_toast())
	await seconds(0.8)
	check(not lamp.is_lit, "it goes out")
	check(home.get_value(&"joy") < joy, "nobody is glad about a dead lamp")
	check(get_tree().get_nodes_in_group(&"home_lamps").any(func(one: HomeLamp) -> bool: return one.is_lit), "the oil lamp burns on")
	var box := _find(main, "PowerBox")
	main.player.global_position = stand_before(box)
	main.player.reset_physics_interpolation()
	main.player.interactor.look = Iso.to_ground(box.global_position - main.player.global_position).normalized()
	await seconds(0.3)
	check(main.player.interactor.focus == box, "one gets there and is offered it: %s" % main.player.interactor.focus)
	for id in HomePower.SPARES:
		while Stores.around(main.player).take(id):
			pass
	check(box.get_action() == tr("ACTION_LOOK_AT"), "nothing to put in")
	main.player.inventory.grid.add(ItemDatabase.make(&"battery"))
	check(box.get_action() == tr("ACTION_ADD_BATTERY") and box.get_subject().contains("0"), "%s %s" % [box.get_action(), box.get_subject()])
	main.speech.clear()
	box.interact(main.player)
	check(home.power.is_on and home.power.charge == HomePower.SPARES[&"battery"] and told == [false, true], "one battery later there is light")
	check(Stores.around(main.player).count(&"battery") == 0, "and the battery is used up")
	check(main.speech.get_text_of(main.player).contains("%"), "he says how much there is")
	main.player.inventory.grid.add(ItemDatabase.make(&"car_battery"))
	check(box.get_action() == tr("ACTION_LOOK_AT"), "no room for a whole car battery yet")
	home.power.charge = 0.0
	box.interact(main.player)
	check(home.power.charge == HomePower.SPARES[&"car_battery"], "one out of a car fills it")


func test_the_sun_fills_them() -> void:
	var main := await _begin(12.5)
	var home := main.sister.home
	_build(main, &"power", 2)
	await seconds(0.3)
	home.power.charge = 10.0
	var gain := home.power.get_gain()
	check(gain > 2.0, "at noon the panels give %.1f" % gain)
	_pass(home.power, 1.0)
	check_near(home.power.charge, 10.0 + gain, 0.1, "that is what comes in")
	check(home.power.describe() == tr("POWER_CHARGING"), "and what is said")
	_build(main, &"power")
	check_near(home.power.get_gain(), gain * 2.0, 0.05, "twice as many panels, twice as much")
	main.weather.sight = 0.3
	check(home.power.get_gain() < gain * 0.25, "a storm leaves little of it")
	main.clock.minutes = 23.0 * 60.0
	await seconds(0.3)
	check(home.power.get_gain() == 0.0 and home.power.get_use() >= HomePower.WIRE, "at night they only give")


## A day of sun has to be worth more than a night takes, or nobody would build it.
func test_a_clear_day_is_enough_for_the_night() -> void:
	for level: int in [2, 3]:
		var main := await _begin(8.0)
		var home := main.sister.home
		_build(main, &"power", level)
		home.power.charge = 20.0
		var least := INF
		for i in 24 * 2:
			main.clock.minutes = (8.0 + i * 0.5) * 60.0
			await get_tree().process_frame
			for lamp: HomeLamp in get_tree().get_nodes_in_group(&"home_lamps"):
				lamp.is_lit = lamp._is_wanted() and fposmod(8.0 + i * 0.5, 24.0) > 15.0 and fposmod(8.0 + i * 0.5, 24.0) < 23.0
			_pass(home.power, 0.5)
			least = minf(least, home.power.charge)
		print("        electricity, level %d: 20 in the morning, %.0f a day later, never below %.0f of %.0f" % [level, home.power.charge, least, home.power.get_room()])
		check(home.power.charge > 20.0, "more than the day before")
		main.queue_free()
		await get_tree().process_frame


func test_what_lives_on_it() -> void:
	var main := await _begin(22.0)
	var home := main.sister.home
	_build(main, &"power", 3)
	var wire := get_tree().get_nodes_in_group(&"traps").filter(func(trap: Trap) -> bool: return trap.kind == &"current")[0] as Trap
	var zombie := main.spawn_zombie(Iso.tile_to_screen(Vector2(48.0, 22.0)), load("res://entities/zombie/walker.tres") as ZombieConfig)
	zombie.set_physics_process(false)
	var health := zombie.health.current
	var before := home.power.charge
	wire._on_body_entered(zombie)
	check(zombie.health.current < health and is_equal_approx(home.power.charge, before - HomePower.STRIKE), "the wire strikes, and that costs something")
	before = home.power.charge
	var story := main.find_children("*", "Story", true, false)[0] as Story
	var radio := get_tree().get_nodes_in_group(&"mementos").filter(func(one: Memento) -> bool: return one.id == &"radio")[0] as Memento
	story.look_at(radio, main.player)
	check(is_equal_approx(home.power.charge, before - HomePower.RADIO), "so does the radio")
	var insulation := home.building.get_climate().insulation
	home.power.charge = 0.1
	home.power.take(0.1)
	check(not home.power.is_on and home.building.get_climate().insulation < insulation, "the fan stands still")
	wire._seconds += 10.0
	health = zombie.health.current
	var uses := wire.uses_left
	wire._on_body_entered(zombie)
	check(zombie.health.current == health and wire.uses_left == uses, "and the wire is only a wire")


func test_it_is_saved() -> void:
	var main := await _begin(12.0)
	_build(main, &"power", 2)
	main.sister.home.power.charge = 17.0
	check(main.save_game() and main.load_game(), "saved and loaded")
	check_near(main.sister.home.power.charge, 17.0, 0.2, "the same as before")
	check(main.sister.home.power.is_on, "on")
	main.sister.home.power.charge = 0.05
	main.sister.home.power.take(0.05)
	check(main.save_game() and main.load_game(), "saved and loaded")
	check(not main.sister.home.power.is_on, "empty stays empty")
	var state := main.sister.home.save_state()
	state.erase("power")
	main.sister.home.load_state(state)
	check(main.sister.home.power.is_on, "without a word about it, it works")


# --- the lookout ----------------------------------------------------------------------------------------

func test_climbing_the_lookout() -> void:
	var main := await _begin()
	var player := main.player
	_build(main, &"watch")
	var post := _find(main, "LookoutPost") as LookoutPost
	player.global_position = PathFollower.nearest_walkable(player, post.get_stand(post.global_position + Vector2(-20, 20)))
	player.reset_physics_interpolation()
	await seconds(0.3)
	check(player.interactor.focus == post, "at the foot of the ladder it is offered: %s" % player.interactor.focus)
	var stood := player.global_position
	var zoom := main.camera.zoom.x
	var north := main.spawn_zombie(Iso.tile_to_screen(Vector2(48.0, 20.0)), load("res://entities/zombie/walker.tres") as ZombieConfig)
	var far := main.spawn_zombie(Iso.tile_to_screen(Vector2(20.0, 20.0)), load("res://entities/zombie/walker.tres") as ZombieConfig)
	for zombie: Zombie in [north, far]:
		zombie.set_physics_process(false)
	main.speech.say(main.sister, "Something else.")
	await use(player)
	await seconds(0.3)
	check(post.holds(player) and player.interaction.can_stop(), "he is up there")
	check(player.animation.animator.position.y < -40.0, "high above the ground: %.0f" % player.animation.animator.position.y)
	check(main.camera.zoom.x <= zoom, "one sees more")
	check(post.seen == ([north] as Array[Zombie]), "one of them is near enough: %d" % post.seen.size())
	var words := main.speech.get_text_of(player)
	check(words.to_lower().contains(tr("TOWER_NORTH")) and words.contains("1"), "he says where: " + words)
	check(main.find_children("*", "LookoutMarks", true, false).size() == 1, "and it is marked")
	player.interaction.stop()
	check(player.animation.animator.position == Vector2.ZERO and player.global_position.distance_to(stood) < 20.0, "down again, at the ladder")
	check(main.camera.zoom.x == zoom and main.camera.glance == Vector2.ZERO and not post.holds(player), "as before")
	_build(main, &"watch")
	post = _find(main, "LookoutPost") as LookoutPost
	far.global_position = Iso.tile_to_screen(Vector2(27.5, 24.0))
	check(post.find_in_view().size() == 2, "from the second one he sees further")
	main.clock.minutes = 24.0 * 60.0
	await seconds(0.3)
	check(post.find_in_view().size() < 2, "but not in the dark")


func test_he_comes_down_in_time() -> void:
	var main := await _begin()
	_build(main, &"watch", 2)
	var post := _find(main, "LookoutPost") as LookoutPost
	main.player.global_position = PathFollower.nearest_walkable(main.player, post.get_stand(post.global_position + Vector2(-20, 20)))
	main.player.reset_physics_interpolation()
	await seconds(0.3)
	await use(main.player)
	await seconds(0.2)
	check(post.holds(main.player), "up")
	var zombie := main.spawn_zombie(post.global_position + Vector2(-40, 30), load("res://entities/zombie/walker.tres") as ZombieConfig)
	zombie.perception.alert(main.player.global_position)
	zombie.change_state(&"chase")
	await seconds(0.3)
	check(not post.holds(main.player) and main.player.animation.animator.position.y > -5.0, "down before it is at the ladder")
	check(not post.is_possible() and not tr(post.get_refusal()).is_empty(), "and not up again as long as it is there")


func test_the_lookout_knows_where_the_horde_comes_from() -> void:
	for number in 3:
		var main := await _begin()
		main.horde.rng.seed = 40 + number
		main.clock.minutes = (3 * 24.0 + 8.0) * 60.0
		main.horde.plan(4)
		main.horde.announce()
		check(not main.horde.side.is_empty(), "the side is known in the morning")
		_build(main, &"watch")
		var post := _find(main, "LookoutPost") as LookoutPost
		post.seen = post.find_in_view()
		check(post.describe().contains(tr("FROM_" + String(main.horde.side).to_upper())), post.describe())
		var side := main.horde.side
		main.horde.load_state(JSON.parse_string(JSON.stringify(main.horde.save_state())))
		check(main.horde.side == side, "also after loading")
		main.horde.begin()
		check(main.horde.side == side, "and that is where they come from: %s, %s" % [side, main.horde.side])
		main.queue_free()
		await get_tree().process_frame


# --- the rest ---------------------------------------------------------------------------------------------

func test_the_boiler_and_the_rack() -> void:
	var main := await _begin()
	var home := main.sister.home
	home.get_stores().put(ItemDatabase.make(&"snow_bottle"))
	main.player.global_position = PathFollower.nearest_walkable(main.player, home.get_stove().global_position)
	var before := home.get_stove().get_heating(main.player)
	check(not before.is_empty() and before[0].fuel_minutes > 0.0, "snow on the stove takes wood")
	_build(main, &"stove", 4)
	var after := home.get_stove().get_heating(main.player)
	check(after[0].fuel_minutes == 0.0 and after[0].seconds < before[0].seconds * 0.5, "in the boiler it does not")
	_build(main, &"bench", 2)
	var racks := main.find_children("*", "LootContainer", true, false).filter(func(one: LootContainer) -> bool: return one.type.id == &"weapon_rack")
	check(racks.size() == 1, "one rack")
	var rack := racks[0] as LootContainer
	check(rack.get_grid().add(ItemDatabase.make(&"axe")) and home.get_stores().count(&"axe") > 0, "an axe hangs on it, and is at home")


## Nobody should have to guess what a thing is good for.
func test_everything_says_what_it_does() -> void:
	var main := await _begin()
	var home := main.sister.home
	for locale: String in ["en", "mn"]:
		TranslationServer.set_locale(locale)
		for upgrade in Home.get_upgrades():
			for level in range(1, upgrade.levels + 1):
				var key := upgrade.get_use_key(level)
				check(tr(key) != key and tr(key).length() > 20, "%s: %s" % [locale, key])
			for other in upgrade.works_with:
				check(Home.find_upgrade(other) != null and other != upgrade.id, "%s works with %s" % [upgrade.id, other])
	TranslationServer.set_locale("en")
	_open_panel(main)
	for upgrade in Home.get_upgrades():
		main.work_panel.choose("build_" + upgrade.id)
		var entry := main.work_panel._find("build_" + upgrade.id) as ListPanel.Entry
		check(entry.lines[0].text == tr(upgrade.get_use_key(1)), "%s says it first" % upgrade.id)
		check(upgrade.works_with.is_empty() or entry.lines.any(func(line: Condition.Line) -> bool: return line.text == tr(Home.find_upgrade(upgrade.works_with[0]).name_key)), "and what it works with")
	main.work_panel.choose("")
	check(not (main.work_panel._bars._rows[&"power"] as Control).visible, "no electricity, no bar for it")
	main.work_panel.close()
	_build(main, &"power")
	await get_tree().process_frame
	check(main.notices.get_toast() == tr("USE_POWER"), "it says so once more when it is built: " + main.notices.get_toast())
	_open_panel(main)
	check((main.work_panel._bars._rows[&"power"] as Control).visible, "and then there is a bar")


func _open_panel(main: Main) -> void:
	var toolbox := main.sister.home.building.find_children("*", "Toolbox", true, false)[0] as Toolbox
	main.player.global_position = PathFollower.nearest_walkable(main.player, toolbox.global_position)
	main.player.reset_physics_interpolation()
	toolbox.interact(main.player)


## A game saved up there finds him at the foot of the ladder, not inside the posts.
func test_saved_on_the_lookout() -> void:
	var main := await _begin()
	_build(main, &"watch")
	var post := _find(main, "LookoutPost") as LookoutPost
	main.player.global_position = PathFollower.nearest_walkable(main.player, post.get_stand(post.global_position + Vector2(-20, 20)))
	main.player.reset_physics_interpolation()
	await seconds(0.3)
	await use(main.player)
	await seconds(0.2)
	check(post.holds(main.player), "up")
	var at := SaveFile.unpack_point(main.player.save_state().position)
	check(Iso.distance(at, PathFollower.nearest_walkable(main.player, at)) < 0.2, "where one can stand: %.2f m off" % Iso.distance(at, PathFollower.nearest_walkable(main.player, at)))
