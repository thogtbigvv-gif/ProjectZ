extends TestSuite
## Weapons, zombie health and death, and doors that break.


func after_each() -> void:
	SandboxSettings.active = SandboxSettings.new()
	await super()


func _armed_player(weapon: StringName, condition := 1.0) -> Player:
	var player := add_player()
	player.inventory.grid.add(ItemDatabase.make(weapon, 1, condition))
	check(player.inventory.equip(player.inventory.grid.stacks[0]), "holds the " + weapon)
	player.melee.rng.seed = 5
	return player


func _numbers(weapon: StringName) -> WeaponProperties:
	return ItemDatabase.get_item(weapon).find(WeaponProperties) as WeaponProperties


## A zombie that stands still and minds its own business.
func _dummy(offset_m: Vector2) -> Zombie:
	var zombie := add_zombie(Iso.to_screen(offset_m), offset_m)
	zombie.set_physics_process(false)
	return zombie


# --- formulas ----------------------------------------------------------------------------------

func test_damage_formula() -> void:
	var axe := _numbers(&"axe")
	check_near(Damage.from_weapon(axe, 0.0, 1.0, 1.0, false), 48.0, 0.01, "minimum")
	check_near(Damage.from_weapon(axe, 1.0, 1.0, 1.0, false), 72.0, 0.01, "maximum")
	check_near(Damage.from_weapon(axe, 0.5, 1.0, 1.0, true), 120.0, 0.01, "critical hits count double")
	check_near(Damage.condition_factor(0.5), 1.0, 0.001, "half worn is still as good as new")
	check_near(Damage.condition_factor(0.0), 0.65, 0.001, "about to break")
	check_near(Damage.energy_factor(0.3), 1.0, 0.001, "a little tired")
	check_near(Damage.energy_factor(0.0), 0.55, 0.001, "worn out")
	check(Damage.from_weapon(axe, 0.5, 0.2, 0.1, false) < Damage.from_weapon(axe, 0.5, 0.4, 0.2, false), "both add up")
	check_near(Damage.after_protection(20.0, 0.25), 15.0, 0.001, "clothing absorbs its share")
	check_near(Damage.after_protection(20.0, 1.5), 0.0, 0.001, "never heals")


func test_every_weapon_kills_in_a_sensible_time() -> void:
	for item: ItemDefinition in ItemDatabase.get_all().values():
		var weapon := item.find(WeaponProperties) as WeaponProperties
		if weapon == null:
			continue
		var blows := ceili(100.0 / ((weapon.damage_min + weapon.damage_max) * 0.5))
		if item.category != ItemDefinition.Category.WEAPON:
			check(blows > 5, "%s is made for something else" % item.id)
			check(ResourceLoader.exists(OverlaySprite.FRAMES % ("held/%s" % weapon.look)), "%s has no picture in the hand: %s" % [item.id, weapon.look])
			continue
		var time := blows * weapon.total_time
		check(blows >= 2 and blows <= 5, "%s needs %d blows" % [item.id, blows])
		check(time > 1.0 and time < 3.5, "%s takes %.1f s" % [item.id, time])
		check(item.max_durability >= blows * 3, "%s breaks before the third zombie" % item.id)
		check(ResourceLoader.exists(OverlaySprite.FRAMES % ("held/%s" % weapon.look)), "%s has no picture in the hand: %s" % [item.id, weapon.look])


# --- striking ------------------------------------------------------------------------------------

func test_a_blow_hits_and_wears_the_weapon() -> void:
	var player := _armed_player(&"hammer")
	var zombie := _dummy(Vector2(1.0, 0))
	var hammer := player.inventory.get_equipped(ItemDefinition.Slot.HAND)
	var stamina := player.stamina.current
	await seconds(0.1)
	check(player.try_attack(Vector2.RIGHT), "swings")
	check(player.state == Player.State.ATTACK and player.animator.action == &"swing", "shows the swing")
	await seconds(0.1)
	check(player.facing == Facing.E, "the chest has come round")
	check(zombie.health.current == 100.0, "not before the hammer comes down")
	await seconds(0.15)
	var weapon := _numbers(&"hammer")
	var lost := 100.0 - zombie.health.current
	check(lost >= weapon.damage_min and lost <= weapon.damage_max * 2.0, "damage %.1f" % lost)
	check(hammer.durability == hammer.item.max_durability - 1.0, "one point of wear")
	check(player.stamina.current < stamina - 8.0, "costs stamina")
	check(zombie.state_id == &"stagger", "staggers")
	await seconds(0.5)
	check(player.state == Player.State.MOVE, "ready again")


func test_a_miss_costs_no_durability() -> void:
	var player := _armed_player(&"hammer")
	await seconds(0.1)
	player.try_attack(Vector2.RIGHT)
	await seconds(0.7)
	var hammer := player.inventory.get_equipped(ItemDefinition.Slot.HAND)
	check(hammer.durability == hammer.item.max_durability, "air does not wear a hammer")


func test_reach_is_the_same_in_every_direction() -> void:
	var player := _armed_player(&"steel_pipe")
	var reach := _numbers(&"steel_pipe").reach
	for facing in Facing.COUNT:
		var direction := Facing.to_ground(facing)
		for beyond: bool in [false, true]:
			# The body has a radius of 0.25 m and counts from its edge.
			var zombie := _dummy(direction * (reach + (0.4 if beyond else 0.1)))
			await get_tree().physics_frame
			await get_tree().physics_frame
			var hit := player.melee.zombies_in_front(direction, reach, 60.0)
			check(hit.size() == int(not beyond), "%s, %s reach: %d hit" % [Facing.SUFFIXES[facing], "beyond" if beyond else "within", hit.size()])
			zombie.free()


func test_the_arc_and_the_number_of_targets() -> void:
	var player := _armed_player(&"steel_pipe")
	var near := _dummy(Vector2(0.7, 0))
	var middle := _dummy(Vector2(0.9, 0.3))
	var far := _dummy(Vector2(1.2, -0.3))
	var behind := _dummy(Vector2(-0.7, 0))
	await seconds(0.1)
	player.melee.strike(Vector2.RIGHT)
	check(near.health.current < 100.0 and middle.health.current < 100.0, "the two closest are hit")
	check(far.health.current == 100.0, "a pipe hits two at most")
	check(behind.health.current == 100.0, "nobody is hit behind the back")


func test_no_blows_through_walls() -> void:
	var player := _armed_player(&"axe")
	var zombie := _dummy(Vector2(1.0, 0))
	add_wall(Iso.ground_box(Vector2(0.1, 3.0), Vector2(0.5, 0)))
	await seconds(0.1)
	player.melee.strike(Vector2.RIGHT)
	check(zombie.health.current == 100.0, "hit through a wall")


func test_auto_aim_picks_the_closest_threat() -> void:
	var player := _armed_player(&"kitchen_knife")
	var zombie := _dummy(Vector2(-0.8, 0.3))
	await seconds(0.1)
	key(KEY_SPACE, true)
	await seconds(0.3)
	key(KEY_SPACE, false)
	check(zombie.health.current < 100.0, "the space bar turns towards it")


## Whoever plays with a finger or the space bar relies on this in every fight.
func test_auto_aim_leaves_walls_alone() -> void:
	var player := _armed_player(&"hammer")
	add_wall(PackedVector2Array([Vector2(0.35, -0.8), Vector2(0.45, -0.8), Vector2(0.45, 0.8), Vector2(0.35, 0.8)].map(Iso.to_screen)))
	var hidden := _dummy(Vector2(0.6, 0.0))
	var free := _dummy(Vector2(-0.9, 0.0))
	await seconds(0.1)
	player.try_attack()
	await seconds(0.9)
	check(free.health.current < 100.0 and hidden.health.current == 100.0, "not the closer one behind the wall")


func test_empty_hands_punch_and_everybody_can_shove() -> void:
	var player := add_player()
	await seconds(0.1)
	for case: Array in [[KEY_SPACE, Player.State.ATTACK, &"jab"], [KEY_Q, Player.State.SHOVE, &"shove"]]:
		key(case[0], true)
		await get_tree().physics_frame
		await get_tree().physics_frame
		key(case[0], false)
		check(player.state == case[1] and player.animator.action == case[2], "empty hands: %s" % player.animator.action)
		await seconds(0.8)
	player.inventory.grid.add(ItemDatabase.make(&"axe"))
	player.inventory.equip(player.inventory.grid.stacks[0])
	var zombie := _dummy(Vector2(0.9, 0))
	await seconds(0.1)
	key(KEY_Q, true)
	await seconds(0.25)
	key(KEY_Q, false)
	check(player.state == Player.State.SHOVE, "Q shoves with an axe in hand")
	check(zombie.state_id == &"stagger" and zombie.health.current == 100.0, "a shove does not wound")


func test_the_weapon_breaks() -> void:
	var player := _armed_player(&"wooden_plank")
	var plank := player.inventory.get_equipped(ItemDefinition.Slot.HAND)
	plank.durability = 1.0
	var broken: Array[StringName] = []
	player.melee.weapon_broke.connect(func(item: ItemDefinition) -> void: broken.append(item.id))
	var zombie := _dummy(Vector2(0.8, 0))
	await seconds(0.1)
	player.try_attack(Vector2.RIGHT)
	await seconds(1.0)
	check(zombie.health.current < 100.0, "the last blow still counts")
	check(broken == [&"wooden_plank"] and player.inventory.equipment.is_empty(), "then it is gone: %s" % [broken])
	check(player.state == Player.State.MOVE, "and the player is not stuck in the swing")


func test_exhausted_people_cannot_swing() -> void:
	var player := _armed_player(&"axe")
	player.stamina.spend(1000.0)
	check(not player.try_attack(Vector2.RIGHT), "no strength left")


func test_the_weapon_is_drawn_in_step_with_the_body() -> void:
	var player := add_player()
	var held := player.get_node(^"Animator/HeldItem") as HeldItemSprite
	check(not held.visible, "empty hands")
	player.inventory.grid.add(ItemDatabase.make(&"crowbar"))
	player.inventory.equip(player.inventory.grid.stacks[0])
	key(KEY_D, true)
	var wrong := 0
	for i in 90:
		if i == 45:
			player.try_attack(Vector2.LEFT)
		await get_tree().physics_frame
		await get_tree().process_frame
		if not held.visible or held.animation != player.animator.animation or held.frame != player.animator.frame:
			wrong += 1
	key(KEY_D, false)
	check(wrong == 0, "%d of 90 frames out of step" % wrong)
	player.health.take_damage(500.0)
	await seconds(0.1)
	check(not held.visible, "the dead let go")


# --- balance and rhythm ----------------------------------------------------------------------------

func test_shoves_knock_down() -> void:
	var player := add_player()
	var zombie := add_zombie(Iso.to_screen(Vector2(0.8, 0)), Vector2.LEFT)
	await seconds(0.1)
	var shoves := 0
	while not zombie.is_down() and shoves < 8:
		zombie.global_position = Iso.to_screen(Vector2(0.8, 0))
		check(player.try_shove(Vector2.RIGHT), "shove %d" % shoves)
		shoves += 1
		await seconds(player.config.shove_total_time + 0.02)
	check(shoves == 3, "falls at the third shove, not %d" % shoves)
	check(player.stamina.current > 40.0 and player.stamina.current < 65.0, "at a price: %.0f stamina left" % player.stamina.current)
	check(zombie.health.current == 100.0 and zombie.collision_layer == CollisionLayers.DOWNED, "unhurt, on the ground")
	# One can step over it, and it does nothing in the meantime.
	var health := player.health.current
	player.global_position = zombie.global_position
	await seconds(1.0)
	check(player.health.current == health and zombie.is_down(), "harmless while it lies there")
	var took := await wait_for(func() -> bool: return not zombie.is_down(), 4.0)
	check(took > 0.0 and zombie.state_id in Zombie.HUNTING, "gets up and goes on: %s" % zombie.state_id)
	check(zombie.balance == zombie.config.balance and zombie.collision_layer == CollisionLayers.ZOMBIE, "steady again")


func test_balance_comes_back() -> void:
	var player := add_player()
	var zombie := add_zombie(Iso.to_screen(Vector2(-30, 0)), Vector2.LEFT)
	await seconds(0.1)
	zombie.receive_shove(Vector2.LEFT, 80.0)
	check(zombie.state_id == &"stagger", "staggers")
	await seconds(1.0)
	check(zombie.balance == 20.0, "not at once: %.0f" % zombie.balance)
	await seconds(5.0)
	check(zombie.balance == 100.0, "but soon: %.0f" % zombie.balance)
	assert(player != null)


func test_blows_on_the_ground_count_more() -> void:
	var player := _armed_player(&"hammer")
	var zombie := add_zombie(Iso.to_screen(Vector2(0.9, 0)), Vector2.LEFT)
	zombie.health.maximum = 1000.0
	zombie.health.current = 1000.0
	await seconds(0.1)
	zombie.receive_shove(Vector2.ZERO, 200.0)
	check(zombie.is_down(), "down")
	var weapon := _numbers(&"hammer")
	var least := INF
	for _i in 3:
		var before := zombie.health.current
		player.try_attack(Vector2.RIGHT)
		await seconds(weapon.total_time + PlayerStrikes.IMPACT_SECONDS + 0.05)
		least = minf(least, before - zombie.health.current)
	check(least >= weapon.damage_min * Damage.DOWNED_FACTOR - 0.01, "at least %.0f" % least)
	check(zombie.is_down(), "a blow does not make it stagger to its feet")
	zombie.health.current = 1.0
	player.try_attack(Vector2.RIGHT)
	await seconds(0.4)
	var corpse := get_tree().get_first_node_in_group(&"corpses") as Corpse
	check(corpse != null and not corpse.animator.is_playing(), "it dies where it lies, without falling again")


## A knife is quick but does not stop anybody.
func test_light_weapons_do_not_stop_a_lunge() -> void:
	add_player(Iso.to_screen(Vector2(40, 0)))
	for case: Array in [[&"kitchen_knife", &"attack"], [&"hammer", &"stagger"]]:
		var weapon := _numbers(case[0])
		var zombie := add_zombie(Vector2.ZERO, Vector2.RIGHT)
		await seconds(0.05)
		zombie.change_state(&"attack")
		zombie.receive_hit(10.0, Vector2.LEFT, weapon.stagger_time, null, weapon.impact)
		check(zombie.state_id == case[1], "%s: %s" % [case[0], zombie.state_id])
		zombie.free()


func test_a_click_a_moment_too_early_is_not_lost() -> void:
	var player := _armed_player(&"hammer")
	var weapon := _numbers(&"hammer")
	await seconds(0.1)
	for case: Array in [[weapon.total_time - 0.1, true], [0.1, false]]:
		player.stamina.current = 100.0
		player.try_attack(Vector2.RIGHT)
		await seconds(case[0])
		check(not player.try_attack(Vector2.LEFT) and player.facing == Facing.E, "still busy with the first")
		await seconds(weapon.total_time - case[0] + 0.12)
		check((player.state == Player.State.ATTACK) == case[1], "clicked after %.2f s: %s" % [case[0], Player.State.find_key(player.state)])
		if case[1]:
			check(player.facing == Facing.W, "strikes where the second click pointed")
		await seconds(1.0)
		check(player.state == Player.State.MOVE, "and only once")


## Clicking like mad is not faster than clicking in time.
func test_hammering_the_button_gains_nothing() -> void:
	var player := _armed_player(&"crowbar")
	await seconds(0.1)
	var swings := [0]
	player.melee.swept.connect(func(_direction: Vector2, _reach: float, _angle: float, _has_hit: bool, _is_back: bool) -> void: swings[0] += 1)
	for _i in 120:
		player.stamina.current = 100.0
		player.try_attack(Vector2.RIGHT)
		await get_tree().physics_frame
	check(120 / 60.0 / _numbers(&"crowbar").total_time + 1.0 >= swings[0], "%d swings in two seconds" % swings[0])


func test_tired_arms_are_slow() -> void:
	check_near(Damage.swing_time_factor(1.0), 1.0, 0.001, "fresh")
	check_near(Damage.swing_time_factor(0.5), 1.0, 0.001, "half")
	check_near(Damage.swing_time_factor(0.0), 1.35, 0.001, "worn out")
	var player := _armed_player(&"hammer")
	var weapon := _numbers(&"hammer")
	await seconds(0.1)
	var took := {}
	for energy: float in [100.0, 12.0]:
		player.stamina.current = energy
		check(player.try_attack(Vector2.RIGHT), "swings")
		took[energy] = await wait_for(func() -> bool: return player.state == Player.State.MOVE, 3.0)
	check_near(took[100.0], weapon.total_time, 0.04, "fresh")
	check(took[12.0] > weapon.total_time * 1.2, "tired: %.2f s" % took[12.0])


func test_a_blow_that_lands_is_felt() -> void:
	var main := await start_game()
	await remove_zombies(main)
	put(main.player, Vector2(20, 20.6))
	main.player.inventory.grid.add(ItemDatabase.make(&"hammer"))
	main.player.inventory.equip(main.player.inventory.grid.stacks.back())
	main.camera.snap_to_target()
	await seconds(0.3)
	var moved := [Vector2.ZERO, 0]
	var watch := func(duration: float) -> void:
		moved[0] = Vector2.ZERO
		moved[1] = 0
		for _i in int(duration * 60):
			await get_tree().process_frame
			if main.camera.offset != Vector2.ZERO:
				moved[0] = main.camera.offset
				moved[1] += 1
	main.player.try_attack(Vector2.RIGHT)
	await watch.call(0.8)
	check(moved[1] == 0, "a miss shakes nothing")
	var zombie := main.spawn_zombie(main.player.global_position + Iso.to_screen(Vector2(0.9, 0)), ZombieConfig.find(&"walker"))
	zombie.set_physics_process(false)
	main.player.try_attack(Vector2.RIGHT)
	await watch.call(0.8)
	check(moved[1] > 2 and moved[0] == (moved[0] as Vector2).round(), "a hit does, by whole pixels: %s" % [moved])
	check(main.camera.offset == Vector2.ZERO, "and only for a moment")
	zombie.free()
	main.player.stamina.current = 3.0
	var bar := main.hud.get_node(^"%Stamina") as StatBar
	check(not main.player.try_attack(Vector2.RIGHT) and bar.is_blinking(), "too tired: the bar says so")


func test_a_worn_weapon_warns_once() -> void:
	var player := _armed_player(&"steel_pipe")
	var pipe := player.inventory.get_equipped(ItemDefinition.Slot.HAND)
	pipe.durability = pipe.item.max_durability * MeleeComponent.WORN_AT + 1.0
	var warned := [0]
	player.melee.weapon_worn.connect(func(_item: ItemDefinition) -> void: warned[0] += 1)
	for i in 4:
		player.melee.wear()
	check(warned[0] == 1, "warned %d times" % warned[0])


## A noise that everybody hears is the price of every blow that lands.
func test_a_fight_is_heard() -> void:
	var player := _armed_player(&"frying_pan")
	var zombie := _dummy(Vector2(0.8, 0))
	var listener := add_zombie(Iso.to_screen(Vector2(-7, 0)), Vector2.LEFT)
	await seconds(0.1)
	player.try_attack(Vector2.RIGHT)
	await seconds(0.5)
	check(zombie.health.current < 100.0, "hit")
	check(listener.state_id in [&"listen", &"search", &"chase"], "7 m away: %s" % listener.state_id)
	for _blow in 3:
		if is_instance_valid(zombie) and listener.state_id == &"listen":
			zombie.global_position = Iso.to_screen(Vector2(0.8, 0))
			zombie.health.current = zombie.health.maximum          # whoever falls early makes no more noise
			player.melee.strike(Vector2.RIGHT)
			await seconds(0.4)
	check(listener.state_id in [&"search", &"chase"], "and it goes on: %s" % listener.state_id)


# --- zombies ----------------------------------------------------------------------------------------

func test_a_zombie_dies_and_leaves_a_corpse() -> void:
	var player := _armed_player(&"axe")
	var zombie := add_zombie(Iso.to_screen(Vector2(0.9, 0)), Vector2.LEFT)
	zombie.entity_id = &"walker@1.00,1.00"
	var at := zombie.global_position
	var fell := at
	var blows := 0
	while is_instance_valid(zombie) and blows < 10:
		player.stamina.current = 100.0
		zombie.global_position = at
		await seconds(0.05)
		fell = zombie.global_position
		player.melee.strike(Vector2.RIGHT)
		blows += 1
		await get_tree().process_frame
		await get_tree().process_frame
	check(blows >= 1 and blows <= 3, "an axe needs %d blows" % blows)
	check(get_tree().get_node_count_in_group(&"zombies") == 0, "gone from the living dead")
	var corpses := get_tree().get_nodes_in_group(&"corpses")
	check(corpses.size() == 1, "one corpse")
	var corpse := corpses[0] as Corpse
	check(corpse.global_position.distance_to(fell) < 0.1, "lies where it fell")
	check(EntityId.of(corpse.container) == "corpse:walker@1.00,1.00", "ID: " + EntityId.of(corpse.container))
	await seconds(1.0)
	check(corpse.animator.animation == &"death_w" and corpse.animator.frame == 5, "falls over and stays down")
	check(player.interactor.focus == corpse.container, "can be searched")


func test_zombies_take_more_with_the_toughness_setting() -> void:
	SandboxSettings.active.zombie_toughness = 1.5
	var zombie := add_zombie(Vector2.ZERO, Vector2.RIGHT)
	check_near(zombie.health.current, 150.0, 0.01, "health")


func test_a_struck_zombie_turns_on_the_attacker() -> void:
	var player := _armed_player(&"kitchen_knife")
	var zombie := add_zombie(Iso.to_screen(Vector2(0.9, 0)), Vector2.RIGHT)     # looks away
	await seconds(0.05)
	player.melee.strike(Vector2.RIGHT)
	check(zombie.state_id == &"stagger", "staggers")
	await seconds(0.7)
	check(zombie.state_id in [&"chase", &"attack"], "then attacks: %s" % zombie.state_id)


func test_clothes_soften_a_bite() -> void:
	var player := add_player()
	player.inventory.grid.add(ItemDatabase.make(&"winter_deel"))
	player.inventory.equip(player.inventory.grid.stacks[0])
	player.receive_hit(10.0, player)
	check_near(player.health.current, 100.0 - 7.8, 0.01, "22 % absorbed")


# --- doors --------------------------------------------------------------------------------------------

func _door(main: Main, tile: Vector2) -> Door:
	for door: Door in main.district.find_children("*", "Door", true, false):
		if Iso.distance(door.get_centre(), Iso.tile_to_screen(tile)) < 1.0:
			return door
	return null


func test_breaking_a_door_open() -> void:
	var main := await start_game()
	await remove_zombies(main)
	var door := _door(main, Vector2(4.5, 7.0))              # kitchen of the left flat
	check(door != null and door.health.maximum < 200.0, "a wooden door")
	put(main.player, Vector2(4.5, 7.6))
	main.player.inventory.load_dict({})
	main.player.inventory.grid.add(ItemDatabase.make(&"axe"))
	main.player.inventory.equip(main.player.inventory.grid.stacks[0])
	await seconds(0.2)
	var towards := Iso.direction(main.player.global_position, door.get_centre())
	main.player.melee.strike(towards)
	check(door.health.current < door.health.maximum and not door.is_broken, "takes damage")
	main.player.melee.strike(towards)
	check((door.get_node(^"Damaged") as CanvasItem).visible and not (door.get_node(^"Closed") as CanvasItem).visible, "looks battered")
	check(not door.is_open and door.set_open(true) and door.set_open(false), "but still opens and closes")
	main.player.melee.strike(towards)
	check(door.is_broken, "gives way after three blows")
	check(main.player.inventory.get_equipped(ItemDefinition.Slot.HAND).durability == 77.0, "each blow wears the axe")
	check((door.get_node(^"Broken") as CanvasItem).visible and not (door.get_node(^"Damaged") as CanvasItem).visible, "lies in pieces")
	check(not door.set_open(false), "cannot be closed again")
	await seconds(0.3)
	check(main.player.interactor.focus == null or main.player.interactor.focus.get_parent() != door, "nothing left to use")
	key(KEY_W, true)
	key(KEY_D, true)
	await seconds(1.0)
	key(KEY_W, false)
	key(KEY_D, false)
	check(Iso.screen_to_tile(main.player.global_position).y < 7.0, "and the way is free")


func test_steel_doors_hold_much_longer() -> void:
	var main := await start_game()
	await remove_zombies(main)
	var wood := _door(main, Vector2(4.5, 7.0))
	var steel := _door(main, Vector2(9.5, 10.0))
	check(steel.health.maximum >= wood.health.maximum * 4.0, "steel %d, wood %d" % [steel.health.maximum, wood.health.maximum])


func test_an_open_door_is_not_in_the_way_of_a_blow() -> void:
	var main := await start_game()
	await remove_zombies(main)
	var door := _door(main, Vector2(4.5, 7.0))
	door.set_open(true)
	door.receive_hit(50.0, main.player)
	check(door.health.current == door.health.maximum, "an open door takes no damage")


func test_zombies_break_down_a_door_when_they_saw_you() -> void:
	var main := await start_game()
	await remove_zombies(main)
	var door := _door(main, Vector2(4.5, 7.0))
	door.health.current = 20.0
	put(main.player, Vector2(4.5, 6.2))
	var zombie := main.spawn_zombie(Iso.tile_to_screen(Vector2(4.5, 7.9)), load("res://entities/zombie/walker.tres") as ZombieConfig)
	await seconds(0.2)
	zombie.perception.alert(main.player.global_position)       # it saw the player slip through
	zombie.change_state(&"chase")
	var took := await wait_for(func() -> bool: return zombie.state_id == &"bash", 6.0)
	check(took > 0.0, "starts hammering on the door (%s)" % zombie.state_id)
	took = await wait_for(func() -> bool: return door.is_broken, 8.0)
	check(took > 1.5, "it takes a few blows: %.1f s" % took)
	took = await wait_for(func() -> bool: return main.player.health.current < 100.0, 10.0)
	check(took > 0.0, "then comes for the player")


func test_zombies_give_up_on_a_strong_door() -> void:
	var main := await start_game()
	await remove_zombies(main)
	var door := _door(main, Vector2(9.5, 10.0))
	put(main.player, Vector2(9.5, 8.6))
	var zombie := main.spawn_zombie(Iso.tile_to_screen(Vector2(9.5, 10.8)), load("res://entities/zombie/walker.tres") as ZombieConfig)
	await seconds(0.2)
	zombie.perception.alert(main.player.global_position)
	zombie.change_state(&"chase")
	await wait_for(func() -> bool: return zombie.state_id == &"bash", 6.0)
	var took := await wait_for(func() -> bool: return zombie.state_id == &"roam", 30.0)
	check(took > 20.0, "keeps at it for a while, then gives up (%.1f s, %s)" % [took, zombie.state_id])
	check(not door.is_broken and door.health.current < door.health.maximum, "the steel door is dented but holds")
	check(not zombie.perception.is_sure, "and forgets why it came")


# --- display ----------------------------------------------------------------------------------------------

func test_hud_and_touch_show_the_weapon() -> void:
	var main := await start_game()
	await remove_zombies(main)
	main.set_touch_mode(true)
	var row := main.hud.get_node(^"%Weapon") as Control
	var shove := main.touch_controls.get_node(^"Safe/Shove") as TouchActionButton
	var attack := main.touch_controls.get_node(^"Safe/Attack") as TouchActionButton
	check(not row.visible and attack.icon == TouchControls.ICON_PUNCH, "empty hands: a fist on the button")
	main.player.inventory.grid.add(ItemDatabase.make(&"hammer", 1, 0.5))
	main.player.inventory.equip(main.player.inventory.grid.stacks[-1])
	check(row.visible and (main.hud.get_node(^"%WeaponName") as Label).text == "Hammer", "name on the HUD")
	check(attack.icon == TouchControls.ICON_ATTACK and shove.visible, "a weapon on the button")
	put(main.player, Vector2(20, 20.6))
	await seconds(0.1)
	touch(0, shove.get_global_rect().get_center(), true)
	await get_tree().physics_frame
	await get_tree().physics_frame
	check(main.player.state == Player.State.SHOVE, "shoves by touch")
	touch(0, shove.get_global_rect().get_center(), false)
	await seconds(0.8)
	touch(0, attack.get_global_rect().get_center(), true)
	await get_tree().physics_frame
	await get_tree().physics_frame
	touch(0, attack.get_global_rect().get_center(), false)
	check(main.player.state == Player.State.ATTACK, "strikes by touch")
	main.player.inventory.get_equipped(ItemDefinition.Slot.HAND).durability = 1.0
	var zombie := main.spawn_zombie(main.player.global_position + Iso.to_screen(Vector2(0.8, 0)), load("res://entities/zombie/walker.tres") as ZombieConfig)
	zombie.set_physics_process(false)
	await seconds(0.1)
	main.player.melee.strike(Vector2.RIGHT)
	check(main.notices.get_toast() == "Hammer broke", "toast: " + main.notices.get_toast())
	check(not row.visible and attack.icon == TouchControls.ICON_PUNCH, "back to empty hands")


func test_the_way_of_a_blow_is_seen() -> void:
	var player := _armed_player(&"crowbar")
	var weapon := _numbers(&"crowbar")
	var arc := player.get_node(^"SwingArc") as SwingArc
	var seen: Array = []
	player.melee.swept.connect(func(_direction: Vector2, reach_m: float, _angle: float, has_hit: bool, _is_back: bool) -> void: seen.append([reach_m, has_hit]))
	await seconds(0.1)
	player.try_attack(Vector2.RIGHT)
	await seconds(weapon.hit_time - 0.1)
	check(seen.is_empty() and not arc.is_showing(), "not before it lands")
	await wait_for(func() -> bool: return arc.is_showing(), 0.3)
	check(seen == [[weapon.reach, false]] and arc.is_showing(), "a blow at nothing: %s" % [seen])
	await seconds(1.2)
	check(not arc.is_showing(), "gone again")
	seen.clear()
	_dummy(Vector2(1.0, 0.0))
	await seconds(0.1)
	player.try_attack(Vector2.RIGHT)
	await seconds(1.2)
	check(seen == [[weapon.reach, true]], "one that lands: %s" % [seen])
	seen.clear()
	player.try_shove(Vector2.LEFT)
	await seconds(0.6)
	check(seen == [[player.config.shove_reach, false]], "shoves too: %s" % [seen])


func test_gasping_for_breath() -> void:
	var player := add_player()
	var heard: Array[StringName] = []
	var listen := func(event: SoundEvent, _at: Vector2) -> void: heard.append(event.id)
	Sounds.listener = player
	Sounds.played.connect(listen)
	await seconds(1.0)
	check(&"pant" not in heard, "calm")
	player.stamina.spend(1000.0)
	await seconds(0.5)
	check(&"pant" in heard, "out of breath: %s" % [heard])
	Sounds.played.disconnect(listen)
	var breath := player.get_node(^"Breath") as Breath
	player.body_temperature.air = 20.0
	check(not breath.is_visible_in_air(), "no clouds in a warm room")
	player.body_temperature.air = -10.0
	check(breath.is_visible_in_air(), "but in the frost")
