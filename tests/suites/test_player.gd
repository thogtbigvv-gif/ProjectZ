extends TestSuite

const KEYS := {
	Facing.E: [KEY_D], Facing.SE: [KEY_D, KEY_S], Facing.S: [KEY_S], Facing.SW: [KEY_S, KEY_A],
	Facing.W: [KEY_A], Facing.NW: [KEY_A, KEY_W], Facing.N: [KEY_W], Facing.NE: [KEY_W, KEY_D]}


func _hold(codes: Array, down: bool) -> void:
	for code: Key in codes:
		key(code, down)


func test_walks_in_all_eight_directions() -> void:
	var player := add_player()
	await seconds(0.1)
	for facing: int in KEYS:
		player.global_position = Vector2.ZERO
		_hold(KEYS[facing], true)
		await seconds(0.5)
		var from := player.global_position
		await seconds(0.5)
		var ground := Iso.to_ground(player.global_position - from)
		var label: String = Facing.SUFFIXES[facing]
		check_near(ground.length() / 0.5, player.config.walk_speed, 0.05, "ground speed towards " + label)
		check(absf(angle_difference(ground.angle(), Facing.to_ground(facing).angle())) < 0.02, "heading towards %s is off: %s" % [label, ground])
		check(player.facing == facing, "faces %s while walking %s" % [Facing.SUFFIXES[player.facing], label])
		check(player.animator.animation == StringName("walk_" + label), "plays %s while walking %s" % [player.animator.animation, label])
		_hold(KEYS[facing], false)
		await seconds(0.4)
		check(player.animator.animation == StringName("idle_" + label), "stops into %s, not idle_%s" % [player.animator.animation, label])
		check(player.ground_velocity.length() < 0.01, "comes to rest")


func test_diagonals_follow_the_tile_axes() -> void:
	var player := add_player()
	_hold([KEY_D, KEY_S], true)
	await seconds(1.0)
	var screen := player.global_position
	check_near(screen.y / screen.x, 0.5, 0.01, "right+down moves exactly along a tile edge")


func test_running_is_faster_and_costs_stamina() -> void:
	var player := add_player()
	_hold([KEY_D, KEY_SHIFT], true)
	await seconds(1.0)
	check_near(player.ground_velocity.length(), player.config.run_speed, 0.05, "run speed")
	check(player.animator.animation == &"run_e", "run animation")
	check(player.stamina.current < 95.0, "stamina drains")
	var took := await wait_for(func() -> bool: return player.stamina.is_exhausted, 20.0)
	check(took > 0.0, "running eventually exhausts")
	await seconds(0.5)
	check_near(player.ground_velocity.length(), player.config.walk_speed, 0.05, "exhausted players can only walk")
	_hold([KEY_D, KEY_SHIFT], false)
	took = await wait_for(func() -> bool: return not player.stamina.is_exhausted, 12.0)
	check(took > 0.0, "resting recovers stamina")
	key(KEY_SHIFT, true)
	await seconds(1.0)
	check(not player.is_running, "holding run while standing still is not running")


func test_walk_animation_keeps_its_frame_when_turning() -> void:
	var player := add_player()
	_hold([KEY_D], true)
	await wait_for(func() -> bool: return player.animator.frame == 4, 3.0)
	_hold([KEY_S], true)
	await get_tree().physics_frame
	await get_tree().physics_frame
	check(player.animator.animation == &"walk_se" and player.animator.frame >= 4, "restarted at frame %d" % player.animator.frame)


func test_walls_stop_and_deflect() -> void:
	var player := add_player()
	# A long wall along tile +x, just below the player on the screen.
	var wall := PackedVector2Array([Iso.tile_to_screen(Vector2(-20, 1)), Iso.tile_to_screen(Vector2(20, 1)), Iso.tile_to_screen(Vector2(20, 1.2)), Iso.tile_to_screen(Vector2(-20, 1.2))])
	add_wall(wall)
	await get_tree().physics_frame
	_hold([KEY_S, KEY_A], true)            # straight into it (tile +y)
	await seconds(2.0)
	check(Iso.screen_to_tile(player.global_position).y < 1.0, "walked through the wall")
	check(player.ground_velocity.length() < 0.02, "stopped dead when head-on")
	_hold([KEY_A], false)                  # now 45 degrees to it
	await seconds(0.5)
	var speed := player.ground_velocity.length()
	check_near(speed, player.config.walk_speed * sqrt(0.5), 0.03, "slides at the projected speed, never faster")


func test_corner_does_not_trap_or_leak() -> void:
	var player := add_player()
	add_wall(PackedVector2Array([Iso.tile_to_screen(Vector2(-9, 1)), Iso.tile_to_screen(Vector2(1.2, 1)), Iso.tile_to_screen(Vector2(1.2, 1.2)), Iso.tile_to_screen(Vector2(-9, 1.2))]))
	add_wall(PackedVector2Array([Iso.tile_to_screen(Vector2(1, -9)), Iso.tile_to_screen(Vector2(1.2, -9)), Iso.tile_to_screen(Vector2(1.2, 1.2)), Iso.tile_to_screen(Vector2(1, 1.2))]))
	await get_tree().physics_frame
	_hold([KEY_S, KEY_SHIFT], true)
	await seconds(3.0)
	var tile := Iso.screen_to_tile(player.global_position)
	check(tile.x < 1.0 and tile.y < 1.0, "leaked out of the corner at %s" % tile)
	_hold([KEY_S], false)
	_hold([KEY_W], true)
	await seconds(1.0)
	check(Iso.screen_to_tile(player.global_position).x < 0.2, "could not walk back out")


## Random running around the real map. A straight ray between consecutive positions
## must never cross solid geometry.
func test_no_tunnelling_on_the_real_map() -> void:
	var main := await start_game()
	await remove_zombies(main)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var space := main.player.get_world_2d().direct_space_state
	var crossings := 0
	var bounds := Rect2(main.district.playable_tiles)
	for start: Vector2 in [Vector2(10, 12), Vector2(7, 8), Vector2(29, 13), Vector2(5, 28), Vector2(15, 29), Vector2(33, 31.6)]:
		put(main.player, start)
		var held: Array = []
		for step in 420:
			if step % 24 == 0:
				_hold(held, false)
				held = (KEYS[rng.randi_range(0, 7)] as Array).duplicate()
				held.append(KEY_SHIFT)
				_hold(held, true)
				main.player.stamina.current = 100.0
				main.player.stamina.is_exhausted = false
			var before := main.player.global_position
			await get_tree().physics_frame
			var after := main.player.global_position
			if before != after:
				var ray := PhysicsRayQueryParameters2D.create(before, after, CollisionLayers.WORLD | CollisionLayers.DOOR)
				crossings += int(not space.intersect_ray(ray).is_empty())
		_hold(held, false)
		check(bounds.has_point(Iso.screen_to_tile(main.player.global_position)), "left the map from %s" % start)
	check(crossings == 0, "crossed solid geometry %d times" % crossings)


func test_shove_pushes_a_zombie_back() -> void:
	var player := add_player()
	var zombie := add_zombie(Iso.to_screen(Vector2(0.9, 0)), Vector2.LEFT)
	await seconds(0.05)
	var before := Iso.distance(player.global_position, zombie.global_position)
	key(KEY_SPACE, true)
	await seconds(0.3)
	key(KEY_SPACE, false)
	check(zombie.state_id == &"stagger", "zombie is %s" % zombie.state_id)
	check(Iso.distance(player.global_position, zombie.global_position) > before + 0.3, "was not pushed away")
	check(player.stamina.current < 90.0, "shoving costs stamina")
	await seconds(0.4)
	check(player.state == Player.State.MOVE, "player regains control")
