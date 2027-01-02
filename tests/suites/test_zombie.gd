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
	# A blind one: now and then it turns its head by chance, and whoever it sees it need not hear.
	var blind := zombie.config.duplicate() as ZombieConfig
	blind.vision_range = 0.0
	zombie.perception = ZombiePerception.new(zombie, blind)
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


# --- individuals -------------------------------------------------------------------------

func test_every_zombie_is_an_individual() -> void:
	var walker := ZombieConfig.find(&"walker")
	var player := PlayerConfig.new()
	var speeds: Array[float] = []
	var health := 0.0
	var wanderers := 0
	const COUNT := 400
	for i in COUNT:
		var one := walker.individual(hash(i))
		speeds.append(one.chase_speed)
		health += one.max_health / COUNT
		wanderers += int(one.wanderlust > 0.0)
		check(one.id == walker.id and one.frames == walker.frames, "still a walker")
	speeds.sort()
	check(speeds[0] < 1.22 and speeds[-1] > 1.48, "slow and fast ones: %.2f to %.2f m/s" % [speeds[0], speeds[-1]])
	check(speeds[-1] < player.walk_speed, "but nobody catches a survivor who walks away: %.2f" % speeds[-1])
	check_near(speeds[COUNT / 2], walker.chase_speed, 0.05, "the usual one is a walker as before")
	check_near(health, walker.max_health, 3.0, "average health")
	check_near(wanderers / float(COUNT), walker.wanderers, 0.08, "share of wanderers")
	check(walker.chase_speed == ZombieConfig.new().chase_speed, "the type itself is untouched")


func test_the_same_zombie_stays_the_same() -> void:
	var first := await start_game()
	var before := {}
	for zombie: Zombie in get_tree().get_nodes_in_group(&"zombies"):
		before[zombie.entity_id] = [zombie.config.chase_speed, zombie.config.vision_range, zombie.config.max_health, zombie.animator.self_modulate]
	first.start_session(SandboxSettings.active)
	for zombie: Zombie in get_tree().get_nodes_in_group(&"zombies"):
		check(before[zombie.entity_id] == [zombie.config.chase_speed, zombie.config.vision_range, zombie.config.max_health, zombie.animator.self_modulate], "%s in the same world" % zombie.entity_id)
	var other := SandboxSettings.new()
	other.world_seed = SandboxSettings.active.world_seed + 1
	first.start_session(other)
	var same := 0
	for zombie: Zombie in get_tree().get_nodes_in_group(&"zombies"):
		same += int(before[zombie.entity_id][0] == zombie.config.chase_speed)
	check(same == 0, "another world has other zombies, %d are the same" % same)


# --- searching ---------------------------------------------------------------------------

## Where it has been until it gives up, in ground metres.
func _search_trail(zombie: Zombie, timeout := 40.0) -> Array[Vector2]:
	var trail: Array[Vector2] = []
	for _i in int(timeout * 4.0):
		if zombie.state_id != &"search":
			break
		trail.append(Iso.to_ground(zombie.global_position))
		await seconds(0.25)
	return trail


func test_follows_the_way_its_prey_went() -> void:
	var player := add_player(Iso.to_screen(Vector2(5, 0)))
	var zombie := add_zombie(Vector2.ZERO, Vector2.RIGHT)
	await wait_for(func() -> bool: return zombie.state_id == &"chase", 3.0)
	key(KEY_S, true)
	key(KEY_A, true)
	await seconds(0.6)
	var heading := player.ground_velocity.normalized()
	key(KEY_S, false)
	key(KEY_A, false)
	player.global_position = Iso.to_screen(Vector2(200, 0))
	await wait_for(func() -> bool: return zombie.state_id == &"search", 5.0)
	# The pursuit memory still knew where it really was for a moment. Give it an honest clue instead.
	zombie.perception.set_lead(Iso.to_screen(Vector2(8, 0)), heading)
	zombie.state.enter()
	var trail := await _search_trail(zombie)
	var furthest := 0.0
	for point in trail:
		furthest = maxf(furthest, (point - Vector2(8, 0)).dot(heading))
	check(furthest > 4.5, "went on %.1f m in the direction" % furthest)
	check(zombie.state_id == &"roam", "and gave up in the end")


func test_searches_in_wider_and_wider_circles() -> void:
	add_player(Iso.to_screen(Vector2(200, 0)))
	var zombie := add_zombie(Vector2.ZERO, Vector2.RIGHT)
	await seconds(0.1)
	var old_home := zombie.home
	zombie.config = zombie.config.duplicate() as ZombieConfig
	zombie.config.search_time = 40.0
	zombie.perception.set_lead(Iso.to_screen(Vector2(9, 0)))
	zombie.change_state(&"search")
	var trail := await _search_trail(zombie, 70.0)
	var early := 0.0
	var late := 0.0
	for i in trail.size():
		var distance := trail[i].distance_to(Vector2(9, 0))
		if i > 60 and i < 100:
			early = maxf(early, distance)
		elif i >= 130:
			late = maxf(late, distance)
	check(early < 4.5 and late > early, "within %.1f m at first, %.1f m later" % [early, late])
	check(Iso.distance(zombie.home, old_home) > 1.0, "and keeps to this area from now on: %.1f m" % Iso.distance(zombie.home, old_home))


func test_looks_around_while_searching_and_standing() -> void:
	add_player(Iso.to_screen(Vector2(20, 0)))
	var zombie := add_zombie(Vector2.ZERO, Vector2.RIGHT)
	await seconds(0.1)
	zombie.config = zombie.config.duplicate() as ZombieConfig
	zombie.config.idle_time_min = 20.0
	zombie.config.idle_time_max = 20.0
	zombie.change_state(&"idle")
	var looks := {}
	for _i in 60:
		await seconds(0.25)
		looks[zombie.facing] = true
	check(zombie.state_id == &"idle" and looks.size() >= 2, "turns its head while standing: %s" % [looks.keys()])
	zombie.face(Vector2.RIGHT)
	zombie.perception.set_lead(zombie.global_position)
	zombie.change_state(&"search")
	looks.clear()
	for _i in 16:
		await seconds(0.1)
		looks[zombie.facing] = true
	check(looks.size() >= 3, "looks left and right on arrival: %s" % [looks.keys()])


func test_noises_are_located_roughly() -> void:
	var zombie := add_zombie(Vector2.ZERO, Vector2.RIGHT)
	await get_tree().physics_frame
	for distance: float in [2.0, 10.0]:
		var source := Iso.to_screen(Vector2(distance, 0))
		var worst := 0.0
		for _i in 60:
			check(zombie.perception.hear(source, 20.0), "heard")
			worst = maxf(worst, Iso.distance(zombie.perception.lead, source))
		check(worst > distance * 0.08 and worst <= distance * zombie.config.hearing_error + 0.01, "%.0f m away it is off by up to %.2f m" % [distance, worst])


# --- together ------------------------------------------------------------------------------

## A faint sound makes it stop and listen: another one, and it comes. If there is none, it often lets it be.
func test_a_faint_sound_is_not_a_lead_yet() -> void:
	var source := Iso.to_screen(Vector2(8, 0))
	var came := 0
	const TIMES := 40
	for i in TIMES:
		var zombie := add_zombie(Vector2.ZERO, Vector2.LEFT)
		zombie.rng.seed = i
		zombie._on_noise_made(source, 10.0, null)
		check(zombie.state_id == &"listen" and not zombie.is_unaware(), "stops: %s" % zombie.state_id)
		if i == 0:
			zombie.config.think_interval_far = zombie.config.think_interval
			await seconds(0.8)
			check(zombie.state_id == &"listen" and zombie.look.dot(Vector2.RIGHT) > 0.8, "and turns its head that way: %s, %s after %.2f s" % [zombie.state_id, zombie.look, zombie.state.time])
		zombie.state.time = 5.0
		zombie.state.think(0.1)
		came += int(zombie.state_id == &"search")
		check(zombie.state_id in [&"search", &"idle"] and zombie.perception.has_lead == (zombie.state_id == &"search"), "goes there, or forgets it")
		zombie.free()
	check(came > TIMES * 0.2 and came < TIMES * 0.75, "%d of %d went to see" % [came, TIMES])
	for case: Array in [[Vector2(3, 0), 10.0, "near by"], [Vector2(12, 0), 18.0, "so loud that nobody can mistake it"]]:
		var zombie := add_zombie(Vector2.ZERO, Vector2.LEFT)
		zombie._on_noise_made(Iso.to_screen(case[0]), case[1], null)
		check(zombie.state_id == &"search", "at once: %s" % case[2])
		zombie.free()
	var zombie := add_zombie(Vector2.ZERO, Vector2.LEFT)
	zombie._on_noise_made(source, 10.0, null)
	zombie.state.time = 0.5
	zombie._on_noise_made(source, 10.0, null)
	check(zombie.state_id == &"search", "heard twice")
	zombie.free()


func test_a_growl_calls_the_neighbours() -> void:
	var player := add_player(Iso.to_screen(Vector2(5, 0)))
	var first := add_zombie(Vector2.ZERO, Vector2.RIGHT)
	var near := add_zombie(Iso.to_screen(Vector2(-4, 0)), Vector2.LEFT)
	var far := add_zombie(Iso.to_screen(Vector2(-8, 0)), Vector2.LEFT)
	for zombie: Zombie in [near, far]:
		zombie.config = zombie.config.duplicate() as ZombieConfig
		zombie.config.idle_time_min = 60.0
		zombie.config.idle_time_max = 60.0
		zombie.change_state(&"idle")
	await wait_for(func() -> bool: return first.state_id == &"chase", 3.0)
	check(near.state_id == &"search", "4 m behind: %s" % near.state_id)
	check(Iso.distance(near.perception.lead, player.global_position) < 0.5 and not near.perception.is_sure, "goes there without being sure")
	check(far.state_id == &"idle", "a call is not passed on: %s" % far.state_id)


func test_walls_keep_a_growl_in() -> void:
	add_player(Iso.to_screen(Vector2(4, 0)))
	var first := add_zombie(Vector2.ZERO, Vector2.RIGHT)
	var behind := add_zombie(Iso.to_screen(Vector2(-4.5, 0)), Vector2.LEFT)
	add_wall(Iso.ground_box(Vector2(0.3, 6)) * Transform2D(0, -Iso.to_screen(Vector2(-2, 0))))
	await wait_for(func() -> bool: return first.state_id == &"chase", 3.0)
	check(behind.state_id in [&"idle", &"roam"], "behind a wall: %s" % behind.state_id)


## Those who wander or follow each other spread over the district; the others stay.
func test_wanderers_leave_their_area() -> void:
	var main := await start_game()
	await remove_zombies(main)
	put(main.player, Vector2(38.5, 38.5))
	var start := Iso.tile_to_screen(Vector2(20, 20.6))
	var moved := {}
	for wanderlust: float in [0.0, 0.8]:
		var zombie := main.spawn_zombie(start, ZombieConfig.find(&"walker"))
		zombie.config.sociability = 0.0
		zombie.config.wanderlust = wanderlust
		zombie.config.idle_time_min = 0.1
		zombie.config.idle_time_max = 0.2
		zombie.config.roam_speed = 4.0
		var furthest := 0.0
		for _i in 90:
			await seconds(1.0)
			furthest = maxf(furthest, Iso.distance(zombie.home, start))
		moved[wanderlust] = furthest
		zombie.free()
	check(moved[0.0] < 0.1 and moved[0.8] > 6.0, "homes moved by %s m" % moved)


func test_followers_go_where_others_go() -> void:
	var leader := add_zombie(Vector2.ZERO, Vector2.RIGHT)
	var follower := add_zombie(Iso.to_screen(Vector2(-3, 0)), Vector2.RIGHT)
	await seconds(0.1)
	leader.change_state(&"roam")
	leader.walk_to(Iso.to_screen(Vector2(14, 0)), leader.config.roam_speed)
	follower.config = follower.config.duplicate() as ZombieConfig
	follower.config.sociability = 1.0
	follower.change_state(&"roam")
	check(Iso.distance(follower.path.destination, leader.path.destination) <= 1.6, "same way: %.1f m apart" % Iso.distance(follower.path.destination, leader.path.destination))
	for i in ZombieRoamState.GROUP_SIZE:
		add_zombie(Iso.to_screen(Vector2(-3, 0.5 + i * 0.5)), Vector2.RIGHT)
	follower.home = follower.global_position
	follower.change_state(&"roam")
	check(Iso.distance(follower.path.destination, leader.path.destination) > 6.0, "a full group takes nobody else")


## Out of sight they move in bigger steps. They must still get where they are going.
func test_far_away_they_walk_as_fast() -> void:
	var player := add_player(Iso.to_screen(Vector2(300, 0)))
	var zombie := add_zombie(Vector2.ZERO, Vector2.RIGHT)
	await seconds(1.0)
	var steps := {}
	zombie.perception.set_lead(Iso.to_screen(Vector2(60, 0)))
	zombie.change_state(&"search")
	await seconds(1.0)
	var from := zombie.global_position
	for _i in 240:
		await get_tree().physics_frame
		steps[zombie.global_position] = true
	check_near(Iso.distance(from, zombie.global_position) / 4.0, zombie.config.search_speed, 0.05, "speed")
	check(steps.size() < 240 / Zombie.FAR_STEP + 5, "%d steps in 240 frames" % steps.size())
	player.global_position = zombie.global_position + Iso.to_screen(Vector2(0, 15))
	await seconds(0.6)
	steps.clear()
	for _i in 60:
		await get_tree().physics_frame
		steps[zombie.global_position] = true
	check(steps.size() > 50, "smooth again when somebody is near: %d" % steps.size())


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


## Before it is sure, it turns its head and groans. Its senses do not change by that.
func test_one_sees_that_it_is_wondering() -> void:
	add_player(Iso.to_screen(Vector2(6.0, 6.0)))
	var zombie := add_zombie(Vector2.ZERO, Vector2.RIGHT)
	zombie.config = zombie.config.duplicate()
	zombie.perception = ZombiePerception.new(zombie, zombie.config)
	zombie.config.notice_time_near = 3.0
	zombie.config.notice_time_far = 3.0
	var groans: Array[StringName] = []
	var listen := func(event: SoundEvent, _at: Vector2) -> void: groans.append(event.id)
	Sounds.listener = zombie
	Sounds.played.connect(listen)
	check(not zombie.is_curious(), "nothing yet")
	await wait_for(func() -> bool: return zombie.is_curious(), 2.0)
	await seconds(0.1)
	check(zombie.state_id != &"chase" and zombie.animator.facing == Facing.SE, "looks across: %s" % Facing.SUFFIXES[zombie.animator.facing])
	check(zombie.facing == Facing.E and zombie.look.is_equal_approx(Vector2.RIGHT), "but sees as before")
	check(zombie.config.groan_sound in groans, "groans: %s" % [groans])
	Sounds.played.disconnect(listen)
	var is_sure := func() -> bool:
		zombie.face(Vector2.RIGHT)           # an idle one may look elsewhere before it has made up its mind
		return zombie.state_id == &"chase"
	await wait_for(is_sure, 4.0)
	check(zombie.state_id == &"chase" and not zombie.is_curious(), "then it is sure")


## Whoever it has before its eyes when the time is up is not forgotten in that moment.
func test_it_does_not_forget_whom_it_sees() -> void:
	var player := add_player(Iso.to_screen(Vector2(8, 0)))
	for id: StringName in [&"listen", &"search"]:
		for i in 12:
			var zombie := add_zombie(Vector2.ZERO, Vector2.RIGHT)
			zombie.rng.seed = i
			zombie.perception.set_lead(Iso.to_screen(Vector2(0.1, 0)))
			zombie.change_state(id)
			zombie.halt()
			zombie.state.time = 100.0
			zombie.perception.think(0.05, player, Vector2.RIGHT)
			check(zombie.perception.sees_target and zombie.perception.awareness < 1.0, "%s: it is just making him out" % id)
			zombie.state.think(0.05)
			check(zombie.perception.has_lead and zombie.state_id == id, "%s: it goes on looking: %s" % [id, zombie.state_id])
			zombie.free()
