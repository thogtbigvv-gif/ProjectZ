extends TestSuite
## The floors of the apartment block: getting there, what is there, who follows, and that all of
## it is still as he left it when he comes back.

const FOOT := Vector2(10.5, 8.35)             # of the stairs on the ground floor, in tiles of the district
const FLOORS := 4

var main: Main
var player: Player
var storeys: Storeys


func before_each() -> void:
	super()


func after_each() -> void:
	ScreenArea.override_safe_px = Rect2i()
	main = null
	player = null
	storeys = null
	await super()


## Nobody else is outside, and nobody comes. Those upstairs are there unless `is_empty`.
func _start(is_empty := true) -> void:
	main = await start_game()
	_take(main)
	await remove_zombies(main)
	if is_empty:
		for at in range(1, FLOORS + 1):
			storeys.get_state(at).zombies.clear()


func _take(of: Main) -> void:
	main = of
	player = main.player
	storeys = main.district.storeys


func _climb_to(at: int) -> void:
	storeys.go_to(player, at)
	await seconds(0.15)


func _stand(at: Vector2) -> void:
	player.global_position = at
	player.motion.stop()
	player.reset_physics_interpolation()


func _stairs(leads: int) -> Stairs:
	for stairs: Stairs in get_tree().get_nodes_in_group(&"stairs"):
		if stairs.leads == leads and storeys.level_at(stairs.global_position) == storeys.level:
			return stairs
	return null


## The door whose doorway begins at `tile` of the floor he is on.
func _door(tile: Vector2) -> Door:
	for door: Door in get_tree().get_nodes_in_group(&"doors"):
		if storeys.level_at(door.global_position) == storeys.level and Iso.distance(door.get_centre(), storeys.get_point(storeys.level, tile + (Vector2(0.5, 0) if door.axis == "n" else Vector2(0, 0.5)))) < 0.3:
			return door
	return null


func _all_here(group: StringName) -> Array[Node]:
	return get_tree().get_nodes_in_group(group).filter(func(node: Node) -> bool:
		return storeys.level_at((node if node is Node2D else node.get_parent() as Node2D).global_position) == storeys.level)


func _through_json(data: Dictionary) -> Dictionary:
	return JSON.parse_string(JSON.stringify(data))


func _reload() -> void:
	var data := _through_json(SessionState.capture(main))
	main.start_session(SandboxSettings.from_dict(data.settings), data)
	_take(main)
	await seconds(0.2)


# --- the way up and down ---------------------------------------------------------------------------------

func test_the_stairs_have_to_be_cleared_first() -> void:
	await _start()
	_stand(Iso.tile_to_screen(FOOT))
	player.face(Iso.to_ground(Iso.tile_to_screen(Vector2(0, -1))))
	await seconds(0.2)
	player.interactor.refresh()
	var stairs := player.interactor.focus as Stairs
	check(stairs != null and stairs.is_blocked and not storeys.is_open(), "somebody filled them with furniture")
	if stairs == null:
		return
	check(stairs.get_action() == tr("ACTION_CLEAR_STAIRS"), stairs.get_action())
	var heard := [0.0]
	var listener := func(_at: Vector2, radius: float, _source: Node) -> void: heard[0] = maxf(heard[0], radius)
	NoiseBus.noise_made.connect(listener)
	check(await use(player), "he sets to work")
	check(player.task.is_busy(), "which takes a while")
	var took := await wait_for(func() -> bool: return not player.task.is_busy(), 12.0)
	NoiseBus.noise_made.disconnect(listener)
	check(took > 6.0, "%.1f s" % took)
	check(not stairs.is_blocked and storeys.is_open() and storeys.level == 0, "the way is free, and he is still down here")
	check(heard[0] >= 8.0, "everybody around has heard it: %.1f m" % heard[0])
	check(not (stairs.get_node(^"../Visual") as CanvasItem).visible and (stairs.get_node(^"../Clear") as CanvasItem).visible, "one sees it")


func test_up_all_floors_and_down_again() -> void:
	await _start()
	_stairs(1).clear()
	_stand(Iso.tile_to_screen(FOOT))
	var nodes := 0
	for direction: int in [1, -1]:
		for step in FLOORS:
			var from := storeys.level
			player.interactor.look = Vector2.UP
			await seconds(0.2)
			var stairs := _stairs(direction)
			check(stairs != null, "floor %d has stairs that lead %+d" % [from, direction])
			_stand(storeys.get_landing(from, from + direction))
			player.interactor.look = Iso.direction(player.global_position, stairs.global_position)
			player.interactor.refresh()
			check(player.interactor.focus == stairs, "the stairs are meant at their foot, not %s" % player.interactor.focus)
			var tired := player.stamina.current
			await use(player)
			var took := await wait_for(func() -> bool: return storeys.level == from + direction, 2.0)
			check(took >= 0.0 and took < 1.0, "he is there at once: %.2f s" % took)
			check(player.stamina.current < tired, "it takes breath")
			check(Iso.distance(player.global_position, storeys.get_landing(storeys.level, from)) < 0.3, "he stands where the stairs end")
			check(main.camera.bounds_tiles == main.district.get_camera_bounds() and Iso.distance(main.camera.get_screen_center_position(), player.global_position) < 6.0, "the camera is with him")
			check(player.interactor.focus == null or is_instance_valid(player.interactor.focus), "what was in reach is forgotten")
			var floors := get_tree().get_nodes_in_group(&"buildings").filter(func(building: Building) -> bool: return building.is_storey())
			check(floors.size() == (1 if storeys.level > 0 else 0), "only one floor exists at a time: %d" % floors.size())
			await wait_for(func() -> bool: return not storeys.is_climbing(), 2.0)
			if storeys.level == 1 and direction == 1:
				nodes = get_tree().get_node_count()
			elif storeys.level == 1:
				check(absi(get_tree().get_node_count() - nodes) < 60, "nothing piles up: %d nodes, %d before" % [get_tree().get_node_count(), nodes])
			var tile := Iso.screen_to_tile(player.global_position - storeys.get_origin(storeys.level))
			check(Rect2(0, 0, 14, 6).has_point(tile), "inside the block at %s" % tile)
	check(storeys.level == 0 and _stairs(-1) == null, "and back on the ground, where nothing leads further down")


func test_he_walks_there_like_everywhere_else() -> void:
	await _start()
	await _climb_to(1)
	var from := player.global_position
	key(KEY_S, true)
	await seconds(0.5)
	key(KEY_S, false)
	check(Iso.distance(from, player.global_position) > 0.4, "keys work: %.2f m" % Iso.distance(from, player.global_position))
	check(player.global_position.y > from.y, "in the same direction as on the ground")
	# Against the closed door of the flat in the north-east, and against the wall beside it
	for start: Vector2 in [Vector2(8.5, 3.5), Vector2(11.5, 3.5)]:
		_stand(storeys.get_point(1, start))
		key(KEY_W, true)
		key(KEY_D, true)
		await seconds(0.8)
		key(KEY_W, false)
		key(KEY_D, false)
		var tile := Iso.screen_to_tile(player.global_position - storeys.get_origin(1))
		check(tile.y > 2.95, "nobody walks through walls and closed doors: %s" % tile)
	# The flight itself is solid
	_stand(storeys.get_landing(1, 2))
	key(KEY_W, true)
	key(KEY_D, true)
	await seconds(0.8)
	release_all_input()
	var tile := Iso.screen_to_tile(player.global_position - storeys.get_origin(1))
	check(tile.y > 1.9 and tile.x > 6.0, "the stairs are taken by hand, not walked into: %s" % tile)


## Whatever stands on a floor can be got at from the stairs once the doors are open.
func test_everything_on_the_floors_can_be_reached() -> void:
	await _start()
	main.sister.process_mode = Node.PROCESS_MODE_DISABLED
	var map := player.get_world_2d().navigation_map
	var touched: Array[Interactable] = []
	player.interaction.touched.connect(func(what: Interactable) -> void: touched.append(what))
	var number := 0
	for at in range(1, FLOORS + 1):
		await _climb_to(at)
		var floor_node := _all_here(&"buildings")[0] as Building
		for door: Door in _all_here(&"doors"):
			var path := NavigationServer2D.map_get_path(map, storeys.get_landing(at, at - 1), door.get_centre(), true)
			check(not path.is_empty() and Iso.distance(path[path.size() - 1], door.get_centre()) < 0.6, "floor %d: one gets to %s" % [at, EntityId.of(door)])
			door.unlock()
			door.set_open(true)
		for thing: Interactable in floor_node.find_children("*", "Interactable", true, false):
			if thing is DoorHandle or thing is Stairs or thing is RopeDown or not thing.enabled or not thing.is_possible():
				continue
			var what := "floor %d: %s %s" % [at, EntityId.of(thing), thing.get_prompt()]
			var stand := _stand_by(thing)
			var path := NavigationServer2D.map_get_path(map, storeys.get_landing(at, at - 1), stand, true)
			var is_free := not path.is_empty() and Iso.distance(path[path.size() - 1], stand) < 0.3
			check(is_free or thing is WindowView, "one gets to %s" % what)          # a bed may stand before a window
			if not is_free:
				continue
			_stand(stand)
			player.interactor.look = Iso.direction(stand, thing.global_position)
			await seconds(0.05)
			player.interactor.refresh()
			if player.interactor.focus != thing:
				check(thing is WindowView or thing is Memento, "%s is meant before it, not %s" % [what, EntityId.of(player.interactor.focus) if player.interactor.focus != null else "nothing"])
				continue
			number += 1
			touched.clear()
			player.try_interact()
			await wait_for(func() -> bool: return player.state != Player.State.INTERACT, 4.0)
			check(touched == [thing], "a hand gets to %s" % what)
			player.interaction.stop()
			main._close_panels()
			main.note_panel.close()
			main.inventory_screen.close()
	check(number > 90, "%d things" % number)


## The nearest place from where a hand gets to it: not on the other side of a thin wall.
func _stand_by(thing: Interactable) -> Vector2:
	var map := player.get_world_2d().navigation_map
	var nearest := stand_before(thing)
	for ring in range(1, 9):
		if Reach.is_free(player, nearest, thing.get_view_point(nearest), Reach.get_bodies(thing.get_parent())):
			return nearest
		for step in 24:
			var point := NavigationServer2D.map_get_closest_point(map, thing.global_position + Iso.to_screen(Vector2.from_angle(step * TAU / 24.0) * ring * 0.2))
			if Reach.is_free(player, point, thing.get_view_point(point), Reach.get_bodies(thing.get_parent())):
				return point
	return nearest


func test_every_door_upstairs() -> void:
	await _start()
	main.sister.process_mode = Node.PROCESS_MODE_DISABLED
	var kinds := {}
	for at in range(1, FLOORS + 1):
		await _climb_to(at)
		for door: Door in _all_here(&"doors"):
			var kind := "broken" if door.is_broken else "open" if door.is_open else "boarded" if door.is_boarded else "keyed" if not door.key.is_empty() else "locked" if door.is_locked else "closed"
			kinds[kind] = kinds.get(kind, 0) + 1
			if door.is_broken:
				continue
			door.unlock()
			for side: float in [1.0, -1.0]:
				var across := Vector2(0, 0.6 * side) if door.axis == "n" else Vector2(0.6 * side, 0)
				var stand := NavigationServer2D.map_get_closest_point(player.get_world_2d().navigation_map, Iso.tile_to_screen(Iso.screen_to_tile(door.get_centre()) + across))
				for open: bool in [true, false]:
					door.set_open(not open)
					_stand(stand)
					player.face(Iso.direction(stand, door.get_centre()))
					player.interactor.look = player.motion.heading
					await seconds(0.12)
					player.interactor.refresh()
					check(player.interactor.focus == door.get_node(^"Interactable"), "floor %d: %s, side %d is meant" % [at, door.entity_id, side])
					await use(player)
					check(door.is_open == open, "floor %d: %s, side %d %s" % [at, door.entity_id, side, "opens" if open else "closes"])
	for kind: String in ["open", "closed", "locked", "boarded", "keyed", "broken"]:
		check(kinds.get(kind, 0) > 0, "some doors are %s" % kind)


func test_the_key_to_flat_seventeen() -> void:
	await _start()
	var found := false
	for container: LootContainer in get_tree().get_nodes_in_group(&"containers"):
		if container.get_grid().count_of(&"flat_key") > 0:
			found = true
			check("mailboxes" in EntityId.of(container), "it is in the letterbox, not in %s" % EntityId.of(container))
	check(found, "there is one in every world")
	await _climb_to(4)
	var door := _door(Vector2(5, 3))
	_stand(storeys.get_point(4, Vector2(5.5, 3.5)))
	player.interactor.look = Iso.direction(player.global_position, door.get_centre())
	await seconds(0.12)
	await use(player)
	check(not door.is_open and door.is_locked, "without the key it stays closed")
	player.inventory.grid.add(ItemDatabase.make(&"flat_key"))
	await seconds(0.6)
	player.interactor.refresh()
	check(player.interactor.focus.get_action() == tr("ACTION_UNLOCK_DOOR"), "with it: %s" % player.interactor.focus.get_action())
	var heard := [0.0]
	var listener := func(_at: Vector2, radius: float, _source: Node) -> void: heard[0] = maxf(heard[0], radius)
	NoiseBus.noise_made.connect(listener)
	await use(player)
	NoiseBus.noise_made.disconnect(listener)
	check(door.is_open and not door.is_locked, "it opens")
	check(heard[0] < 5.0, "and hardly anybody hears it: %.1f m" % heard[0])


## The medicine of the fourth floor is behind a bolt anybody can turn.
func test_the_bolt_on_the_fourth_floor() -> void:
	await _start()
	await _climb_to(3)
	var door := _door(Vector2(11, 3))
	check(door.is_locked and door.is_on_bolt_side(storeys.get_point(3, Vector2(11.5, 3.5))) and not door.is_on_bolt_side(storeys.get_point(3, Vector2(11.5, 2.5))), "it was locked from the corridor")
	_stand(storeys.get_point(3, Vector2(11.5, 3.5)))
	player.interactor.look = Iso.direction(player.global_position, door.get_centre())
	await seconds(0.12)
	await use_up(player)
	check(not door.is_locked, "a hand is enough")


func test_the_rope_is_another_way_out() -> void:
	await _start()
	await _climb_to(2)
	var rope := _all_here(&"buildings")[0].find_children("*", "RopeDown", true, false)[0] as RopeDown
	_stand(stand_before(rope))
	player.interactor.look = Iso.direction(player.global_position, rope.global_position)
	await seconds(0.12)
	player.interactor.refresh()
	check(player.interactor.focus == rope, "it is meant")
	player.stamina.current = 10.0
	check(not rope.is_possible(), "not out of breath")
	player.stamina.current = player.stamina.maximum
	await use_up(player)
	await wait_for(func() -> bool: return storeys.level == 0, 2.0)
	check(storeys.level == 0 and player.stamina.current < player.stamina.maximum - 20.0, "down in one go, and out of breath")
	check(District.building_at(player) == null, "outside")
	var map := player.get_world_2d().navigation_map
	check(Iso.distance(NavigationServer2D.map_get_closest_point(map, player.global_position), player.global_position) < 0.1, "on free ground")
	check(Iso.distance(player.global_position, Iso.tile_to_screen(Vector2(6.5, 10.8))) < 1.5, "below the balcony: %s" % Iso.screen_to_tile(player.global_position))


# --- what is there ------------------------------------------------------------------------------------------

func test_every_floor_is_as_he_left_it() -> void:
	await _start()
	await _climb_to(1)
	var container := _all_here(&"containers").filter(func(one: LootContainer) -> bool: return not one.get_grid().stacks.is_empty())[0] as LootContainer
	var id := EntityId.of(container)
	container.interact(player)
	main.inventory_screen.close()
	var before := container.get_grid().stacks.size()
	var taken := container.get_grid().stacks[0]
	container.get_grid().remove(taken)
	container.get_grid().add(ItemDatabase.make(&"rag_doll"))
	main.item_drops.drop(ItemDatabase.make(&"shagai"), storeys.get_point(1, Vector2(6.6, 3.5)))
	var untouched := {}
	for one: LootContainer in _all_here(&"containers"):
		if not one.is_opened():
			untouched[EntityId.of(one)] = one.get_grid().save_state() if one.get_grid() != null else {}
	var door := _door(Vector2(5, 3))
	door.set_open(false)
	var window := _all_here(&"windows")[0] as WindowPane
	var window_id := EntityId.of(window)
	window.receive_hit(500.0, null)
	await _climb_to(2)
	check(_all_here(&"ground_piles").is_empty() and get_tree().get_node_count_in_group(&"ground_piles") == 0, "what lies on one floor does not lie on another")
	await _climb_to(1)
	container = _find(&"containers", id) as LootContainer
	check(container.is_opened() and container.get_grid().count_of(&"rag_doll") == 1, "what he put in is there")
	check(container.get_grid().stacks.size() == before or container.get_grid().count_of(taken.item.id) == 0, "what he took is not")
	check(_all_here(&"ground_piles").size() == 1, "what he dropped lies there")
	check(not _door(Vector2(5, 3)).is_open, "the door is closed")
	check((_find(&"windows", window_id) as WindowPane).is_broken, "the window is broken")
	for one: LootContainer in _all_here(&"containers"):
		if untouched.has(EntityId.of(one)) and not one.is_opened():
			check(one.get_grid().save_state() == untouched[EntityId.of(one)], "the rest is what it was: %s" % EntityId.of(one))


func _find(group: StringName, id: String) -> Node:
	for node in get_tree().get_nodes_in_group(group):
		if EntityId.of(node) == id:
			return node
	return null


## Broken windows and open doors make a flat as cold as the street, a stove makes it bearable, and
## all of it goes on while nobody is there.
func test_cold_and_fire_on_the_floors() -> void:
	await _start()
	await _climb_to(3)
	var climate := (_all_here(&"buildings")[0] as Building).get_climate()
	climate.pass_time(240.0)
	var broken := climate.get_temperature_at(storeys.get_point(3, Vector2(12.0, 5.0)))
	var whole := climate.get_temperature_at(storeys.get_point(3, Vector2(5.0, 1.5)))
	check(broken < whole - 3.0, "behind broken windows it is %.1f, behind whole ones %.1f" % [broken, whole])
	await _climb_to(4)
	climate = (_all_here(&"buildings")[0] as Building).get_climate()
	var stove := _all_here(&"heat_sources")[0] as HeatSource
	stove.fuel_minutes = 60.0
	stove.is_burning = true
	stove.load_state(stove.save_state())
	for door: Door in _all_here(&"doors"):
		door.set_open(false)
	climate.pass_time(45.0)
	var room := climate.get_temperature_at(stove.global_position)
	check(room > broken + 6.0, "a fire helps: %.1f" % room)
	await _climb_to(3)
	main.clock.minutes += 5.0
	await _climb_to(4)
	stove = _all_here(&"heat_sources")[0] as HeatSource
	check(stove.is_burning and stove.fuel_minutes < 14.0 and stove.fuel_minutes > 2.0, "it burns while he is away: %.1f min left" % stove.fuel_minutes)
	await _climb_to(3)
	main.clock.minutes += 600.0
	await _climb_to(4)
	stove = _all_here(&"heat_sources")[0] as HeatSource
	climate = (_all_here(&"buildings")[0] as Building).get_climate()
	check(not stove.is_burning and stove.fuel_minutes == 0.0, "and goes out")
	check(climate.get_temperature_at(stove.global_position) < room - 4.0, "and the room is cold again: %.1f" % climate.get_temperature_at(stove.global_position))


func test_nobody_sees_through_closed_doors() -> void:
	await _start()
	await _climb_to(1)
	var floor_node := _all_here(&"buildings")[0] as Building
	var veil := floor_node.get_node(^"Veil") as Veil
	var inside := storeys.get_point(1, Vector2(9.5, 1.5))
	var zombie := main.spawn_zombie(inside, ZombieConfig.find(&"walker"))
	zombie.set_physics_process(false)
	await seconds(0.3)
	check(veil.hides(inside) and not veil.is_seen(inside), "the flat behind the locked door is dark")
	check(not zombie.visible or floor_node.hides(zombie.global_position), "and nobody knows who is in it")
	check(not veil.hides(storeys.get_point(1, Vector2(1.0, 3.5))), "the corridor is not")
	var furniture := floor_node.get_node(^"Furniture").get_children().filter(func(thing: Node2D) -> bool: return Iso.distance(thing.global_position, inside) < 1.5)
	check(furniture.size() > 1 and furniture.all(func(thing: Node2D) -> bool: return not thing.visible), "nor what stands there")
	var door := _door(Vector2(8, 3))
	door.unlock()
	door.set_open(true)
	await seconds(0.3)
	check(not veil.hides(inside) and furniture.all(func(thing: Node2D) -> bool: return thing.visible), "until the door is open")
	door.set_open(false)
	await seconds(0.3)
	check(veil.hides(inside) and veil.is_seen(inside) and furniture.all(func(thing: Node2D) -> bool: return thing.visible), "then he remembers the room")
	await _climb_to(2)
	await _climb_to(1)
	veil = _all_here(&"buildings")[0].get_node(^"Veil") as Veil
	check(veil.is_seen(inside), "also when he comes back")


func test_every_floor_has_its_own_story() -> void:
	await _start()
	var notes := {}
	var counts := []
	for at in range(1, FLOORS + 1):
		await _climb_to(at)
		var floor_node := _all_here(&"buildings")[0] as Building
		var texts := floor_node.find_children("*", "Note", true, false).map(func(note: Note) -> String: return note.text_key)
		check(not texts.is_empty(), "floor %d: somebody wrote something" % at)
		for text: String in texts:
			check(not notes.has(text), "only once: %s" % text)
			notes[text] = true
			for locale: String in ["en", "mn"]:
				TranslationServer.set_locale(locale)
				check(tr(text) != text, "%s in %s" % [text, locale])
		TranslationServer.set_locale("en")
		check(floor_node.find_children("*", "Memento", true, false).size() >= 3, "floor %d: traces of those who lived there" % at)
		counts.append(_all_here(&"containers").size())
		check(tr(storeys.get_plan(at).name_key) != storeys.get_plan(at).name_key, "floor %d has a name" % at)
	check(notes.size() == 7, "%d notes" % notes.size())
	for memento: String in ["others_photos", "calendar", "others_toys", "tins", "sled", "hatch", "meters"]:
		check(DialogueBook.get_topics().has(StringName("look_" + memento)), "he has something to say about %s" % memento)


# --- who else is there -----------------------------------------------------------------------------------------

func test_those_who_stayed() -> void:
	await _start(false)
	var before := main.population.count()
	var there := []
	for at in range(1, FLOORS + 1):
		await _climb_to(at)
		var zombies := _all_here(&"zombies")
		there.append(zombies.size())
		var map := player.get_world_2d().navigation_map
		for zombie: Zombie in zombies:
			check(Iso.distance(NavigationServer2D.map_get_closest_point(map, zombie.global_position), zombie.global_position) < 0.4, "%s stands on free ground" % zombie.entity_id)
			check(Iso.distance(zombie.global_position, player.global_position) > 1.5, "%s is not right at the stairs" % zombie.entity_id)
	check(there == [2, 3, 4, 3], "how many are on each floor: %s" % [there])
	check(main.population.count() == before, "they do not count as those of the settlement")
	var killed := _all_here(&"zombies")[0] as Zombie
	var id := killed.entity_id
	killed.health.take_damage(1000.0, player)
	await seconds(1.5)
	check(_all_here(&"corpses").size() == 1, "one falls")
	await _climb_to(3)
	await _climb_to(4)
	check(_all_here(&"zombies").size() == 2 and _all_here(&"corpses").size() == 1 and _find(&"zombies", id) == null, "and still lies there: %d, %d" % [_all_here(&"zombies").size(), _all_here(&"corpses").size()])
	main.clock.minutes += 3.0 * GameClock.MINUTES_PER_DAY
	check(main.population.count() == before, "nobody takes their place")


## Whoever hunts him comes after him, unless a door is in the way.
func test_hunters_take_the_stairs() -> void:
	await _start()
	await _climb_to(1)
	var hunter := main.spawn_zombie(storeys.get_point(1, Vector2(3.5, 3.5)), ZombieConfig.find(&"walker"))
	var shut_in := main.spawn_zombie(storeys.get_point(1, Vector2(9.5, 1.5)), ZombieConfig.find(&"walker"))
	for zombie: Zombie in [hunter, shut_in]:
		zombie.perception.set_lead(player.global_position)
		zombie.change_state(&"chase")
	var id := hunter.entity_id
	var id_of_other := shut_in.entity_id
	var came := []
	storeys.traffic.arrived.connect(func(zombie: Zombie) -> void: came.append(zombie))
	await _climb_to(2)
	check(storeys.traffic.count() == 1, "one is on the stairs: %d" % storeys.traffic.count())
	check(_all_here(&"zombies").is_empty(), "but not here yet")
	var took := await wait_for(func() -> bool: return not came.is_empty(), 12.0)
	check(took > 3.0, "it takes a while: %.1f s" % took)
	check(came.size() == 1 and came[0].entity_id == id, "the one who saw him")
	if not came.is_empty():
		await _watch_on_stairs(came[0], storeys.get_landing(2, 1), false)
	await _climb_to(1)
	check(_find(&"zombies", String(id_of_other)) != null, "the other one never got through the door")


## Seen on the stairs, then on its feet before them, after him.
func _watch_on_stairs(zombie: Zombie, landing: Vector2, is_above: bool) -> void:
	var rest_y := -54.0
	check(zombie.state_id == &"stairs" and zombie.state_id in Zombie.HUNTING, "on the stairs: %s" % zombie.state_id)
	check(zombie.animator.offset.y < rest_y - 15.0 if is_above else zombie.animator.offset.y > rest_y + 15.0, "higher up or further down: %.1f" % zombie.animator.offset.y)
	check(is_above or (zombie.animator.material as ShaderMaterial).get_shader_parameter(&"cut_below") == 1.0, "the floor hides what is below it")
	check(Iso.distance(SaveFile.unpack_point(zombie.save_state().position), landing) < 0.01, "a saved game has it before the stairs")
	var usual := (load("res://entities/zombie/zombie.tscn") as PackedScene).instantiate() as Zombie
	var took := await wait_for(func() -> bool: return zombie.state_id != &"stairs", 5.0)
	check(took > 1.0 and took < 3.0, "it takes a moment: %.1f s" % took)
	check(zombie.state_id in Zombie.HUNTING and Iso.distance(zombie.global_position, landing) < 0.7, "then before them, after him: %s, %.2f m" % [zombie.state_id, Iso.distance(zombie.global_position, landing)])
	check(is_equal_approx(zombie.animator.offset.y, rest_y) and zombie.animator.material == (usual.get_node(^"Animator") as CanvasItem).material and (zombie.get_node(^"Shadow") as Node2D).position == Vector2.ZERO, "and looks like any other")
	usual.free()


## From above, and somebody who does not get to the end of the flight.
func test_down_the_stairs() -> void:
	await _start()
	await _climb_to(3)
	for blow: bool in [false, true]:
		var hunter := main.spawn_zombie(storeys.get_landing(3, 2) + Iso.tile_to_screen(Vector2(0, 0.8)), ZombieConfig.find(&"walker"))
		hunter.perception.set_lead(player.global_position)
		hunter.change_state(&"chase")
		var came := []
		var note := func(zombie: Zombie) -> void: came.append(zombie)
		storeys.traffic.arrived.connect(note)
		await _climb_to(2)
		_stand(storeys.get_point(2, Vector2(7.0, 3.6)))
		await wait_for(func() -> bool: return not came.is_empty(), 12.0)
		storeys.traffic.arrived.disconnect(note)
		check(came.size() == 1, "it comes down after him")
		if came.is_empty():
			return
		if not blow:
			await _watch_on_stairs(came[0], storeys.get_landing(2, 3), true)
		else:
			(came[0] as Zombie).receive_shove(Vector2(0, 1), 300.0)
			check(came[0].state_id == &"down" and Iso.distance(came[0].global_position, storeys.get_landing(2, 3)) < 0.4 and is_equal_approx(came[0].animator.offset.y, -54.0), "falls down the rest")
		came[0].free()
		await _climb_to(3)


## On the ground floor they have to walk to the stairs like everybody.
func test_hunters_from_the_street() -> void:
	await _start()
	_stairs(1).clear()
	_stand(storeys.get_landing(0, 1))
	var hunter := main.spawn_zombie(Iso.tile_to_screen(Vector2(9.4, 9.5)), ZombieConfig.find(&"walker"))
	hunter.perception.set_lead(player.global_position)
	hunter.change_state(&"chase")
	var id := hunter.entity_id
	await seconds(0.1)
	await _climb_to(1)
	check(_all_here(&"zombies").is_empty(), "not here yet")
	var took := await wait_for(func() -> bool: return not _all_here(&"zombies").is_empty(), 25.0)
	check(took > 2.0, "it comes up: %.1f s" % took)
	check(_find(&"zombies", String(id)) != null and get_tree().get_node_count_in_group(&"zombies") == 1, "the same one, and only once")


## Down again before they are up: they turn round.
func test_he_meets_nobody_twice() -> void:
	await _start()
	await _climb_to(2)
	for tile: Vector2 in [Vector2(8.5, 3.5), Vector2(11.5, 3.5)]:
		var zombie := main.spawn_zombie(storeys.get_point(2, tile), ZombieConfig.find(&"walker"))
		zombie.perception.set_lead(player.global_position)
		zombie.change_state(&"chase")
	for at: int in [3, 4, 3, 2, 1, 2, 3]:
		await _climb_to(at)
		await seconds(0.8)
		var ids := {}
		for zombie: Zombie in get_tree().get_nodes_in_group(&"zombies"):
			ids[zombie.entity_id] = true
		var elsewhere := 0
		for other in range(1, FLOORS + 1):
			if other != storeys.level:
				elsewhere += storeys.get_state(other).zombies.size()
		check(ids.size() + storeys.traffic.count() + elsewhere == 2, "two of them, wherever they are: %d here, %d on the stairs, %d on other floors" % [ids.size(), storeys.traffic.count(), elsewhere])


func test_noise_goes_through_ceilings() -> void:
	await _start()
	storeys.traffic.rng.seed = 5
	storeys.get_state(2).zombies["one"] = {type = "walker", position = SaveFile.pack_point(storeys.get_point(2, Vector2(8.6, 3.5)))}
	storeys.get_state(2).zombies["shut in"] = {type = "walker", position = SaveFile.pack_point(storeys.get_point(2, Vector2(9.5, 1.5)))}
	await _climb_to(1)
	_stand(storeys.get_point(1, Vector2(7.5, 3.5)))
	NoiseBus.emit_noise(player.global_position, 2.0, player)
	await seconds(1.2)
	check(storeys.traffic.count() == 0, "a quiet step stays on its floor")
	for _i in 6:
		NoiseBus.emit_noise(player.global_position, 14.0, player)
		await seconds(1.2)
		if storeys.traffic.count() > 0:
			break
	check(storeys.traffic.count() == 1 and storeys.get_state(2).zombies.keys() == ["shut in"], "a loud one brings whoever finds an open way: %s" % [storeys.get_state(2).zombies.keys()])
	var took := await wait_for(func() -> bool: return not _all_here(&"zombies").is_empty(), 20.0)
	check(took >= 0.0, "it comes down the stairs")


func test_noise_reaches_the_street() -> void:
	await _start()
	var zombie := main.spawn_zombie(Iso.tile_to_screen(Vector2(10.0, 12.0)), ZombieConfig.find(&"walker"))
	await _climb_to(1)
	_stand(storeys.get_point(1, Vector2(7.5, 3.5)))
	NoiseBus.emit_noise(player.global_position, 22.0, player)
	await seconds(0.8)
	check(zombie.state_id != &"idle" and zombie.state_id != &"wander", "somebody below looks up: %s" % zombie.state_id)


# --- saved games -------------------------------------------------------------------------------------------------

func test_saved_upstairs() -> void:
	await _start(false)
	_stairs(1).clear()
	await _climb_to(1)
	(_all_here(&"containers")[0] as LootContainer).interact(player)
	main.inventory_screen.close()
	await _climb_to(2)
	_door(Vector2(5, 3)).unlock()
	_door(Vector2(5, 3)).set_open(true)
	for zombie: Zombie in _all_here(&"zombies"):
		zombie.process_mode = Node.PROCESS_MODE_DISABLED
	_stand(storeys.get_point(2, Vector2(3.6, 3.6)))
	await seconds(0.2)
	var before := _through_json(SessionState.capture(main))
	main.start_session(SandboxSettings.from_dict(before.settings), before)
	_take(main)
	var after := _through_json(SessionState.capture(main))
	check(storeys.level == 2 and Iso.distance(player.global_position, storeys.get_point(2, Vector2(3.6, 3.6))) < 0.4, "he is where he was: %d, %s" % [storeys.level, Iso.screen_to_tile(player.global_position)])
	check(storeys.is_open() and _door(Vector2(5, 3)).is_open, "so are the stairs and the doors")
	for key_name: String in before:
		if key_name != "storeys" and key_name != "sister" and key_name != "world":
			check(after[key_name] == before[key_name], "the same %s" % key_name)
	for at: String in before.storeys.floors:
		for part: String in before.storeys.floors[at]:
			check(after.storeys.floors[at].get(part) == before.storeys.floors[at][part], "floor %s: the same %s\n%s\n%s" % [at, part, before.storeys.floors[at][part], after.storeys.floors[at].get(part)])
	await seconds(0.3)
	check(storeys.level == 2 and main.camera.bounds_tiles == storeys.get_camera_bounds(2), "and it goes on up there")
	await _climb_to(1)
	check(_all_here(&"containers").any(func(one: LootContainer) -> bool: return one.is_opened()), "the floor below is known")


func test_a_new_world_after_one_upstairs() -> void:
	await _start()
	await _climb_to(3)
	main.start_session(SandboxSettings.new())
	_take(main)
	await seconds(0.3)
	check(storeys.level == 0 and not storeys.is_open() and storeys.traffic.count() == 0, "back on the ground")
	check(get_tree().get_nodes_in_group(&"storeys").size() == 1 and get_tree().get_nodes_in_group(&"buildings").all(func(one: Building) -> bool: return not one.is_storey()), "nothing is left of it")


## From before there were floors.
func test_old_saves_have_floors_nobody_has_seen() -> void:
	for version: String in ["save_v1", "save_v2", "save_v3", "save_v3_story"]:
		var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tests/data/%s.json" % version))
		check(not data.has("storeys"), "%s knows nothing of them" % version)
		DirAccess.make_dir_recursive_absolute(SaveFile.directory)
		var file := FileAccess.open(SaveFile.file_path(), FileAccess.WRITE)
		file.store_string(FileAccess.get_file_as_string("res://tests/data/%s.json" % version))
		file.close()
		main = await start_game(true)
		_take(main)
		main.set_paused(false)
		check(storeys.level == 0 and not storeys.is_open(), "%s: the stairs are still blocked" % version)
		await _climb_to(1)
		check(_all_here(&"zombies").size() == storeys.get_plan(1).residents.size() or not _all_here(&"zombies").is_empty(), "%s: and those upstairs wait" % version)
		check(_all_here(&"containers").all(func(one: LootContainer) -> bool: return not one.is_opened()), "%s: nobody has searched anything" % version)
		main.free()
		SaveFile.delete()
		await get_tree().physics_frame


# --- the phone, and the machine --------------------------------------------------------------------------------------

func test_with_a_finger() -> void:
	await _start()
	main.set_touch_mode(true)
	_stairs(1).clear()
	_stand(storeys.get_landing(0, 1))
	player.interactor.look = Iso.direction(player.global_position, _stairs(1).global_position)
	await seconds(0.3)
	var button := main.touch_controls.get_node("Safe/Interact") as Control
	for at: int in [1, 2]:
		check(player.interactor.focus is Stairs, "the stairs are in reach")
		touch(0, button.get_global_rect().get_center(), true)
		await get_tree().physics_frame
		touch(0, button.get_global_rect().get_center(), false)
		var took := await wait_for(func() -> bool: return storeys.level == at, 3.0)
		check(took >= 0.0, "one tap, and he is on floor %d" % at)
		await wait_for(func() -> bool: return not storeys.is_climbing(), 2.0)
		_stand(storeys.get_landing(at, at + 1))
		player.interactor.look = Iso.direction(player.global_position, _stairs(1).global_position)
		await seconds(0.2)
	# Two taps in the dark moment do no harm
	touch(0, button.get_global_rect().get_center(), true)
	await get_tree().physics_frame
	touch(0, button.get_global_rect().get_center(), false)
	touch(0, button.get_global_rect().get_center(), true)
	await get_tree().physics_frame
	touch(0, button.get_global_rect().get_center(), false)
	await seconds(1.5)
	check(storeys.level == 3, "nobody runs up two flights at once: %d" % storeys.level)


func test_the_street_from_above() -> void:
	get_window().size = Vector2i(1280, 720)
	await _start()
	var tile := Vector2(8.0, 13.0)
	main.spawn_zombie(Iso.tile_to_screen(tile), ZombieConfig.find(&"walker")).set_physics_process(false)
	await _climb_to(1)
	_stand(storeys.get_point(1, Vector2(5.0, 5.4)))
	await seconds(0.2)
	var view: WindowView = null
	for one: WindowView in _all_here(&"buildings")[0].find_children("*", "WindowView", true, false):
		if view == null or Iso.distance(one.global_position, storeys.get_point(1, Vector2(4.5, 6.0))) < Iso.distance(view.global_position, storeys.get_point(1, Vector2(4.5, 6.0))):
			view = one
	var said := [""]
	player.spoke.connect(func(text: String) -> void: said[0] = text)
	view.interact(player)
	check(said[0] == tr("VIEW_DOWN_ONE"), "he sees the one in the street: %s" % said[0])
	check(storeys.is_on_screen(Iso.tile_to_screen(tile), 0.0), "it is on the screen")
	check(main.population.is_in_view(Iso.tile_to_screen(tile), 0.0), "so nobody appears there")
	check(not main.population.is_in_view(Iso.tile_to_screen(Vector2(36, 36)), 0.0), "the far end of the settlement is not")


## Struck down on the flight it falls to where the stairs end, and not into the stairwell.
func test_who_falls_on_the_stairs_can_be_searched() -> void:
	await _start()
	await _climb_to(1)
	var landing := storeys.get_landing(1, 2)
	var zombie := main.spawn_zombie(landing, ZombieConfig.find(&"walker"))
	var state := zombie._states[&"stairs"] as ZombieStairsState
	state.stairs = _stairs(1)
	state.landing = landing
	zombie.change_state(&"stairs")
	await seconds(0.3)
	check(zombie.state_id == &"stairs" and Iso.distance(zombie.global_position, landing) > 0.5, "on its way down")
	var fallen: Array[Corpse] = []
	zombie.died.connect(func(corpse: Corpse) -> void: fallen.append(corpse))
	zombie.receive_hit(10000.0, Vector2.ZERO, 0.5, player)
	check(fallen.size() == 1 and Iso.distance(fallen[0].global_position, landing) < 0.01, "before the stairs: %.2f m" % Iso.distance(fallen[0].global_position, landing))


## Who has gone into the block after him is not among those who fell.
func test_the_horde_on_the_stairs() -> void:
	await _start()
	main.horde.phase = Horde.Phase.HERE
	main.horde.number = 2
	main.horde._ends_at = main.clock.minutes + 60.0
	_stairs(1).clear()
	_stand(storeys.get_landing(0, 1))
	var hunter := main.spawn_zombie(Iso.tile_to_screen(Vector2(9.4, 9.5)), ZombieConfig.find(&"walker"))
	hunter.perception.set_lead(player.global_position)
	hunter.change_state(&"chase")
	main.horde._members.assign([hunter.entity_id, &"somebody who fell"])
	var over: Array[int] = []
	main.horde.passed.connect(func(fallen: int, _number: int) -> void: over.append(fallen))
	await seconds(0.1)
	await _climb_to(1)
	check(await wait_for(func() -> bool: return storeys.traffic.count() == 1, 20.0) >= 0.0, "one is between the floors")
	main.horde._keep_at_it()
	check(over.is_empty(), "it is not over: %s" % [over])
	main.clock.minutes = main.horde._ends_at
	main.horde._keep_at_it()
	check(over == [1], "one has fallen, not two: %s" % [over])
