extends TestSuite
## How the survivor's body behaves: weight, turning, crouching, dodging, fists, and that what
## is shown always belongs to what is done.

const KEYS := {
	Facing.E: [KEY_D], Facing.SE: [KEY_D, KEY_S], Facing.S: [KEY_S], Facing.SW: [KEY_S, KEY_A],
	Facing.W: [KEY_A], Facing.NW: [KEY_A, KEY_W], Facing.N: [KEY_W], Facing.NE: [KEY_W, KEY_D]}
const TICK := 1.0 / 60.0


func _hold(codes: Array, down: bool) -> void:
	for code: Key in codes:
		key(code, down)


func _ticks(count: int) -> void:
	for _i in count:
		await get_tree().physics_frame


## What is shown over the next `count` ticks: one entry per action, in order.
func _watch(player: Player, count: int) -> Array[StringName]:
	var seen: Array[StringName] = []
	for _i in count:
		await get_tree().physics_frame
		if seen.is_empty() or seen.back() != player.animator.action:
			seen.append(player.animator.action)
	return seen


func _dummy(offset_m: Vector2) -> Zombie:
	var zombie := add_zombie(Iso.to_screen(offset_m), offset_m)
	zombie.set_physics_process(false)
	return zombie


## A wall across the way east, `at` metres off.
func _wall_in_the_east(at: float) -> void:
	add_wall(PackedVector2Array([Vector2(at, -3), Vector2(at + 0.2, -3), Vector2(at + 0.2, 3), Vector2(at, 3)].map(Iso.to_screen)))


# --- weight --------------------------------------------------------------------------------------

func test_speed_builds_up_and_fades() -> void:
	var player := add_player()
	await _ticks(3)
	key(KEY_SHIFT, true)
	key(KEY_D, true)
	var speeds: Array[float] = []
	for _i in 60:
		await get_tree().physics_frame
		speeds.append(player.ground_velocity.length())
	check(speeds[2] > 0.1, "answers within three ticks: %.2f m/s" % speeds[2])
	check(speeds[5] < player.config.run_speed * 0.5, "but is not at a run at once: %.2f" % speeds[5])
	var full := speeds.find_custom(func(speed: float) -> bool: return speed > player.config.run_speed * 0.97)
	check(full > 15 and full < 42, "at full speed after %.2f s" % (full * TICK))
	for i in range(1, 60):
		check(speeds[i] >= speeds[i - 1] - 0.001, "no stutter on the way up")
	var from := player.global_position
	key(KEY_D, false)
	var took := await wait_for(func() -> bool: return player.ground_velocity.length() < 0.01, 1.0)
	var slid := Iso.distance(from, player.global_position)
	check(took > 0.15 and took < 0.45, "comes to a stop in %.2f s" % took)
	check(slid > 0.2 and slid < 0.75, "over %.2f m" % slid)


func test_a_walk_stops_almost_at_once() -> void:
	var player := add_player()
	key(KEY_D, true)
	await seconds(0.5)
	var from := player.global_position
	key(KEY_D, false)
	await seconds(0.5)
	check(Iso.distance(from, player.global_position) < 0.22, "slid %.2f m" % Iso.distance(from, player.global_position))


func test_all_ways_are_equally_fast() -> void:
	for is_running: bool in [false, true]:
		var player := add_player()
		await _ticks(2)
		key(KEY_SHIFT, is_running)
		for facing: int in KEYS:
			player.global_position = Vector2.ZERO
			player.stamina.restore(100.0, false)
			_hold(KEYS[facing], true)
			await seconds(0.8)
			var speed := player.config.run_speed if is_running else player.config.walk_speed
			check_near(player.ground_velocity.length(), speed, 0.03, "towards %s" % Facing.SUFFIXES[facing])
			check(player.facing == facing, "looks %s, goes %s" % [Facing.SUFFIXES[player.facing], Facing.SUFFIXES[facing]])
			_hold(KEYS[facing], false)
			await seconds(0.6)
			check(player.facing == facing and player.animator.action == &"idle", "still looks %s, not %s" % [Facing.SUFFIXES[facing], Facing.SUFFIXES[player.facing]])
		key(KEY_SHIFT, false)
		player.free()


## Nobody turns round like a weathercock: the body passes through the directions between.
func test_turning_round_goes_through_the_middle() -> void:
	var player := add_player()
	key(KEY_D, true)
	await seconds(0.4)
	key(KEY_D, false)
	await seconds(0.6)
	key(KEY_A, true)
	var seen: Array[int] = []
	var backwards := 0.0
	for _i in 30:
		await get_tree().physics_frame
		if seen.is_empty() or seen.back() != player.facing:
			seen.append(player.facing)
		if absf(Facing.to_ground(player.facing).angle_to(player.ground_velocity)) > PI * 0.6 and player.ground_velocity.length() > 0.1:
			backwards += player.ground_velocity.length() * TICK
	check(seen.size() == 5 and seen[0] == Facing.E and seen[4] == Facing.W, "turned through %s" % [seen.map(func(f: int) -> StringName: return Facing.SUFFIXES[f])])
	check(backwards < 0.06, "walked %.2f m backwards" % backwards)
	check_near(player.ground_velocity.length(), player.config.walk_speed, 0.05, "on the way back after half a second")


func test_turning_back_out_of_a_run_plants_the_feet() -> void:
	var player := add_player()
	key(KEY_SHIFT, true)
	key(KEY_D, true)
	await seconds(1.0)
	key(KEY_D, false)
	key(KEY_A, true)
	await _ticks(4)
	check(player.motion.is_planting and player.animator.action == &"brake", "heels in: %s" % player.animator.action)
	check(player.facing == Facing.E, "still looks the old way")
	await seconds(0.75)
	check(player.facing == Facing.W and player.ground_velocity.x < -3.0, "and runs back: %s" % player.ground_velocity)


## Fingers never leave two keys in the same tick.
func test_letting_go_of_a_diagonal_keeps_it() -> void:
	var player := add_player()
	for gap: int in [1, 2, 3, 4]:
		_hold([KEY_D, KEY_S], true)
		await seconds(0.4)
		key(KEY_S, false)
		await _ticks(gap)
		key(KEY_D, false)
		await seconds(0.5)
		check(player.facing == Facing.SE, "%d ticks between the keys: looks %s" % [gap, Facing.SUFFIXES[player.facing]])
	_hold([KEY_D, KEY_S], true)
	await seconds(0.4)
	key(KEY_S, false)
	await seconds(0.3)
	key(KEY_D, false)
	await seconds(0.5)
	check(player.facing == Facing.E, "but a real change counts")


func test_a_tap_turns_all_the_way() -> void:
	var player := add_player()
	await _ticks(5)
	key(KEY_W, true)
	await _ticks(3)
	key(KEY_W, false)
	await seconds(0.6)
	check(player.facing == Facing.N, "looks %s after a tap" % Facing.SUFFIXES[player.facing])


func test_a_load_makes_the_body_slow_to_turn_and_stop() -> void:
	var motions: Array[PlayerMotion] = []
	var config := PlayerConfig.new()
	for agility: float in [1.0, config.full_load_agility]:
		var motion := PlayerMotion.new(config)
		motion.face(Vector2.RIGHT)
		for _i in 12:
			motion.steer(Vector2.RIGHT, config.run_speed, agility, TICK)
		motions.append(motion)
	check(motions[0].velocity.x > motions[1].velocity.x * 1.4, "light %.2f, loaded %.2f m/s" % [motions[0].velocity.x, motions[1].velocity.x])
	var player := add_player()
	check_near(player.get_agility(), 1.0, 0.001, "healthy with empty pockets")
	player.health.current = 10.0
	check(player.get_agility() < 0.8, "the hurt are slower")


func test_a_wall_takes_the_speed_away() -> void:
	var player := add_player()
	_wall_in_the_east(1.4)
	key(KEY_SHIFT, true)
	key(KEY_D, true)
	await seconds(1.0)
	check(player.ground_velocity.length() < 0.05, "stands at the wall")
	key(KEY_D, false)
	key(KEY_A, true)
	await seconds(0.45)
	check(player.ground_velocity.x < -1.5, "no speed left to brake: %.2f m/s" % player.ground_velocity.x)


# --- what is shown ----------------------------------------------------------------------------------

func test_every_drawing_exists() -> void:
	var player := add_player()
	var frames := player.animator.sprite_frames
	var actions: Array[StringName] = [&"idle", &"start", &"stop_l", &"stop_r", &"brake", &"pivot", &"crouch", &"crouch_idle", &"stoop_walk", &"crouch_walk",
			&"shove", &"jab", &"cross", &"hurt", &"hurt_back", &"dodge", &"backstep", &"sidestep_l", &"sidestep_r", &"death"]
	actions.append_array(PlayerAnimation.GAITS)
	var held: Dictionary[StringName, Array] = {}
	for id in ItemDatabase.get_all():
		var weapon := ItemDatabase.get_item(id).find(WeaponProperties) as WeaponProperties
		if weapon != null:
			held[weapon.look] = [weapon.stance, StringName(weapon.stance + "_walk"), StringName("lower_" + weapon.stance), weapon.blow]
			actions.append_array(held[weapon.look])
	for weapon: WeaponProperties in [PlayerStrikes.JAB, PlayerStrikes.CROSS]:
		actions.append_array([weapon.stance, StringName(weapon.stance + "_walk"), StringName("lower_" + weapon.stance), weapon.blow])
	for action in actions:
		for suffix in Facing.SUFFIXES:
			check(frames.has_animation(StringName("%s_%s" % [action, suffix])), "no drawing of %s_%s" % [action, suffix])
	var strides: Dictionary = frames.get_meta(&"strides")
	for gait: StringName in PlayerAnimation.GAITS + ([&"crouch_walk", &"stoop_walk", &"guard_walk", &"ready_walk", &"brace_walk"] as Array[StringName]):
		check(strides.get(gait, 0.0) > 0.5, "how far does one get with %s?" % gait)
	# Whatever is in the hand has to be drawn with all of it, frame by frame.
	for look in held:
		var overlay := load(OverlaySprite.FRAMES % ("held/%s" % look)) as SpriteFrames
		for action: StringName in actions:
			if action in [&"death", &"jab", &"cross"] or (action not in held[look] and held.values().any(func(own: Array) -> bool: return action in own)):
				continue
			var name_e := StringName("%s_e" % action)
			check(overlay.has_animation(name_e) and overlay.get_frame_count(name_e) == frames.get_frame_count(name_e), "%s is not drawn with %s" % [look, action])


## The drawing moves on by exactly the ground covered, whatever the speed.
func test_feet_do_not_slide() -> void:
	var player := add_player()
	var strides: Dictionary = player.animator.sprite_frames.get_meta(&"strides")
	for is_running: bool in [false, true]:
		key(KEY_SHIFT, is_running)
		key(KEY_D, true)
		await seconds(1.0)
		var phase := player.animation.phase
		var from := player.global_position
		await _ticks(10)
		var covered := Iso.distance(from, player.global_position)
		var gait: StringName = &"run" if is_running else &"walk"
		check(player.animator.action == gait, "shows %s" % player.animator.action)
		check_near(fposmod(player.animation.phase - phase, 1.0) * float(strides[gait]), covered, 0.03, gait)
		key(KEY_D, false)
		await seconds(0.6)


func test_steps_are_heard_when_the_foot_comes_down() -> void:
	var player := add_player()
	var steps: Array[float] = []
	player.animation.stepped.connect(func() -> void: steps.append(fposmod(player.animation.phase + 0.25, 0.5) - 0.25))
	key(KEY_D, true)
	await seconds(2.0)
	key(KEY_D, false)
	check(steps.size() in [4, 5, 6], "%d steps in two seconds" % steps.size())
	check(steps.all(func(late: float) -> bool: return late >= 0.0 and late < 0.05), "in step: %s" % [steps])


func test_gaits_follow_one_another() -> void:
	var player := add_player()
	await seconds(0.1)
	key(KEY_SHIFT, true)
	key(KEY_D, true)
	var up := await _watch(player, 60)
	check(up.back() == &"run" and up.has(&"jog") and up.find(&"jog") < up.find(&"run") and up.has(&"start") or up.has(&"pivot"), "getting going: %s" % [up])
	key(KEY_D, false)
	var down := await _watch(player, 45)
	check(down == [&"brake", &"idle"] or down == [&"run", &"brake", &"idle"], "coming to a stop: %s" % [down])
	key(KEY_SHIFT, false)
	key(KEY_D, true)
	up = await _watch(player, 40)
	check(up.has(&"start") and up.back() == &"walk", "walking off: %s" % [up])
	key(KEY_D, false)
	down = await _watch(player, 40)
	check((down.has(&"stop_l") or down.has(&"stop_r")) and down.back() == &"idle", "stopping: %s" % [down])


## Half a tilt of the stick, or a heavy rucksack: short steps instead of slow motion.
func test_slow_walking_has_its_own_steps() -> void:
	var player := add_player()
	Input.action_press(&"move_right", 0.55)
	await seconds(0.6)
	check(player.animator.action == &"stroll", "%s at %.2f m/s" % [player.animator.action, player.ground_velocity.length()])
	Input.action_release(&"move_right")


func test_breathing_never_stops() -> void:
	var player := add_player()
	var frames := {}
	for _i in 200:
		await get_tree().physics_frame
		frames[player.animator.frame] = true
	check(player.animator.action == &"idle" and frames.size() == player.animator.get_length(&"idle"), "%d frames of %s" % [frames.size(), player.animator.action])
	var calm := [0]
	player.animator.frame_changed.connect(func() -> void: calm[0] += 1)
	await seconds(2.0)
	var slow: int = calm[0]
	player.stamina.spend(1000.0)
	calm[0] = 0
	await seconds(2.0)
	check(calm[0] > slow * 1.4, "faster when out of breath: %d instead of %d" % [calm[0], slow])


# --- crouching ------------------------------------------------------------------------------------------

func test_crouching_is_slow_low_and_quiet() -> void:
	var player := add_player()
	var noises: Array[float] = []
	var listen := func(_at: Vector2, radius: float, source: Node) -> void:
		if source == player:
			noises.append(radius)
	NoiseBus.noise_made.connect(listen)
	await seconds(0.1)
	await tap_key(KEY_C)
	var down := await _watch(player, 30)
	check(player.is_crouching and down.has(&"crouch") and down.back() == &"crouch_idle", "goes down: %s" % [down])
	for facing: int in KEYS:
		_hold(KEYS[facing], true)
		await seconds(0.6)
		check(player.animator.animation == StringName("crouch_walk_" + Facing.SUFFIXES[facing]), "sneaks %s: %s" % [Facing.SUFFIXES[facing], player.animator.animation])
		check_near(player.ground_velocity.length(), player.config.crouch_speed, 0.03, "slowly")
		_hold(KEYS[facing], false)
		await seconds(0.3)
	check(noises.size() > 4 and noises.max() <= player.config.crouch_noise + 0.01, "quietly: %s" % [noises])
	check(player.config.crouch_noise < player.config.walk_noise * 0.5, "much quieter than walking")
	await tap_key(KEY_C)
	await seconds(0.4)
	check(not player.is_crouching and player.animator.action == &"idle", "up again: %s" % player.animator.action)
	NoiseBus.noise_made.disconnect(listen)


func test_going_down_while_walking_keeps_the_step() -> void:
	var player := add_player()
	key(KEY_D, true)
	await seconds(0.6)
	await tap_key(KEY_C)
	var seen := await _watch(player, 25)
	check(seen.back() == &"crouch_walk" and seen.has(&"stoop_walk") and not seen.has(&"idle"), "walks on lower and lower: %s" % [seen])
	key(KEY_D, false)


func test_what_ends_crouching() -> void:
	var player := add_player()
	await seconds(0.1)
	player.set_crouching(true)
	key(KEY_D, true)
	await seconds(0.3)
	key(KEY_SHIFT, true)
	await seconds(0.7)
	check(not player.is_crouching and player.is_running, "running")
	await tap_key(KEY_C)
	await seconds(0.7)
	check(player.is_crouching and not player.is_running, "Shift still down, but C came later")
	check_near(player.ground_velocity.length(), player.config.crouch_speed, 0.05, "sneaks")
	key(KEY_SHIFT, false)
	key(KEY_D, false)
	await seconds(0.3)
	player.try_attack(Vector2.RIGHT)
	check(not player.is_crouching, "a blow")
	await seconds(1.0)
	player.set_crouching(true)
	player.receive_hit(5.0, null)
	check(not player.is_crouching, "being hit")


## The point of it all: past somebody who looks the other way.
func test_a_zombie_does_not_hear_somebody_sneak_past() -> void:
	for is_crouching: bool in [true, false]:
		var player := add_player(Iso.to_screen(Vector2(-1.5, 2.2)))
		var zombie := add_zombie(Vector2.ZERO, Vector2.UP)
		await seconds(0.1)
		player.set_crouching(is_crouching)
		key(KEY_D, true)
		await seconds(2.0)
		key(KEY_D, false)
		var has_noticed := zombie.state_id not in [&"idle", &"roam"]
		check(has_noticed == not is_crouching, "%s: %s" % ["sneaking" if is_crouching else "walking", zombie.state_id])
		player.free()
		zombie.free()
		await get_tree().physics_frame


# --- dodging ---------------------------------------------------------------------------------------------

func test_a_dodge_is_short_and_costs_strength() -> void:
	var player := add_player()
	await seconds(0.1)
	key(KEY_D, true)
	await seconds(0.4)
	var from := player.global_position
	var stamina := player.stamina.current
	await tap_key(KEY_CTRL)
	check(player.state == Player.State.DODGE and player.animator.action == &"dodge", "ducks forward: %s" % player.animator.action)
	check_near(stamina - player.stamina.current, player.config.dodge_stamina, 1.0, "stamina")
	await wait_for(func() -> bool: return player.state == Player.State.MOVE, 1.0)
	var covered := Iso.distance(from, player.global_position)
	check(covered > 1.0 and covered < 1.7, "covers %.2f m" % covered)
	check(player.ground_velocity.length() > 1.0, "and walks on without a pause: %.2f m/s" % player.ground_velocity.length())
	check(not player.try_dodge(), "not again at once")
	await seconds(player.config.dodge_cooldown)
	check(player.try_dodge(), "but after a moment")
	key(KEY_D, false)
	await seconds(1.5)
	player.stamina.restore(player.config.dodge_stamina - 1.0, false)
	check(not player.try_dodge(), "not without strength")


## With the hands up the eyes stay on whoever is in front.
func test_the_way_of_a_dodge_picks_the_movement() -> void:
	var player := add_player()
	var cases := {KEY_D: &"dodge", KEY_A: &"backstep", KEY_S: &"sidestep_r", KEY_W: &"sidestep_l"}
	for code: Key in cases:
		player.global_position = Vector2.ZERO
		player.stamina.restore(100.0, false)
		player.motion.stop()
		player.try_attack(Vector2.RIGHT)
		await seconds(0.7)
		check(player.is_on_guard() and player.facing == Facing.E, "on guard")
		key(code, true)
		player.try_dodge()
		await _ticks(6)
		check(player.animator.animation == StringName(cases[code] + "_e"), "%s: %s" % [OS.get_keycode_string(code), player.animator.animation])
		key(code, false)
		await seconds(1.2)
	player.try_attack(Vector2.RIGHT)
	await seconds(0.7)
	var from := player.global_position
	player.try_dodge()
	await seconds(0.4)
	check(player.global_position.x < from.x - 20.0, "back, if no way is given")


func test_a_dodge_gets_out_of_a_lunge_but_protects_from_nothing() -> void:
	for does_dodge: bool in [true, false]:
		var player := add_player()
		var zombie := add_zombie(Iso.to_screen(Vector2(0.8, 0)), Vector2.LEFT)
		await seconds(0.05)
		player.face(Vector2.RIGHT)
		zombie.change_state(&"attack")
		await seconds(0.1)
		if does_dodge:
			check(player.try_dodge(), "jumps back")
		await seconds(0.35)
		check((player.health.current == 100.0) == does_dodge, "dodged: %s, health %.0f" % [does_dodge, player.health.current])
		if does_dodge:
			check(player.state != Player.State.DEAD and player.receive_hit(5.0, zombie), "somebody else would have hit")
		player.free()
		zombie.free()
		await get_tree().physics_frame


func test_no_dodge_through_walls() -> void:
	var player := add_player()
	_wall_in_the_east(0.8)
	await seconds(0.1)
	key(KEY_D, true)
	for _i in 3:
		player.stamina.restore(100.0, false)
		player.try_dodge()
		await seconds(1.2)
	key(KEY_D, false)
	check(Iso.to_ground(player.global_position).x < 0.75, "is at %s" % Iso.to_ground(player.global_position))


## It must not be a faster way to travel than running, nor a cheaper one.
func test_dodging_is_no_way_to_travel() -> void:
	var config := PlayerConfig.new()
	var beat := config.dodge_time + config.dodge_cooldown
	check(config.dodge_speed * config.dodge_time / beat < config.run_speed * 0.6, "slower")
	check(config.dodge_stamina / beat > config.run_stamina_per_second, "dearer")


# --- fists --------------------------------------------------------------------------------------------------

func test_two_punches_belong_together() -> void:
	var player := add_player()
	var zombie := _dummy(Vector2(0.75, 0))
	player.melee.rng.seed = 4
	await seconds(0.1)
	check(player.try_attack(Vector2.RIGHT) and player.strikes.action == &"jab", "first the left")
	await seconds(PlayerStrikes.JAB.hit_time * 0.6)
	check(zombie.health.current == 100.0, "not before it lands")
	await seconds(0.1)
	var after_jab := zombie.health.current
	check(after_jab < 100.0 and after_jab > 90.0, "it does little: %.1f" % after_jab)
	check(not player.try_attack(Vector2.RIGHT), "not yet over")
	await seconds(0.12)
	player.try_attack(Vector2.RIGHT)                         # a moment early: remembered
	await wait_for(func() -> bool: return player.strikes.action == &"cross", 0.5)
	check(player.state == Player.State.ATTACK and player.strikes.action == &"cross", "then the right: %s" % player.strikes.action)
	await seconds(0.4)
	check(zombie.health.current < after_jab - 3.0, "harder: %.1f" % (after_jab - zombie.health.current))
	await seconds(0.5)
	player.try_attack(Vector2.RIGHT)
	check(player.strikes.action == &"jab", "and from the beginning")
	await seconds(1.5)
	player.try_attack(Vector2.RIGHT)
	check(player.strikes.action == &"jab", "waiting too long begins again as well")


## A fight with bare hands is a last resort: long, tiring, and it does not stop a lunge.
func test_fists_are_weak() -> void:
	var round_seconds := PlayerStrikes.JAB.total_time + PlayerStrikes.CROSS.total_time
	var round_damage := (PlayerStrikes.JAB.damage_min + PlayerStrikes.JAB.damage_max + PlayerStrikes.CROSS.damage_min + PlayerStrikes.CROSS.damage_max) * 0.5
	var round_stamina := PlayerStrikes.JAB.stamina + PlayerStrikes.CROSS.stamina
	check(100.0 / round_damage * round_seconds > 7.0, "%.1f s for one zombie" % (100.0 / round_damage * round_seconds))
	check(100.0 / round_damage * round_stamina > 100.0, "more strength than one has: %.0f" % (100.0 / round_damage * round_stamina))
	for id in ItemDatabase.get_all():
		var weapon := ItemDatabase.get_item(id).find(WeaponProperties) as WeaponProperties
		if weapon != null and weapon.look != &"flashlight":
			check((weapon.damage_min + weapon.damage_max) * 0.5 / weapon.total_time > round_damage / round_seconds * 1.5, "%s is much better" % id)
	add_player(Iso.to_screen(Vector2(40, 0)))
	var zombie := add_zombie(Vector2.ZERO, Vector2.RIGHT)
	await seconds(0.05)
	zombie.change_state(&"attack")
	zombie.receive_hit(5.0, Vector2.LEFT, 0.3, null, PlayerStrikes.CROSS.impact)
	check(zombie.state_id == &"attack", "comes on: %s" % zombie.state_id)


func test_fists_break_nothing_and_wear_nothing_out() -> void:
	var main := await start_game()
	await remove_zombies(main)
	var player := main.player
	var door: Door = null
	for node in get_tree().get_nodes_in_group(&"doors"):
		if node is Door and not (node as Door).is_open:
			door = node as Door
			break
	if door != null:
		player.global_position = door.get_centre() + Iso.to_screen(Vector2(0.5, 0.0))
	await seconds(0.1)
	for _i in 4:
		player.try_attack(Vector2.LEFT)
		await seconds(0.7)
	check(player.inventory.equipment.is_empty() and player.is_alive(), "nothing happened")
	check(door == null or not door.is_broken, "the door does not care")


## The mouse says where, all the way round, and nobody beside or behind is touched.
func test_punches_go_where_they_are_aimed() -> void:
	var player := add_player()
	await seconds(0.1)
	for facing in Facing.COUNT:
		var direction := Facing.to_ground(facing)
		var ahead := _dummy(direction * 0.75)
		var beside := _dummy(direction.orthogonal() * 0.75)
		var behind := _dummy(-direction * 0.75)
		player.stamina.restore(100.0, false)
		await _ticks(2)
		player.try_attack(direction)
		await seconds(PlayerStrikes.JAB.hit_time + 0.08)
		check(ahead.health.current < 100.0, "hits %s" % Facing.SUFFIXES[facing])
		check(beside.health.current == 100.0 and behind.health.current == 100.0, "and only there")
		check(player.facing == facing, "and looks there when it lands")
		for zombie: Zombie in [ahead, beside, behind]:
			zombie.free()
		await seconds(1.0)


# --- blows ------------------------------------------------------------------------------------------------------

## What is seen and what is hit must be the same moment, for every weapon, fresh or tired.
func test_the_frame_that_hits_is_shown_when_it_hits() -> void:
	var hits: Dictionary = (load("res://assets/prototype/characters/survivor/survivor_frames.tres") as SpriteFrames).get_meta(&"hits")
	for id: StringName in [&"kitchen_knife", &"hammer", &"crowbar", &"axe", &"flashlight", &""]:
		for energy: float in [100.0, 25.0]:
			var player := add_player()
			if id != &"":
				player.inventory.grid.add(ItemDatabase.make(id))
				player.inventory.equip(player.inventory.grid.stacks[0])
			await seconds(0.05)
			player.stamina.current = energy
			var landed: Array = []
			player.melee.struck.connect(func(_targets: int, _is_critical: bool) -> void: landed.append(true))
			player.try_attack(Vector2.RIGHT)
			var frames: Array[int] = []
			while player.state == Player.State.ATTACK and frames.size() < 200:
				var action := player.animator.action
				check((player.animator.frame >= int(hits[action])) == not landed.is_empty(), "%s, frame %d" % [action, player.animator.frame])
				frames.append(player.animator.frame)
				await get_tree().physics_frame
			var expected := range(player.animator.get_length(player.strikes.action))
			check(expected.all(func(i: int) -> bool: return i in frames), "%s shows all of it: %s" % [player.strikes.action, expected.filter(func(i: int) -> bool: return i not in frames)])
			player.free()


func test_every_weapon_has_its_own_movement() -> void:
	var expected := {&"kitchen_knife": [&"stab", &"guard"], &"hammer": [&"swing", &"ready"], &"crowbar": [&"swipe", &"brace"], &"axe": [&"chop", &"brace"]}
	var player := add_player()
	var held := player.get_node(^"Animator/HeldItem") as HeldItemSprite
	for id: StringName in expected:
		player.inventory.grid.add(ItemDatabase.make(id))
		player.inventory.equip(player.inventory.grid.stacks.back())
		player.stamina.restore(100.0, false)
		await seconds(0.05)
		player.try_attack(Vector2.RIGHT)
		check(player.animator.action == expected[id][0] and held.visible, "%s: %s" % [id, player.animator.action])
		await seconds(1.3)
		check(player.animator.action == expected[id][1] and held.visible and held.frame == player.animator.frame, "held up afterwards: %s" % player.animator.action)
		key(KEY_D, true)
		await seconds(0.5)
		check(player.animator.action == StringName(expected[id][1] + "_walk") and held.visible, "also while walking: %s" % player.animator.action)
		key(KEY_D, false)
		await seconds(player.config.guard_time)
		check(player.animator.action == &"idle" and held.visible, "and lowered after a while: %s" % player.animator.action)


func test_legs_may_leave_before_the_arms_are_ready() -> void:
	var player := add_player()
	player.inventory.grid.add(ItemDatabase.make(&"axe"))
	player.inventory.equip(player.inventory.grid.stacks[0])
	var axe := player.melee.get_weapon()
	await seconds(0.1)
	key(KEY_D, true)
	player.try_attack(Vector2.RIGHT)
	var took := await wait_for(func() -> bool: return player.state == Player.State.MOVE, 2.0)
	check(took > axe.hit_time and took < axe.total_time - 0.1, "walks on after %.2f of %.2f s" % [took, axe.total_time])
	var swings := [0]
	player.melee.swept.connect(func(_d: Vector2, _r: float, _a: float, _h: bool, _b: bool) -> void: swings[0] += 1)
	check(not player.try_attack(Vector2.RIGHT), "but cannot strike yet")
	await seconds(axe.total_time - took + axe.hit_time - 0.1)
	check(swings[0] == 0, "nothing is gained by it")
	key(KEY_D, false)


func test_changing_the_weapon_in_mid_swing_hits_nobody() -> void:
	var player := add_player()
	for id: StringName in [&"axe", &"hammer"]:
		player.inventory.grid.add(ItemDatabase.make(id))
	player.inventory.equip(player.inventory.grid.stacks[0])
	var zombie := _dummy(Vector2(0.9, 0))
	await seconds(0.1)
	player.try_attack(Vector2.RIGHT)
	await seconds(0.1)
	player.inventory.equip(player.inventory.grid.stacks[0])
	await seconds(1.2)
	check(zombie.health.current == 100.0 and player.state == Player.State.MOVE, "%.0f health, %s" % [zombie.health.current, Player.State.find_key(player.state)])


func test_hands_that_work_are_not_fists() -> void:
	var player := add_player()
	await seconds(0.1)
	player.try_attack(Vector2.RIGHT)
	await seconds(0.8)
	check(player.is_on_guard(), "hands up after a blow")
	player.begin_task("TASK_PRY", 1.0, func() -> void: pass)
	await seconds(0.4)
	check(player.animator.action == &"work", "and down to work: %s" % player.animator.action)


# --- being hit -----------------------------------------------------------------------------------------------------

func test_blows_throw_the_body_the_way_they_go() -> void:
	for from: Vector2 in [Vector2.RIGHT, Vector2.LEFT]:
		var player := add_player()
		await _ticks(2)
		player.face(Vector2.RIGHT)
		var zombie := _dummy(from * 0.8)
		player.receive_hit(10.0, zombie)
		await _ticks(3)
		check(player.animator.action == (&"hurt" if from == Vector2.RIGHT else &"hurt_back"), "from %s: %s" % [from, player.animator.action])
		await seconds(0.6)
		var moved := Iso.to_ground(player.global_position)
		check(moved.dot(from) < -0.05 and moved.length() < 0.35, "pushed by %s" % moved)
		check(player.state == Player.State.MOVE and player.animator.action == &"guard", "hands up afterwards: %s" % player.animator.action)
		player.free()
		zombie.free()


func test_crouching_is_saved_and_old_saves_stand() -> void:
	var player := add_player()
	player.set_crouching(true)
	var data := player.save_state()
	var other := add_player()
	other.load_state(data)
	check(other.is_crouching, "still down there")
	data.erase("is_crouching")
	var old := add_player()
	old.load_state(data)
	check(not old.is_crouching, "a save from before stands")


## Nobody plays as neatly as the tests above.
func test_hammering_all_keys_breaks_nothing() -> void:
	var player := add_player()
	for id: StringName in [&"axe", &"kitchen_knife"]:
		player.inventory.grid.add(ItemDatabase.make(id))
	var attacker := _dummy(Vector2(30, 30))
	var rng := RandomNumberGenerator.new()
	rng.seed = 61
	var codes: Array[Key] = [KEY_W, KEY_A, KEY_S, KEY_D, KEY_SHIFT, KEY_C, KEY_CTRL, KEY_SPACE, KEY_Q]
	var down: Dictionary[Key, bool] = {}
	var busy_for := 0
	var states := {}
	var swings: Array[int] = []
	player.melee.struck.connect(func(_targets: int, _is_critical: bool) -> void: swings.append(Engine.get_physics_frames()))
	for tick in 3600:
		var code := codes[rng.randi() % codes.size()]
		if rng.randf() < 0.35:
			down[code] = not down.get(code, false)
			key(code, down[code])
		if tick % 400 == 399:
			player.receive_hit(1.0, attacker if tick % 800 == 799 else null)
		if tick % 700 == 0:
			player.inventory.equip(player.inventory.grid.stacks[0])
		if tick % 90 == 0:
			player.stamina.restore(100.0, false)
		await get_tree().physics_frame
		states[player.state] = true
		busy_for = 0 if player.state == Player.State.MOVE else busy_for + 1
		check(busy_for < 120, "stuck in %s" % Player.State.find_key(player.state))
		check(player.motion.velocity.length() < maxf(player.config.run_speed, player.config.dodge_speed) + 0.1, "races: %s" % player.motion.velocity)
		check(not (player.is_running and player.is_crouching), "runs crouching")
		check(player.animator.frame < player.animator.get_length(player.animator.action) and player.animator.facing == player.facing, "shows %s" % player.animator.animation)
	for code in codes:
		key(code, false)
	for i in range(1, swings.size()):
		check(swings[i] - swings[i - 1] > 18, "two blows within %d ticks" % (swings[i] - swings[i - 1]))
	check(states.size() == 5 and swings.size() > 20, "tried %s, %d blows" % [states.keys(), swings.size()])
	player.set_crouching(false)
	await seconds(6.0)
	check(player.state == Player.State.MOVE and player.animator.action == &"idle" and player.ground_velocity == Vector2.ZERO, "calm afterwards: %s" % player.animator.action)


# --- on a phone ---------------------------------------------------------------------------------------------------------

func test_crouching_and_dodging_by_touch() -> void:
	var main := await start_game()
	await remove_zombies(main)
	main.set_touch_mode(true)
	put(main.player, Vector2(20, 20.6))
	await seconds(0.2)
	var tap := func(node_name: String) -> void:
		var at := (main.touch_controls.get_node("Safe/" + node_name) as Control).get_global_rect().get_center()
		touch(3, at, true)
		await get_tree().physics_frame
		await get_tree().physics_frame
		touch(3, at, false)
		await get_tree().physics_frame
	var crouch := main.touch_controls.get_node(^"Safe/Crouch") as TouchActionButton
	var run := main.touch_controls.get_node(^"Safe/Run") as TouchActionButton
	await tap.call("Crouch")
	check(main.player.is_crouching and crouch.is_lit, "one tap down, and the button shows it")
	await tap.call("Crouch")
	check(not main.player.is_crouching and not crouch.is_lit, "one tap up")
	await tap.call("Run")
	check(run.is_down, "running is on")
	await tap.call("Crouch")
	check(main.player.is_crouching and not run.is_down, "crouching switches it off")
	await tap.call("Run")
	check(not main.player.is_crouching and run.is_down and not crouch.is_lit, "and the other way round")
	await tap.call("Run")
	var from := main.player.global_position
	await tap.call("Dodge")
	check(main.player.state == Player.State.DODGE, "dodges")
	await seconds(0.6)
	check(Iso.distance(from, main.player.global_position) > 0.8, "by %.2f m" % Iso.distance(from, main.player.global_position))
	await tap.call("Attack")
	check(main.player.state == Player.State.ATTACK and main.player.strikes.action == &"jab", "punches")
