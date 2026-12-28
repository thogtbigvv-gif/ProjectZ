extends TestSuite


func _awareness_after(zombie: Zombie, duration: float) -> float:
	await seconds(duration)
	return zombie.perception.awareness


func test_sees_what_is_in_front() -> void:
	add_player(Iso.to_screen(Vector2(5, 0)))
	var zombie := add_zombie(Vector2.ZERO, Vector2.RIGHT)
	var took := await wait_for(func() -> bool: return zombie.state_id == &"chase", 3.0)
	check(took > 0.1 and took < 1.6, "notices after a moment, took %.2f s" % took)


func test_far_targets_take_longer_to_notice() -> void:
	var player := add_player(Iso.to_screen(Vector2(2.5, 0)))
	var zombie := add_zombie(Vector2.ZERO, Vector2.RIGHT)
	var near := await wait_for(func() -> bool: return zombie.state_id == &"chase", 3.0)
	zombie.queue_free()
	player.global_position = Iso.to_screen(Vector2(11, 0))
	var other := add_zombie(Vector2.ZERO, Vector2.RIGHT)
	var far := await wait_for(func() -> bool: return other.state_id == &"chase", 4.0)
	check(near >= 0.0 and far > near + 0.5, "near %.2f s, far %.2f s" % [near, far])


func test_does_not_see_behind_or_beyond_range() -> void:
	var player := add_player(Iso.to_screen(Vector2(-5, 0)))
	var zombie := add_zombie(Vector2.ZERO, Vector2.RIGHT)
	check(not zombie.perception.can_see(player.global_position, Vector2.RIGHT), "sees behind itself")
	check(zombie.perception.can_see(player.global_position, Vector2.LEFT), "does not see in front")
	check(not zombie.perception.can_see(Iso.to_screen(Vector2(12.5, 0)), Vector2.RIGHT), "sees beyond its range")
	check(zombie.perception.can_see(Iso.to_screen(Vector2(-1.5, 0)), Vector2.RIGHT), "misses someone at arm's length behind it")


func test_view_range_is_the_same_up_and_sideways() -> void:
	var zombie := add_zombie(Vector2.ZERO, Vector2.RIGHT)
	await get_tree().physics_frame
	for angle in range(0, 360, 30):
		var direction := Vector2.from_angle(deg_to_rad(angle))
		check(zombie.perception.can_see(Iso.to_screen(direction * 11.8), direction), "11.8 m at %d deg" % angle)
		check(not zombie.perception.can_see(Iso.to_screen(direction * 12.2), direction), "12.2 m at %d deg" % angle)


func test_walls_block_sight() -> void:
	add_player(Iso.to_screen(Vector2(5, 0)))
	add_wall(Iso.ground_box(Vector2(0.3, 6), Vector2.ZERO) * Transform2D(0, -Iso.to_screen(Vector2(2.5, 0))))
	var zombie := add_zombie(Vector2.ZERO, Vector2.RIGHT)
	check(await _awareness_after(zombie, 2.0) < 0.01 or zombie.state_id != &"chase", "saw through a wall")


func test_hears_running_but_not_distant_walking() -> void:
	var player := add_player(Iso.to_screen(Vector2(-8, 0)))
	var zombie := add_zombie(Vector2.ZERO, Vector2.RIGHT)
	await seconds(0.1)
	key(KEY_W, true)
	await seconds(0.8)
	check(zombie.state_id in [&"idle", &"roam"], "heard walking from 8 m: %s" % zombie.state_id)
	key(KEY_SHIFT, true)
	var took := await wait_for(func() -> bool: return zombie.state_id in [&"search", &"chase"], 1.5)
	check(took >= 0.0, "did not hear running from 8 m")
	check(player.is_running, "player is running")


func test_walls_muffle_sound() -> void:
	var zombie := add_zombie(Vector2.ZERO, Vector2.RIGHT)
	await get_tree().physics_frame
	var source := Iso.to_screen(Vector2(-8, 0))
	check(zombie.perception.hear(source, 10.0), "10 m noise at 8 m in the open")
	add_wall(Iso.ground_box(Vector2(0.3, 6)) * Transform2D(0, -Iso.to_screen(Vector2(-3, 0))))
	await get_tree().physics_frame
	await get_tree().physics_frame
	check(not zombie.perception.hear(source, 10.0), "the same noise behind a wall")
	check(zombie.perception.hear(Iso.to_screen(Vector2(-5, 0)), 10.0), "a closer noise behind the wall")


func test_chases_attacks_and_kills() -> void:
	var player := add_player(Iso.to_screen(Vector2(4, 0)))
	var zombie := add_zombie(Vector2.ZERO, Vector2.RIGHT)
	var seen := {}
	zombie.state_changed.connect(func(id: StringName) -> void: seen[id] = true)
	var took := await wait_for(func() -> bool: return player.health.current < 100.0, 8.0)
	check(took > 0.0, "never landed a hit")
	check(seen.has(&"chase") and seen.has(&"attack"), "states seen: %s" % [seen.keys()])
	check_near(player.health.current, 100.0 - zombie.config.attack_damage, 0.01, "one hit, one portion of damage")
	took = await wait_for(func() -> bool: return not player.is_alive(), 30.0)
	check(took > 0.0, "standing still should be fatal")
	check(player.animator.action == &"death", "death animation")
	await seconds(1.0)
	check(zombie.state_id not in [&"chase", &"attack"], "keeps attacking a dead player: %s" % zombie.state_id)


func test_walking_away_escapes_a_lunge() -> void:
	var player := add_player(Iso.to_screen(Vector2(1.4, 0)))
	var zombie := add_zombie(Vector2.ZERO, Vector2.RIGHT)
	key(KEY_D, true)
	await seconds(6.0)
	check(zombie.state_id == &"chase", "is chasing (%s)" % zombie.state_id)
	check(player.health.current == 100.0, "a walker cannot catch someone walking away")


func test_loses_track_searches_then_goes_home() -> void:
	var player := add_player(Iso.to_screen(Vector2(4, 0)))
	var zombie := add_zombie(Vector2.ZERO, Vector2.RIGHT)
	await wait_for(func() -> bool: return zombie.state_id == &"chase", 3.0)
	player.global_position = Iso.to_screen(Vector2(16, 0))
	var took := await wait_for(func() -> bool: return zombie.state_id == &"search", 5.0)
	check(took > 0.0, "should search after losing sight")
	player.global_position = Iso.to_screen(Vector2(90, 0))
	took = await wait_for(func() -> bool: return zombie.state_id == &"roam", 40.0)
	check(took > 0.0, "should give up and roam")
	check(not zombie.perception.has_lead, "forgets the lead")
	took = await wait_for(func() -> bool: return zombie.state_id == &"idle", 40.0)
	check(took > 0.0 and Iso.distance(zombie.global_position, zombie.home) <= zombie.config.roam_radius + 0.5, "drifts back to its area")


func test_facing_matches_heading_while_chasing() -> void:
	var player := add_player()
	for facing in Facing.COUNT:
		player.global_position = Iso.to_screen(Facing.to_ground(facing) * 6.0)
		var zombie := add_zombie(Vector2.ZERO, Facing.to_ground(facing))
		await wait_for(func() -> bool: return zombie.state_id == &"chase", 3.0)
		await seconds(0.8)
		check(zombie.facing == facing and zombie.animator.animation == StringName("chase_" + Facing.SUFFIXES[facing]),
				"heading %s shows %s" % [Facing.SUFFIXES[facing], zombie.animator.animation])
		zombie.free()


func test_crowds_spread_out() -> void:
	add_player(Iso.to_screen(Vector2(7, 0)))
	var zombies: Array[Zombie] = []
	for i in 6:
		zombies.append(add_zombie(Vector2(i * 0.5, 0), Vector2.RIGHT))
	await seconds(4.0)
	var closest := INF
	for a in zombies.size():
		for b in range(a + 1, zombies.size()):
			closest = minf(closest, Iso.distance(zombies[a].global_position, zombies[b].global_position))
	check(closest > 0.12, "two zombies stand inside each other (%.2f m)" % closest)


# --- on the real map -------------------------------------------------------------------

func test_paths_through_an_open_doorway() -> void:
	var main := await start_game()
	await remove_zombies(main)
	put(main.player, Vector2(7.0, 2.0 + 4.0))        # stairwell of the apartment block
	var front := _door_near(main, Vector2(9.5, 10))
	check(front != null and front.set_open(true), "front door opens")
	put(main.player, Vector2(9.6, 8.0))
	var zombie := main.spawn_zombie(Iso.tile_to_screen(Vector2(5.0, 12.5)), load("res://entities/zombie/walker.tres") as ZombieConfig)
	await seconds(0.3)
	zombie.perception.set_lead(main.player.global_position)
	zombie.change_state(&"search")
	var inside := func() -> bool: return Rect2(3, 4, 14, 6).has_point(Iso.screen_to_tile(zombie.global_position))
	var took := await wait_for(inside, 25.0)
	check(took > 0.0, "never got through the doorway, stands at %s" % Iso.screen_to_tile(zombie.global_position))
	took = await wait_for(func() -> bool: return main.player.health.current < 100.0, 20.0)
	check(took > 0.0, "never reached the player inside")


func test_closed_door_keeps_them_out_and_unaware() -> void:
	var main := await start_game()
	await remove_zombies(main)
	put(main.player, Vector2(9.6, 8.4))
	var zombie := main.spawn_zombie(Iso.tile_to_screen(Vector2(9.6, 11.4)), load("res://entities/zombie/walker.tres") as ZombieConfig)
	await get_tree().physics_frame
	zombie.face(Iso.direction(zombie.global_position, main.player.global_position))
	check(not zombie.perception.can_see(main.player.global_position, zombie.look), "sees through a closed door")
	zombie.perception.set_lead(main.player.global_position)
	zombie.change_state(&"search")
	await seconds(12.0)
	check(Iso.screen_to_tile(zombie.global_position).y > 10.0, "walked through a closed door")
	check(main.player.health.current == 100.0, "hurt the player through a door")


func test_no_goal_is_picked_from_an_empty_navigation_map() -> void:
	var zombie := add_zombie(Vector2(900, 400), Vector2.RIGHT)
	await get_tree().physics_frame
	check(PathFollower.nearest_walkable(zombie, Vector2(910, 400)) == Vector2(910, 400), "sent towards the world origin")


func test_can_reach_every_part_of_the_map() -> void:
	var main := await start_game()
	var map := main.player.get_world_2d().navigation_map
	var from := Iso.tile_to_screen(Vector2(20, 20.6))
	var goals := {
		"courtyard": Vector2(10, 13), "stairwell": Vector2(9.6, 8.6), "caretaker's room": Vector2(10.1, 5.4), "left bathroom": Vector2(8.6, 9.6), "right bathroom": Vector2(14.4, 7.6), "left flat": Vector2(5, 8.4), "left kitchen": Vector2(4.4, 6.2), "right flat": Vector2(14, 8.4),
		"right bedroom": Vector2(12.6, 6.0), "right kitchen": Vector2(15.5, 6.2), "shop floor": Vector2(30.5, 14.2), "shop store": Vector2(29.6, 11.2), "shop office": Vector2(32.2, 11.4),
		"behind the block": Vector2(9, 2), "yard one": Vector2(9, 30), "yard two": Vector2(18, 31), "yard three": Vector2(32, 32), "north-east": Vector2(38.4, 3), "garage": Vector2(31.0, 4.6), "locked garage": Vector2(35.4, 4.6)}
	for place: String in goals:
		var goal := Iso.tile_to_screen(goals[place])
		var path := NavigationServer2D.map_get_path(map, from, goal, true)
		var gap := INF if path.is_empty() else Iso.distance(path[path.size() - 1], goal)
		check(gap < 0.8, "%s is unreachable (%.1f m short)" % [place, gap])


func _door_near(main: Main, tile: Vector2) -> Door:
	var best: Door = null
	var best_distance := 1.5
	for node in main.find_children("*", "Node2D", true, false):
		if node is Door:
			var distance := Iso.distance((node as Door).get_node(^"Interactable").global_position, Iso.tile_to_screen(tile))
			if distance < best_distance:
				best_distance = distance
				best = node
	return best


## The next decision may come at any moment after the blow.
func test_an_attacked_zombie_does_not_lose_the_attacker_at_once() -> void:
	var player := add_player()
	for i in 12:
		var zombie := add_zombie(Iso.to_screen(Vector2(3.0, 0)), Vector2.RIGHT)      # looks away
		await seconds(i / 60.0)
		zombie.perception.alert(player.global_position)
		zombie.change_state(&"chase")
		await seconds(0.3)
		check(zombie.state_id == &"chase", "after %d frames it is in %s" % [i, zombie.state_id])
		zombie.free()
