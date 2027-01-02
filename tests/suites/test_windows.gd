extends TestSuite
## Zombies and windows: who comes in through one, what holds them, and what throws them back out.

const WALKER := "res://entities/zombie/walker.tres"
## Before the front window of the living room, and the spot behind it.
const OUTSIDE := Vector2(4.5, 7.4)
const INSIDE := Vector2(2.6, 4.4)


func after_each() -> void:
	SandboxSettings.active = SandboxSettings.new()
	await super()


## Alone with him in the house of the family, every door shut.
func _start() -> Main:
	var main := await start_game()
	await remove_zombies(main)
	for door: Door in main.district.find_children("*", "Door", true, false):
		door.set_open(false)
	return main


func _tile(home: Home, tile: Vector2) -> Vector2:
	return home.building.to_global(Iso.tile_to_screen(tile))


func _window(building: Building, axis: String, cell: Vector2i) -> WindowPane:
	for window: WindowPane in building.find_children("*", "WindowPane", true, false):
		if window.axis == axis and window.cell == cell:
			return window
	return null


## Somebody who saw him go in, standing at `tile` of the house.
func _come(main: Main, home: Home, tile: Vector2) -> Zombie:
	var zombie := main.spawn_zombie(_tile(home, tile), load(WALKER) as ZombieConfig)
	await seconds(0.1)
	zombie.perception.alert(main.player.global_position)
	zombie.change_state(&"chase")
	return zombie


func test_one_comes_in() -> void:
	var main := await _start()
	var home := Home.find(main)
	var window := _window(home.building, "n", Vector2i(4, 6))
	put(main.player, Iso.screen_to_tile(_tile(home, INSIDE)))
	var zombie := await _come(main, home, OUTSIDE)
	check(await wait_for(func() -> bool: return zombie.state_id == &"climb", 4.0) >= 0.0, "goes for the window: %s" % zombie.state_id)
	var rest_y := zombie.animator.offset.y
	var climb := zombie.state as ZombieClimbState
	check(climb.window == window, "the one before him")
	var took := await wait_for(func() -> bool: return window.is_broken, 8.0)
	check(took > 1.5, "the glass takes a few blows: %.1f s" % took)
	check(await wait_for(func() -> bool: return climb.is_in_window(), 2.0) >= 0.0, "then it climbs")
	await wait_for(func() -> bool: return climb._over > 0.45, 3.0)
	check(zombie.animator.action == &"climb" and zombie.animator.offset.y < rest_y - 10.0, "over the sill")
	check(window.climber == zombie, "nobody else has room")
	var saved := zombie.save_state()
	check(not home.is_inside(SaveFile.unpack_point(saved.position)), "a saved game finds it before the wall, not in it")
	took = await wait_for(func() -> bool: return zombie.state_id != &"climb", 3.0)
	check(took > 0.0 and home.is_inside(zombie.global_position), "and is in the room")
	check(is_equal_approx(zombie.animator.offset.y, rest_y) and window.climber == null and not zombie.state.drives_body, "on its feet again")
	check(Iso.distance(zombie.global_position, PathFollower.nearest_walkable(zombie, zombie.global_position)) < 0.15, "where one can walk")
	took = await wait_for(func() -> bool: return main.player.health.current < 100.0, 8.0)
	check(took > 0.0, "and at him")


func test_boards_hold_one_but_not_two() -> void:
	var main := await _start()
	var home := Home.find(main)
	for window in home.get_windows():
		window.board_up()
	for door in home.get_outer_doors():          # nothing else to try
		door.health.maximum = 100000.0
		door.health.restore(100000.0)
	var window := _window(home.building, "n", Vector2i(4, 6))
	var warnings: Array[Node2D] = []
	window.failing.connect(func(by: Node2D) -> void: warnings.append(by))
	put(main.player, Iso.screen_to_tile(_tile(home, INSIDE)))
	var zombie := await _come(main, home, OUTSIDE)
	zombie.config = zombie.config.duplicate()
	zombie.config.door_patience = 25.0           # one like most of them
	zombie.config.door_damage = 8.0
	check(zombie.try_window(true) or zombie.state_id == &"climb", "goes for it in spite of the boards")
	var took := await wait_for(func() -> bool: return zombie.state_id == &"roam", 45.0)
	check(took > 20.0 and window.is_boarded, "loses patience before they give way: %.1f s" % took)
	check(not zombie.perception.is_sure, "and forgets about him")
	zombie.free()
	window.board_up()
	warnings.clear()
	var both: Array[Zombie] = [await _come(main, home, OUTSIDE), await _come(main, home, OUTSIDE + Vector2(0.6, 0.0))]
	for one in both:
		one.config = one.config.duplicate()
		one.config.door_patience = 25.0
		one.config.door_damage = 8.0
		one.try_window(true)
	took = await wait_for(func() -> bool: return window.is_broken, 40.0)
	check(took > 10.0, "two of them get through in %.1f s" % took)
	check(warnings.size() == 1, "one is warned in time, once")
	took = await wait_for(func() -> bool: return both.any(func(one: Zombie) -> bool: return one.state_id == &"climb" and (one.state as ZombieClimbState).is_in_window()), 4.0)
	check(took >= 0.0 and both.filter(func(one: Zombie) -> bool: return one.state_id == &"climb" and (one.state as ZombieClimbState).is_in_window()).size() == 1, "one after the other")


func test_thrown_back_out() -> void:
	var main := await _start()
	var home := Home.find(main)
	put(main.player, Iso.screen_to_tile(_tile(home, INSIDE)))
	for blow: StringName in [&"receive_shove", &"receive_hit", &"die"]:
		_window(home.building, "n", Vector2i(4, 6))._break()
		var zombie := await _come(main, home, OUTSIDE)
		await wait_for(func() -> bool: return zombie.state_id == &"climb" and (zombie.state as ZombieClimbState)._over > 0.6, 10.0)
		var climb := zombie.state as ZombieClimbState
		check(climb != null, "%s: it lies in the window" % blow)
		var window := climb.window
		var rest_y := climb._rest_y
		if blow == &"receive_shove":
			zombie.receive_shove(Vector2(0, 3), 200.0)
		elif blow == &"receive_hit":
			zombie.receive_hit(5.0, Vector2(0, 2), 0.5, main.player)
		else:
			zombie.receive_hit(10000.0, Vector2(0, 2), 0.5, main.player)
		await seconds(0.1)
		check(window.climber == null, "%s: the window is free again" % blow)
		if blow == &"die":
			continue
		check(zombie.state_id in [&"down", &"stagger"] and not home.is_inside(zombie.global_position), "%s: back outside, %s" % [blow, zombie.state_id])
		check(is_equal_approx(zombie.animator.offset.y, rest_y), "%s: on the ground" % blow)
		zombie.free()


func test_the_shorter_way() -> void:
	var main := await _start()
	var home := Home.find(main)
	put(main.player, Iso.screen_to_tile(_tile(home, Vector2(5.4, 4.4))))
	var front_door := home.get_front_door()
	front_door.health.maximum = 10000.0
	front_door.health.restore(10000.0)
	var zombie := await _come(main, home, Vector2(8.7, 4.5))
	await wait_for(func() -> bool: return zombie.state_id == &"bash", 5.0)
	check(zombie.state_id == &"bash" and (zombie.state as ZombieBashState).door == front_door, "before the door it is the door: %s" % zombie.state_id)
	# Two of them at it leave no room for a third.
	var second := await _come(main, home, Vector2(8.7, 4.7))
	await wait_for(func() -> bool: return second.state_id == &"bash", 5.0)
	var third := await _come(main, home, Vector2(8.8, 4.3))
	var took := await wait_for(func() -> bool: return third.state_id == &"climb", 6.0)
	check(took >= 0.0, "the third looks for a window: %s" % third.state_id)
	for door: Door in home.building.find_children("*", "Door", true, false):
		door.set_open(true)
	third.free()
	second.free()
	zombie.free()
	zombie = await _come(main, home, Vector2(8.7, 4.5))
	var states: Array[StringName] = []
	zombie.state_changed.connect(func(id: StringName) -> void: states.append(id))
	await wait_for(func() -> bool: return main.player.health.current < 100.0, 10.0)
	check(&"climb" not in states and &"bash" not in states and home.is_inside(zombie.global_position), "an open door is better than either: %s" % [states])


func test_what_is_no_way_in() -> void:
	var main := await _start()
	var home := Home.find(main)
	var here := _tile(home, INSIDE)
	put(main.player, Iso.screen_to_tile(here))
	var zombie := await _come(main, home, OUTSIDE)
	zombie.set_physics_process(false)
	var found := WindowWay.find(zombie, here, 20.0)
	check(found != null and found.window == _window(home.building, "n", Vector2i(4, 6)), "the window of the room he is in")
	check(WindowWay.find(zombie, here, 2.0) == null, "not if it is too far")
	check(WindowWay.find(zombie, _tile(home, Vector2(1.5, 1.6)), 20.0) == null, "not into a room behind a closed door, when its own window is round the back")
	check(WindowWay.find(zombie, zombie.global_position, 20.0) == null, "nor to somebody in the street")
	found.window.board_up()
	var boarded := WindowWay.find(zombie, here, 30.0)
	check(boarded == null or boarded.window != found.window or boarded.length > found.length + 5.0, "boards make another way worth it")
	for building: Building in get_tree().get_nodes_in_group(&"buildings"):
		if building.is_closed:
			check(WindowWay.find(zombie, building.to_global(Iso.tile_to_screen(Vector2(building.footprint) * 0.5)), 1000.0) == null, "nobody climbs in to living people")
	zombie.building = home.building
	check(not zombie.try_window(true), "whoever is inside does not climb out")


func test_there_is_a_window_for_most_houses() -> void:
	var main := await _start()
	for building: Building in get_tree().get_nodes_in_group(&"buildings"):
		var windows := building.find_children("*", "WindowPane", true, false)
		if windows.is_empty():
			continue
		var free := 0
		for window: WindowPane in windows:
			var side := window.get_side(window.get_centre() + Vector2(0, 100))
			if window.get_stand(side).is_finite() and window.get_stand(-side).is_finite():
				free += 1
				var ends := [building.contains(window.get_stand(side)), building.contains(window.get_stand(-side))]
				check(ends.count(true) == 1, "%s %s: one side is in, the other out" % [building.name, window.cell])
		if building.name in [&"FamilyHouse", &"ApartmentBlock", &"CornerShop", &"Clinic", &"Warehouse"]:
			check(free >= 1, "%s: %d of %d" % [building.name, free, windows.size()])


func test_he_is_told() -> void:
	var main := await start_story()
	var home := main.sister.home
	var window := home.get_windows()[0]
	put(main.player, Iso.screen_to_tile(_tile(home, INSIDE)))
	main.notices.clear()
	window.board_up()
	while window.is_boarded and main.notices.get_toast().is_empty():
		window.receive_hit(8.0, null)
	check(main.notices.get_toast() == tr("NOTICE_BOARDS_FAILING") and window.is_boarded, "a warning in time: " + main.notices.get_toast())
	var zombie := main.spawn_zombie(Iso.tile_to_screen(Vector2(30.0, 20.5)), load(WALKER))
	window.entered.emit(zombie)
	check(main.notices.get_toast() == tr("NOTICE_IN_THE_WINDOW"), "and when it is too late")
	put(main.player, Vector2(20.0, 20.5))
	main.notices.clear()
	window.entered.emit(zombie)
	check(main.notices.get_toast().is_empty(), "far away nobody hears it")


func test_boards_of_an_old_game() -> void:
	var main := await _start()
	var window := Home.find(main).get_windows()[0]
	window.load_state({broken = false, boards = 90.0})
	check(window.is_boarded and not window.can_be_boarded(), "whole ones are whole")
	var blows := 0
	while window.is_boarded:
		window.receive_hit(8.0, null)
		blows += 1
	check(blows > 22 and blows < 40, "%d blows of a zombie" % blows)


## A noise in the street does not put it back before the window in the middle of the room.
func test_a_noise_does_not_call_it_back() -> void:
	var main := await _start()
	var home := Home.find(main)
	put(main.player, Iso.screen_to_tile(_tile(home, INSIDE)))
	_window(home.building, "n", Vector2i(4, 6))._break()
	var zombie := await _come(main, home, OUTSIDE)
	await wait_for(func() -> bool: return zombie.state_id == &"climb" and (zombie.state as ZombieClimbState)._over > 0.6, 10.0)
	var at := zombie.global_position
	zombie.perception.sees_target = false
	zombie._on_noise_made(at + Iso.to_screen(Vector2(0, 9)), 60.0, null)
	check(zombie.state_id == &"climb" and zombie.global_position == at, "it goes on climbing: %s" % zombie.state_id)


## Who is struck down across the sill falls back out, and can be searched there.
func test_who_falls_in_the_window_lies_before_it() -> void:
	var main := await _start()
	var home := Home.find(main)
	put(main.player, Iso.screen_to_tile(_tile(home, INSIDE)))
	_window(home.building, "n", Vector2i(4, 6))._break()
	var zombie := await _come(main, home, OUTSIDE)
	await wait_for(func() -> bool: return zombie.state_id == &"climb" and (zombie.state as ZombieClimbState)._over > 0.45, 10.0)
	var outside := (zombie.state as ZombieClimbState).outside
	var fallen: Array[Corpse] = []
	zombie.died.connect(func(corpse: Corpse) -> void: fallen.append(corpse))
	zombie.receive_hit(10000.0, Vector2(0, 2), 0.5, main.player)
	check(fallen.size() == 1 and Iso.distance(fallen[0].global_position, outside) < 0.01, "before the window, not in the wall: %.2f m" % Iso.distance(fallen[0].global_position, outside))
