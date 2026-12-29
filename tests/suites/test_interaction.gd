extends TestSuite
## Getting a hand to things: turning, the last step, the moment of contact, what puts an end
## to it, and which side of a door one is on.

const SHOP := Vector2(27, 10)
## Front door of the apartment block.
const FRONT_DOOR := Vector2(9.5, 10.0)

var _touched: Array[Interactable] = []
var _refused: Array[Interactable] = []


func before_each() -> void:
	super()
	_touched.clear()
	_refused.clear()


# --- everything there is ----------------------------------------------------------------------

## From the nearest place one can stand, as somebody would who walked up to it.
func test_everything_in_the_district_can_be_used() -> void:
	var main := await _start()
	var player := main.player
	var map := player.get_world_2d().navigation_map
	for door: Door in get_tree().get_nodes_in_group(&"doors"):
		door.unlock()
		door.set_open(true)
	var number := 0
	var hidden: Array[String] = []
	var slowest := 0.0
	for thing: Interactable in main.district.find_children("*", "Interactable", true, false):
		if thing is WindowView or thing is DoorHandle or thing == main.sister.interactable or not thing.enabled or not thing.is_possible():
			continue
		number += 1
		var name_of := "%s %s" % [EntityId.of(thing), thing.get_prompt()]
		player.global_position = stand_before(thing)
		player.motion.stop()
		player.face(-Iso.direction(player.global_position, thing.global_position))       # his back to it
		player.interactor.look = Iso.direction(player.global_position, thing.global_position)
		await seconds(0.05)
		player.interactor.refresh()
		if player.interactor.focus != thing:
			hidden.append(name_of)                # something else is meant from here
			continue
		var from := player.global_position
		_touched.clear()
		player.try_interact()
		var took := await wait_for(func() -> bool: return player.state != Player.State.INTERACT, 4.0)
		slowest = maxf(slowest, took)
		check(_touched == [thing], "a hand gets to %s" % name_of)
		check(Iso.distance(from, player.global_position) < 1.6, "in a step or two: %s, %.1f m" % [name_of, Iso.distance(from, player.global_position)])
		var look := Iso.direction(player.global_position, thing.get_look_point(player.global_position))
		check(look.is_zero_approx() or absf(player.motion.heading.angle_to(look)) < deg_to_rad(45.0), "facing it: " + name_of)
		var at := player.global_position
		check(thing.is_within_arm(at) or Iso.distance(at, thing.get_handle(at)) <= PlayerInteraction.STRETCH_M, "within reach: " + name_of)
		player.interaction.stop()
		main._close_panels()
		main.note_panel.close()
		main.inventory_screen.close()
	check(number > 130, "%d things" % number)
	check(hidden.size() <= 1, "all of them are meant when one stands before them: %s" % [hidden])
	check(slowest < 1.6, "none of them takes long: %.2f s" % slowest)


## From both sides, opening and closing.
func test_every_door_works_from_both_sides() -> void:
	var main := await _start()
	var player := main.player
	var map := player.get_world_2d().navigation_map
	var number := 0
	main.sister.process_mode = Node.PROCESS_MODE_DISABLED       # she uses them as well
	for door: Door in get_tree().get_nodes_in_group(&"doors"):
		if door.is_broken or door.is_sealed:
			continue
		door.unlock()
		for side: float in [1.0, -1.0]:
			var across := Vector2(0, 0.6 * side) if door.axis == "n" else Vector2(0.6 * side, 0)
			var tile := Iso.screen_to_tile(door.get_centre()) + across
			var stand := NavigationServer2D.map_get_closest_point(map, Iso.tile_to_screen(tile))
			if Iso.distance(stand, Iso.tile_to_screen(tile)) > 0.4:
				continue
			number += 1
			for open: bool in [true, false]:
				door.set_open(not open)
				player.global_position = stand
				player.motion.stop()
				player.face(Iso.direction(stand, door.get_centre()))
				player.interactor.look = player.motion.heading
				await seconds(0.15)
				player.interactor.refresh()
				var what := "%s, side %d" % [door.entity_id, side]
				check(player.interactor.focus == door.get_node(^"Interactable"), "%s is meant" % what)
				await use(player)
				check(door.is_open == open, "%s %s" % [what, "opens" if open else "closes"])
				check(signf(_across(door, player.global_position)) == side, "%s: and stays on this side" % what)
	check(number > 40, "%d sides of doors" % number)


# --- the way there ----------------------------------------------------------------------------------

func test_no_step_without_need() -> void:
	var main := await _start()
	var player := main.player
	put(player, Vector2(3.4, 5.0))
	player.face(Vector2(0, -1))
	player.interactor.look = Vector2(0, -1)
	await seconds(0.2)
	var fridge := player.interactor.focus
	check(fridge is LootContainer, "in front of the fridge")
	var from := player.global_position
	await use(player)
	check(Iso.distance(from, player.global_position) < 0.05, "stays where he is: %.2f m" % Iso.distance(from, player.global_position))


func test_he_steps_closer_and_turns() -> void:
	var main := await _start()
	var player := main.player
	put(player, Vector2(3.6, 5.7))
	player.face(Vector2(0, 1))
	player.interactor.look = Iso.direction(player.global_position, Iso.tile_to_screen(Vector2(3.4, 4.3)))
	await seconds(0.2)
	var fridge := player.interactor.focus as LootContainer
	check(fridge != null, "within sight")
	if fridge == null:
		return
	check(not fridge.is_within_arm(player.global_position), "but not within reach")
	var fastest := 0.0
	var largest_turn := 0.0
	var before := player.motion.heading
	player.try_interact()
	for _i in 180:
		if player.state != Player.State.INTERACT:
			break
		await get_tree().physics_frame
		fastest = maxf(fastest, player.ground_velocity.length())
		largest_turn = maxf(largest_turn, absf(before.angle_to(player.motion.heading)))
		before = player.motion.heading
	check(_touched == [fridge] and fridge.is_within_arm(player.global_position), "he is there")
	check(fastest > 0.5 and fastest <= player.config.run_speed, "on foot: %.1f m/s" % fastest)
	check(largest_turn < deg_to_rad(20.0), "without spinning round: %.0f degrees in a frame" % rad_to_deg(largest_turn))


func test_something_in_the_way() -> void:
	var player := add_player()
	var thing := _thing(Vector2(1.45, 0), player)
	var fence := PackedVector2Array()
	for corner: Vector2 in [Vector2(0.4, -4), Vector2(0.6, -4), Vector2(0.6, 4), Vector2(0.4, 4)]:
		fence.append(Iso.to_screen(corner))
	add_wall(fence, CollisionLayers.WORLD)        # low, one sees over it
	thing.arm_m = 0.4
	var notices: Array[String] = []
	player.noticed.connect(func(key_name: String) -> void: notices.append(key_name))
	await seconds(0.2)
	check(player.interactor.focus == thing, "in sight")
	player.try_interact()
	var took := await wait_for(func() -> bool: return player.state != Player.State.INTERACT, 5.0)
	check(took > 0.0 and took < 3.0, "gives up after %.1f s" % took)
	check(_touched.is_empty() and _refused == [thing] and notices == ["NOTICE_OUT_OF_REACH"], "and says why: %s" % [notices])
	check(player.state == Player.State.MOVE, "free again")


func test_walking_on_ends_the_approach() -> void:
	var player := add_player()
	var thing := _thing(Vector2(1.45, 0), player)
	thing.arm_m = 0.4
	await seconds(0.2)
	player.try_interact()
	await seconds(0.1)
	check(player.state == Player.State.INTERACT, "on the way")
	key(KEY_A, true)
	await seconds(0.3)
	check(player.state == Player.State.MOVE and _touched.is_empty() and player.ground_velocity.x < -0.5, "somewhere else instead")
	key(KEY_A, false)
	for action: StringName in [&"try_attack", &"try_shove", &"try_dodge"]:
		await seconds(1.2)
		player.global_position = Vector2.ZERO
		player.motion.stop()
		player.interactor.look = Vector2.RIGHT
		await seconds(0.2)
		check(player.try_interact(), "again")
		await seconds(0.05)
		check(player.call(action), "%s comes first" % action)
		await seconds(0.1)
		check(_touched.is_empty() and not player.interaction.is_active(), "and the other thing is forgotten")


func test_keys_that_are_already_down() -> void:
	var player := add_player()
	var thing := _thing(Vector2(1.6, 0), player)
	thing.gesture = &"push"
	key(KEY_D, true)
	await wait_for(func() -> bool: return player.interactor.focus == thing, 1.0)
	player.try_interact()
	await wait_for(func() -> bool: return not _touched.is_empty(), 2.0)
	check(_touched == [thing], "do not get in the way")
	await seconds(0.25)
	check(player.ground_velocity.x > 1.0, "and take him on afterwards: %.1f m/s" % player.ground_velocity.x)
	key(KEY_D, false)


func test_the_body_shows_it() -> void:
	var player := add_player()
	var thing := _thing(Vector2(0.6, 0), player)
	player.face(Vector2.RIGHT)
	for gesture: StringName in [&"push", &"pull", &"take", &"low_reach", &"look", &"peer", &"search", &"search_low", &"kneel"]:
		thing.gesture = gesture
		await seconds(0.3)
		player.try_interact()
		var shown: Array[StringName] = []
		for _i in 40:
			if player.animator.action not in shown:
				shown.append(player.animator.action)
			await get_tree().physics_frame
		var is_posture := PlayerAnimation.LEADS.has(gesture)
		check((PlayerAnimation.LEADS[gesture] if is_posture else gesture) in shown, "%s: %s" % [gesture, shown])
		player.interaction.drop()
		await seconds(0.4)
		check(player.animator.action == &"idle", "and back: %s" % player.animator.action)
	player.set_crouching(true)
	thing.gesture = &"push"
	await seconds(0.3)
	player.try_interact()
	await seconds(0.1)
	check(player.animator.action == &"low_reach" and player.is_crouching, "who sneaks stays down: %s" % player.animator.action)


# --- searching ------------------------------------------------------------------------------------------

func test_searching_takes_a_moment_and_can_be_stopped() -> void:
	var main := await _start()
	var player := main.player
	var fridge := await _at_the_fridge(main)
	var prop := fridge.get_parent() as Prop
	check(not prop.is_open, "nobody has been at it")
	await use(player)
	check(player.task.is_busy() and player.animation._posture == &"search", "at it")
	check(prop.is_open, "with its door open")
	await seconds(0.3)
	key(KEY_S, true)
	key(KEY_D, true)
	await seconds(0.3)
	check(not player.task.is_busy() and not fridge.is_opened(), "walks off: nothing seen, nothing decided")
	check(not prop.is_open, "and it falls shut")
	key(KEY_S, false)
	key(KEY_D, false)
	for stop: StringName in [&"try_interact", &"try_attack", &"try_dodge", &"receive_hit"]:
		player.health.current = 100.0
		player.stamina.restore(100.0, false)
		await seconds(1.0)
		await _at_the_fridge(main)
		await use(player)
		await seconds(0.2)
		check(player.task.is_busy(), "again")
		if stop == &"receive_hit":
			player.receive_hit(1.0, null)
		else:
			player.call(stop)
		await seconds(0.1)
		check(not player.task.is_busy() and not fridge.is_opened(), "%s puts an end to it" % stop)
	await seconds(1.0)
	await _at_the_fridge(main)
	var opened: Array[LootContainer] = []
	player.container_opened.connect(func(what: LootContainer) -> void: opened.append(what))
	await use(player)
	await wait_for(func() -> bool: return not player.task.is_busy(), 3.0)
	check(opened == [fridge] and fridge.is_opened(), "once, at the end")
	var found := JSON.stringify(fridge.get_grid().to_array())
	check(player.interaction.is_active() and player.animation._posture == &"search", "he keeps his hands in it while it is open")
	main.inventory_screen.close()
	await seconds(0.3)
	check(not player.interaction.is_active(), "and lets go when it is closed")
	check(prop.is_open, "a stranger's fridge stays open: here somebody has been")
	var before := main.clock.minutes
	await use(player)
	check(opened.size() == 2 and not player.task.is_busy() and main.clock.minutes - before < 1.0, "what one knows is open at once")
	check(JSON.stringify(fridge.get_grid().to_array()) == found, "with the same things in it")


func test_furniture_shows_that_it_was_searched() -> void:
	var main := await _start()
	var kinds := {}
	for container: LootContainer in get_tree().get_nodes_in_group(&"containers"):
		var prop := container.get_parent() as Prop
		if prop == null or prop.open_picture == null:
			continue
		var kind := prop.scene_file_path.get_file().get_basename()
		if kinds.has(kind) or container.is_familiar:
			continue
		kinds[kind] = true
		var sliced := prop.get_node(^"Visual") as DepthSlicedSprite2D
		var before := [sliced.texture, sliced.origin] if sliced != null else [prop.get_node(^"Visual").texture, prop.get_node(^"Visual").offset]
		check(not prop.is_open, "%s: shut at first" % kind)
		var state := {items = []}
		container.load_state(state)
		var after := [sliced.texture, sliced.origin] if sliced != null else [prop.get_node(^"Visual").texture, prop.get_node(^"Visual").offset]
		check(prop.is_open and after[0] != before[0], "%s: open in a game in which it has been searched" % kind)
		prop.set_open(false)
		after = [sliced.texture, sliced.origin] if sliced != null else [prop.get_node(^"Visual").texture, prop.get_node(^"Visual").offset]
		check(after == before, "%s: and shut it is what it was" % kind)
	check(kinds.size() >= 14, "%d kinds of furniture, vehicles and sheds open" % kinds.size())
	var home := Home.find(main)
	var chests := 0
	for container: LootContainer in get_tree().get_nodes_in_group(&"containers"):
		var prop := container.get_parent() as Prop
		if not container.is_familiar or prop == null or prop.open_picture == null or not home.is_inside(prop.global_position):
			continue
		chests += 1
		container.get_grid()
		container.begin(main.player)
		check(prop.is_open, "at home as well")
		container.let_go(main.player)
		check(not prop.is_open, "but there one shuts it again")
	check(chests > 0, "%d of the family's" % chests)


func test_one_thing_or_a_heap() -> void:
	var main := await _start()
	var player := main.player
	put(player, Vector2(20, 20.6))
	player.inventory.load_dict({})
	var at := player.global_position + Iso.to_screen(Vector2(1.0, 0))
	main.item_drops.drop(ItemDatabase.make(&"bandage", 3), at)
	player.interactor.look = Vector2.RIGHT
	await seconds(0.3)
	check(player.interactor.focus.get_prompt() == "Pick up  Bandage  x3", player.interactor.focus.get_prompt())
	await use(player)
	await get_tree().process_frame
	check(player.inventory.grid.count_of(&"bandage") == 3 and not main.inventory_screen.visible, "straight into the bag")
	check(get_tree().get_node_count_in_group(&"ground_piles") == 0, "nothing is left")
	await seconds(0.5)
	main.item_drops.drop(ItemDatabase.make(&"bandage", 1), at)
	main.item_drops.drop(ItemDatabase.make(&"hammer"), at)
	await seconds(0.2)
	await use(player)
	check(main.inventory_screen.visible and main.inventory_screen.other.stacks.size() == 2, "a heap has to be looked through")
	main.inventory_screen.close()
	for pile in get_tree().get_nodes_in_group(&"ground_piles"):
		pile.queue_free()
	while player.inventory.grid.add(ItemDatabase.make(&"firewood")):
		pass
	main.item_drops.drop(ItemDatabase.make(&"firewood"), at)
	await seconds(0.4)
	await use(player)
	check(main.inventory_screen.visible, "and so has what does not fit")


# --- doors --------------------------------------------------------------------------------------------------

func test_which_way_the_hand_goes() -> void:
	var main := await _start()
	var player := main.player
	var door := await _at_the_front_door(main, 0.8)
	var handle := door.get_node(^"Interactable") as DoorHandle
	check(handle.get_gesture(player.global_position) == &"push", "in from outside")
	door.set_open(true)
	check(handle.get_gesture(player.global_position) == &"pull", "and shut behind one's back")
	put(player, FRONT_DOOR - Vector2(0, 0.8))
	check(handle.get_gesture(player.global_position) == &"push", "shut from inside")
	door.set_open(false)
	check(handle.get_gesture(player.global_position) == &"pull", "and open")


func test_out_of_the_doorway_before_it_closes() -> void:
	var main := await _start()
	var player := main.player
	var door := await _at_the_front_door(main, 0.8)
	for inwards: bool in [true, false]:
		door.set_open(true)
		put(player, FRONT_DOOR)
		player.motion.stop()
		player.face(Iso.direction(Iso.tile_to_screen(Vector2(0, 1)), Vector2.ZERO) * (1.0 if inwards else -1.0))
		player.interactor.look = player.motion.heading
		await seconds(0.3)
		await use(player)
		check(not door.is_open, "it closes")
		check((_across(door, player.global_position) < 0.0) == inwards, "and he is on the side he was heading for: %.2f m" % _across(door, player.global_position))
		check(not door.is_blocked(), "not in the frame")


func test_a_door_and_an_impatient_finger() -> void:
	var main := await _start()
	var player := main.player
	var door := await _at_the_front_door(main, 0.6)
	var changes: Array[bool] = []
	door.toggled.connect(func(is_open: bool) -> void: changes.append(is_open))
	for _i in 60:
		player.try_interact()
		await get_tree().physics_frame
	await seconds(0.4)
	check(changes.size() >= 2 and changes.size() <= 7, "%d times in a second" % changes.size())
	for i in changes.size():
		check(changes[i] == (i % 2 == 0), "one after the other")
	var leaf := door.get_node(^"Leaf") as StaticBody2D
	check((leaf.collision_layer == 0) == door.is_open, "and what one sees is what one bumps into")
	check((door.get_node(^"Open") as CanvasItem).visible == door.is_open and not (door.get_node(^"Half") as CanvasItem).visible, "at rest")


func test_through_the_door_without_stopping() -> void:
	var main := await _start()
	var player := main.player
	var took := {}
	for is_open: bool in [true, false]:
		var door := await _at_the_front_door(main, 1.6)
		door.set_open(is_open)
		await seconds(0.3)
		var start := Engine.get_physics_frames()
		key(KEY_W, true)
		key(KEY_D, true)
		if not is_open:
			await wait_for(func() -> bool: return player.interactor.focus == door.get_node(^"Interactable"), 1.0)
			await tap_key(KEY_E)
		await wait_for(func() -> bool: return _across(door, player.global_position) < -0.6, 4.0)
		took[is_open] = (Engine.get_physics_frames() - start) / 60.0
		check(door.is_open and _across(door, player.global_position) < -0.6, "inside")
		key(KEY_W, false)
		key(KEY_D, false)
		await seconds(0.5)
	print("        through an open door in %.2f s, opening it on the way %.2f s" % [took[true], took[false]])
	check(took[false] - took[true] < 0.4, "opening it costs hardly any time: %.2f s instead of %.2f" % [took[false], took[true]])


func test_somebody_in_the_doorway() -> void:
	var main := await _start()
	var player := main.player
	var door := await _at_the_front_door(main, 0.8)
	door.set_open(true)
	var body := CharacterBody2D.new()
	body.collision_layer = CollisionLayers.ZOMBIE
	var shape := CollisionShape2D.new()
	shape.shape = CircleShape2D.new()
	(shape.shape as CircleShape2D).radius = 6.0
	body.add_child(shape)
	body.position = Iso.tile_to_screen(FRONT_DOOR)
	add_child(body)
	await seconds(0.4)
	var handle := door.get_node(^"Interactable") as DoorHandle
	check(not handle.is_possible() and tr("DOOR_BLOCKED") in handle.get_prompt(), "says so before one tries: " + handle.get_prompt())
	await use(player)
	check(door.is_open and main.notices.get_toast() == tr("NOTICE_DOORWAY"), "and afterwards")
	body.free()
	await seconds(0.3)
	check(handle.is_possible(), "free again")


# --- windows ---------------------------------------------------------------------------------------------------

func test_looking_out_and_in() -> void:
	var main := await _start()
	var player := main.player
	var map := player.get_world_2d().navigation_map
	var number := 0
	for pane: WindowPane in get_tree().get_nodes_in_group(&"windows"):
		var view := _view_of(pane)
		var building := pane.get_parent().get_parent() as Building
		if view == null or building.is_closed:
			continue
		for side: float in [0.7, -0.7]:
			var stand := pane.get_centre() + Iso.to_screen((Vector2(-1, 1) if pane.axis == "n" else Vector2(1, 1)).normalized() * side)
			if Iso.distance(NavigationServer2D.map_get_closest_point(map, stand), stand) > 0.15:
				continue
			await _look_at(player, stand, pane.get_centre())
			if player.interactor.focus != view:
				continue                          # something more useful stands there
			number += 1
			var is_inside := building.contains(stand)
			check(view.get_action() == tr("ACTION_LOOK_OUTSIDE" if is_inside else "ACTION_LOOK_INSIDE"), "%s: %s" % [pane.entity_id, view.get_action()])
			await use(player)
			check(player.interaction.can_stop() and player.animation._posture == &"peer", "looking")
			check(is_inside == (main.camera.glance.length() > 1.0) and building.is_peeked != is_inside, "the picture shows it")
			check(not main.speech.get_text_of(player).is_empty(), "and he says what he sees")
			main.speech.clear()
			player.interaction.stop()
			check(main.camera.glance == Vector2.ZERO and not building.is_peeked, "as long as it lasts")
	check(number > 30, "%d sides of windows" % number)


func test_what_one_sees_through_a_window() -> void:
	var main := await _start()
	var player := main.player
	main.weather.set_type(WeatherType.find(&"clear"), 10.0, true)
	main.clock.minutes = 12.0 * 60.0
	await seconds(0.2)
	var window := await _find_window(main, true)
	check(window != null, "a window to look out of")
	if window == null:
		return
	var out := -window._get_side(player.global_position)
	check(window._describe(out, true) == "VIEW_OUT_NOBODY", "nobody: %s" % window._describe(out, true))
	add_zombie(window.global_position + Iso.to_screen(out * 6.0), Vector2.RIGHT, main.district.sorted)
	add_zombie(player.global_position - Iso.to_screen(out * 6.0), Vector2.RIGHT, main.district.sorted)       # behind him
	check(window._describe(out, true) == "VIEW_OUT_ONE", "one: %s" % window._describe(out, true))
	add_zombie(window.global_position + Iso.to_screen(out * 7.0), Vector2.RIGHT, main.district.sorted)
	check(window._describe(out, true) == "VIEW_OUT_SOME", "two: %s" % window._describe(out, true))
	add_zombie(window.global_position + Iso.to_screen(out * 1.5), Vector2.RIGHT, main.district.sorted)
	check(window._describe(out, true) == "VIEW_OUT_CLOSE", "right outside: %s" % window._describe(out, true))
	await remove_zombies(main)
	main.clock.minutes = 25.0 * 60.0
	await seconds(0.1)
	check(window._describe(out, true) == "VIEW_OUT_DARK", "at night: %s" % window._describe(out, true))
	main.clock.minutes = 36.0 * 60.0
	main.weather.set_type(WeatherType.find(&"snowstorm"), 10.0, true)
	await seconds(0.1)
	check(window._describe(out, true) == "VIEW_OUT_SNOW", "in a snowstorm: %s" % window._describe(out, true))


func test_the_window_is_let_go_of() -> void:
	var main := await _start()
	var player := main.player
	var window := await _find_window(main, true)
	if window == null:
		return
	await use(player)
	await seconds(1.0)
	check(player.interaction.is_active(), "for as long as he likes")
	check(main.camera.global_position.distance_to(player.global_position) > 20.0, "the picture has moved")
	await tap_key(KEY_E)
	check(not player.interaction.is_active(), "E is enough")
	await use(player)
	(window.get_parent() as WindowPane).board_up()
	await seconds(0.2)
	check(not player.interaction.is_active(), "nobody looks through planks")
	player.interactor.refresh()
	check(player.interactor.focus != window, "nor is that offered")


# --- on the screen ---------------------------------------------------------------------------------------------

func test_the_prompt() -> void:
	var main := await _start()
	var player := main.player
	var prompt := main.hud.get_node(^"%Prompt") as InteractionPrompt
	var words := func() -> Array: return prompt.find_children("*", "Label", true, false).filter(func(label: Label) -> bool: return label.is_visible_in_tree()).map(func(label: Label) -> String: return label.text)
	var fridge := await _at_the_fridge(main)
	await seconds(0.3)
	check(words.call() == ["E", "Search", "Refrigerator"], "what, and with which key: %s" % [words.call()])
	var picture := fridge.get_pictures()[0]
	check(picture.modulate.r > 1.1, "it stands out")
	await use(player)
	await seconds(0.1)
	check(words.call() == ["E", "Stop", "Refrigerator"], "the same key ends it: %s" % [words.call()])
	await tap_key(KEY_E)
	await _look_at(player, Iso.tile_to_screen(SHOP + Vector2(2.5, 2.6)), Iso.tile_to_screen(SHOP + Vector2(2.5, 2.0)))
	await seconds(0.3)
	check(is_equal_approx(picture.modulate.r, 1.0), "and not any more")
	await use(player)
	await seconds(0.3)
	var key_label := prompt.get_node(^"Row/Key") as Control
	check(words.call() == ["E", "Locked door"] and key_label.modulate.a < 0.5, "what cannot be done is pale: %s" % [words.call()])
	await tap_key(KEY_E)
	await get_tree().process_frame
	check(_refused.size() == 1 and (prompt.get_node(^"Row/Action") as Label).modulate == UiStyle.WARN, "and says no")


func test_the_button_on_a_phone() -> void:
	get_window().size = Vector2i(1280, 720)
	var main := await _start()
	main.set_touch_mode(true)
	var player := main.player
	var button := main.touch_controls.get_node(^"Safe/Interact") as TouchActionButton
	put(player, Vector2(20, 20))
	await seconds(0.3)
	check(button.is_pale and not button.is_lit and not button.disabled, "nothing to use")
	await _at_the_fridge(main)
	await seconds(0.2)
	check(not button.is_pale, "now there is")
	var at := button.get_global_rect().get_center()
	touch(0, at, true)
	await get_tree().physics_frame
	touch(0, at, false)
	await seconds(0.5)
	check(player.task.is_busy() and button.is_lit, "at work")
	touch(0, at, true)
	await get_tree().physics_frame
	touch(0, at, false)
	await seconds(0.2)
	check(not player.task.is_busy() and not button.is_lit, "the same button ends it")


func test_every_new_text_is_there() -> void:
	for text: String in ["ACTION_PICK_UP", "ACTION_UNBOLT", "ACTION_PRY_DOOR", "ACTION_LOOK_OUTSIDE", "ACTION_LOOK_INSIDE", "ACTION_STOP", "TASK_SEARCH", "DOOR_BLOCKED",
			"NOTICE_DOORWAY", "NOTICE_OUT_OF_REACH", "NOTICE_NO_LIGHTER", "NOTICE_NO_FUEL", "VIEW_OUT_NOBODY", "VIEW_OUT_ONE", "VIEW_OUT_SOME", "VIEW_OUT_MANY",
			"VIEW_OUT_CLOSE", "VIEW_OUT_DARK", "VIEW_OUT_SNOW", "VIEW_IN_NOBODY", "VIEW_IN_ONE", "VIEW_IN_SOME"]:
		var texts := {}
		for locale: String in ["en", "mn"]:
			TranslationServer.set_locale(locale)
			texts[tr(text)] = true
		check(texts.size() == 2 and not texts.has(text), "%s: %s" % [text, texts.keys()])
	TranslationServer.set_locale("en")


# --- sitting and lying down -----------------------------------------------------------------------------------

func test_he_lies_on_the_bed_and_sits_on_the_bench() -> void:
	var main := await _start()
	var player := main.player
	var map := player.get_world_2d().navigation_map
	for spot: RestSpot in main.district.find_children("*", "RestSpot", true, false):
		player.global_position = NavigationServer2D.map_get_closest_point(map, spot.global_position)
		for is_asleep: bool in [false, true]:
			if is_asleep and spot.quality <= 0.0:
				continue
			check(player.lie_down(spot, is_asleep), "down")
			await seconds(0.9)
			var wanted := &"lie" if is_asleep and spot.is_bed() else &"sit"
			check(player.animator.action == wanted, "%s: %s" % [spot.name_key, player.animator.action])
			var body := player.global_position + player.animator.position + Vector2(0, spot.lift_px if wanted == &"lie" else 0.0)
			check(Iso.distance(body, spot.global_position) < (0.1 if wanted == &"lie" else 1.3), "on it: %.2f m" % Iso.distance(body, spot.global_position))
			player.sleep.ended.emit("")
			await seconds(0.5)
			check(player.animator.position.length() < 1.0 and player.animator.action != wanted, "and up again")


# --- helpers ------------------------------------------------------------------------------------------------------

func _start() -> Main:
	var main := await start_game()
	await remove_zombies(main)
	_listen(main.player)
	return main


func _listen(player: Player) -> void:
	player.interaction.touched.connect(func(what: Interactable) -> void: _touched.append(what))
	player.interaction.refused.connect(func(what: Interactable) -> void: _refused.append(what))


## Something to use, in an empty world.
func _thing(at_m: Vector2, player: Player) -> Interactable:
	var thing := Interactable.new()
	var shape := CollisionShape2D.new()
	shape.shape = CircleShape2D.new()
	(shape.shape as CircleShape2D).radius = 8.0
	thing.add_child(shape)
	thing.position = Iso.to_screen(at_m)
	add_child(thing)
	player.interactor.look = Vector2.RIGHT
	_listen(player)
	return thing


func _look_at(player: Player, stand: Vector2, at: Vector2) -> void:
	player.global_position = stand
	player.motion.stop()
	player.face(Iso.direction(stand, at))
	player.interactor.look = player.motion.heading
	await seconds(0.1)
	player.interactor.refresh()


func _at_the_fridge(main: Main) -> LootContainer:
	await _look_at(main.player, Iso.tile_to_screen(Vector2(3.4, 5.0)), Iso.tile_to_screen(Vector2(3.4, 4.3)))
	return main.player.interactor.focus as LootContainer


func _at_the_front_door(main: Main, tiles: float) -> Door:
	await _look_at(main.player, Iso.tile_to_screen(FRONT_DOOR + Vector2(0, tiles)), Iso.tile_to_screen(FRONT_DOOR))
	for door: Door in get_tree().get_nodes_in_group(&"doors"):
		if Iso.distance(door.get_centre(), Iso.tile_to_screen(FRONT_DOOR)) < 0.3:
			return door
	return null


## Metres to the front (or, negative, the back) of a door.
func _across(door: Door, point: Vector2) -> float:
	var tile := (Iso.screen_to_tile(point) - Iso.screen_to_tile(door.get_centre())) * Iso.TILE_SIDE_M
	return tile.y if door.axis == "n" else tile.x


func _view_of(pane: WindowPane) -> WindowView:
	for child in pane.get_children():
		if child is WindowView:
			return child
	return null


## One sees through a window, but the arm does not get through it, whole or broken.
func test_nothing_is_taken_through_a_window() -> void:
	var main := await _start()
	var player := main.player
	var map := player.get_world_2d().navigation_map
	var places := 0
	var offered := 0
	var through: Array[String] = []
	for building: Building in get_tree().get_nodes_in_group(&"buildings"):
		for pane: WindowPane in building.find_children("*", "WindowPane", true, false):
			if places % 3 == 0:
				pane.receive_hit(1000.0, null)
			var across := (Vector2.DOWN if pane.axis == "n" else Vector2.RIGHT) * 0.45
			for side: float in [1.0, -1.0]:
				var at := pane.get_centre() + Iso.tile_to_screen(across * side)
				var stand := NavigationServer2D.map_get_closest_point(map, at)
				if Iso.distance(stand, at) > 0.5 or building.contains(stand) != building.contains(at):
					continue
				places += 1
				player.global_position = stand
				player.motion.stop()
				await seconds(0.05)
				for direction in 8:
					player.interactor.look = Facing.to_ground(direction)
					player.interactor.refresh()
					var thing := player.interactor.focus
					if thing == null or thing is WindowView or thing is DoorHandle:
						continue
					offered += 1
					if building.contains(thing.global_position) != building.contains(stand):
						through.append("%s from %s" % [EntityId.of(thing), Iso.screen_to_tile(stand).snapped(Vector2.ONE * 0.1)])
	check(places > 40 and offered > 40, "%d places at windows, %d things on the right side" % [places, offered])
	check(through.is_empty(), "nothing through the wall: %s" % [through])


## The photographs hang above the chest, which is nearer to the hand.
func test_the_photographs_above_the_chest() -> void:
	var main := await _start()
	var player := main.player
	var photos := get_tree().get_nodes_in_group(&"mementos").filter(func(one: Memento) -> bool: return one.id == &"photos")[0] as Memento
	var chest := get_tree().get_nodes_in_group(&"containers").filter(func(one: LootContainer) -> bool: return EntityId.of(one).ends_with("cabinet_y@0.28,3.62"))[0] as LootContainer
	main.sister.process_mode = Node.PROCESS_MODE_DISABLED
	player.global_position = stand_before(chest)
	player.face(Iso.direction(player.global_position, chest.global_position))
	player.interactor.look = player.motion.heading
	await seconds(0.3)
	check(player.interactor.focus == photos, "they catch the eye: %s" % player.interactor.focus)
	await use(player)
	check(main.story.has_flag(&"looked_photos") and main.talk_panel.is_open(), "he thinks about them")
	main.talk_panel.close()
	await seconds(0.5)
	check(player.interactor.focus == chest, "then the chest is what he means: %s" % player.interactor.focus)
	await use_up(player)
	check(main.inventory_screen.visible, "and it opens")


## Stands in front of a window with free sight, inside or outside.
func _find_window(main: Main, from_inside: bool) -> WindowView:
	var map := main.player.get_world_2d().navigation_map
	for pane: WindowPane in get_tree().get_nodes_in_group(&"windows"):
		var view := _view_of(pane)
		var building := pane.get_parent().get_parent() as Building
		if view == null or building.is_closed:
			continue
		for side: float in [0.7, -0.7]:
			var normal := (Vector2(-1, 1) if pane.axis == "n" else Vector2(1, 1)).normalized() * signf(side)
			var stand := pane.get_centre() + Iso.to_screen(normal * absf(side))
			var far := pane.get_centre() - Iso.to_screen(normal * 8.0)
			var ray := PhysicsRayQueryParameters2D.create(pane.get_centre() - Iso.to_screen(normal * 0.4), far, CollisionLayers.SIGHT)
			if building.contains(stand) != from_inside or Iso.distance(NavigationServer2D.map_get_closest_point(map, stand), stand) > 0.15 \
					or not main.player.get_world_2d().direct_space_state.intersect_ray(ray).is_empty():
				continue
			await _look_at(main.player, stand, pane.get_centre())
			if main.player.interactor.focus == view:
				return view
	return null


## Eating, drinking and tying on a bandage can be seen, also by somebody who stays down.
func test_he_eats_and_drinks() -> void:
	var main := await _start()
	var player := main.player
	for pair: Array in [[&"canned_beef", &"eat", &"use_low"], [&"water_bottle", &"drink", &"use_low"], [&"bandage", &"treat", &"kneel"]]:
		for is_low: bool in [false, true]:
			player.inventory.load_dict({})
			player.inventory.grid.add(ItemDatabase.make(pair[0]))
			player.set_crouching(is_low)
			await seconds(0.4)
			check(player.item_use.start(player.inventory.grid.stacks[0], player.inventory.grid), "%s" % pair[0])
			await seconds(0.7)
			check(player.animator.action == pair[2 if is_low else 1], "%s, low %s: %s" % [pair[0], is_low, player.animator.action])
			check(player.is_crouching == is_low, "stays as he is")
			await wait_for(func() -> bool: return not player.item_use.is_busy(), 6.0)
			await seconds(0.6)
			check(player.animator.action in [&"idle", &"crouch_idle"], "and done: %s" % player.animator.action)
