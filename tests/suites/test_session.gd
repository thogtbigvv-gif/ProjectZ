extends TestSuite
## The game as a whole: doors, buildings, HUD, pause, death and restart.


func test_starts_playable() -> void:
	var main := await start_game()
	check(main.player.is_alive(), "player is alive")
	check(get_tree().get_node_count_in_group(&"zombies") >= 1, "at least one zombie is present")
	for point in main.district.get_spawn_points():
		check(Iso.distance(point.position, main.player.position) > 10.0, "zombie spawns too close to the start")
		check(Iso.distance(point.position, PathFollower.nearest_walkable(main.player, point.position)) < 0.05, "%s stands inside something" % point.entity_id)
	key(KEY_D, true)
	await seconds(0.5)
	key(KEY_D, false)
	check(main.player.global_position != main.district.player_start.position, "player can move from the start position")
	check(main.camera.target == main.player, "camera follows the player")


func test_door_opens_and_closes_with_the_keyboard() -> void:
	var main := await start_game()
	await remove_zombies(main)
	put(main.player, Vector2(9.5, 10.8))
	await seconds(0.3)
	var prompt := main.hud.get_node(^"%Prompt") as Control
	check(prompt.visible, "prompt shows near a door")
	key(KEY_W, true)                         # try the closed door first (tile -y is up-right)
	key(KEY_D, true)
	await seconds(1.0)
	check(Iso.screen_to_tile(main.player.global_position).y > 10.0, "closed door is solid")
	key(KEY_W, false)
	key(KEY_D, false)
	put(main.player, Vector2(9.5, 10.8))
	await seconds(0.2)
	await tap_key(KEY_E)
	await seconds(0.4)
	var door := main.player.interactor.focus.get_parent() as Door
	check(door.is_open, "E opens it")
	key(KEY_W, true)
	key(KEY_D, true)
	await seconds(1.2)
	key(KEY_W, false)
	key(KEY_D, false)
	check(Iso.screen_to_tile(main.player.global_position).y < 9.8, "player walks in, now at %s" % Iso.screen_to_tile(main.player.global_position))
	put(main.player, Vector2(9.5, 9.0))      # facing in, the flat door is the one in front
	await seconds(0.3)
	check(main.player.interactor.focus.get_parent() != door, "focus follows the way the player faces")
	key(KEY_S, true)                         # turn around to the front door
	key(KEY_A, true)
	await seconds(0.1)
	key(KEY_S, false)
	key(KEY_A, false)
	await seconds(0.3)
	check(main.player.interactor.focus.get_parent() == door, "turning round picks the front door")
	await tap_key(KEY_E)
	await seconds(0.6)
	check(not door.is_open, "E closes it from the inside")


func test_door_cannot_close_on_somebody() -> void:
	var main := await start_game()
	await remove_zombies(main)
	put(main.player, Vector2(9.5, 10.8))
	await seconds(0.2)
	await tap_key(KEY_E)
	await seconds(0.4)
	var door := main.player.interactor.focus.get_parent() as Door
	put(main.player, Vector2(9.5, 10.0))
	await seconds(0.2)
	check(door.is_blocked() and not door.set_open(false), "door closed on the player")
	check(door.is_open, "door stays open")


func test_building_opens_up_for_the_player() -> void:
	var main := await start_game()
	var block := main.district.get_node(^"Sorted/ApartmentBlock") as Building
	var cases := {
		Vector2(9.5, 13): Building.View.OUTSIDE, Vector2(9.5, 9.0): Building.View.INSIDE, Vector2(3.4, 4.4): Building.View.INSIDE,
		Vector2(9.0, 3.4): Building.View.BEHIND, Vector2(2.4, 6.0): Building.View.BEHIND, Vector2(17.6, 7): Building.View.OUTSIDE, Vector2(30, 2): Building.View.OUTSIDE}
	for tile: Vector2 in cases:
		put(main.player, tile)
		await seconds(0.45)
		check(block.view == cases[tile], "at %s the view is %d, expected %d" % [tile, block.view, cases[tile]])
		var open: bool = cases[tile] != Building.View.OUTSIDE
		check((block.get_node(^"Upper") as CanvasItem).visible != open, "upper storeys at %s" % tile)
		check((block.get_node(^"FrontWalls") as CanvasItem).visible != open, "front walls at %s" % tile)


func test_interior_walls_collide_while_hidden() -> void:
	var main := await start_game()
	await remove_zombies(main)
	put(main.player, Vector2(12.5, 8.6))     # right flat; kitchen wall is up-right of here
	await seconds(0.3)
	key(KEY_W, true)
	key(KEY_D, true)
	await seconds(2.5)
	check(Iso.screen_to_tile(main.player.global_position).y > 7.0, "walked through an interior wall")


func test_pause_freezes_the_world() -> void:
	var main := await start_game()
	await tap_key(KEY_ESCAPE)
	check(get_tree().paused and main.menu.visible and not main.hud.visible, "Esc pauses")
	main.speech.say(main.player, "…")
	check(not main.speech.visible, "nobody talks across the menu")
	var before := main.player.global_position
	key(KEY_D, true)
	await seconds(0.5)
	check(main.player.global_position == before, "player moved while paused")
	key(KEY_D, false)
	await tap_key(KEY_ESCAPE)
	check(not get_tree().paused and not main.menu.visible and main.hud.visible and main.speech.visible, "Esc resumes")


func test_health_bar_and_death_message() -> void:
	var main := await start_game()
	await remove_zombies(main)
	main.player.receive_hit(40.0, null)
	check_near(main.player.health.current, 60.0, 0.01, "damage applied")
	check(not main.player.receive_hit(40.0, null), "brief invulnerability after a hit")
	await seconds(1.0)
	main.player.receive_hit(500.0, null)
	check(not main.player.is_alive(), "dead")
	key(KEY_D, true)
	var before := main.player.global_position
	await seconds(0.5)
	key(KEY_D, false)
	check(main.player.global_position == before, "the dead do not walk")
	await seconds(1.5)
	check(main.menu.visible, "death message is shown")
	check(main.player.animator.action == &"death" and main.player.animator.frame == main.player.animator.get_length(&"death") - 1, "death animation holds its last frame")


func test_debug_overlay_toggles() -> void:
	var main := await start_game()
	check(not main.debug.visible, "hidden by default")
	await tap_key(KEY_F3)
	check(main.debug.visible, "F3 shows it")
	await seconds(0.2)
	await tap_key(KEY_F3)
	check(not main.debug.visible, "F3 hides it")
