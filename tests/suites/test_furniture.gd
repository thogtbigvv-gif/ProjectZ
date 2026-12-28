extends TestSuite
## Breaking up furniture for wood.


func after_each() -> void:
	SandboxSettings.active = SandboxSettings.new()
	await super()


func _piece(part: String) -> Breakable:
	for piece: Breakable in get_tree().get_nodes_in_group(&"furniture"):
		if part in EntityId.of(piece):
			return piece
	return null


## In front of it, looking at it, with `weapon` in hand.
func _stand_at(main: Main, piece: Breakable, weapon: StringName) -> Vector2:
	var player := main.player
	var prop := piece.get_parent() as Prop
	player.inventory.load_dict({})
	player.inventory.grid.add(ItemDatabase.make(weapon))
	player.inventory.equip(player.inventory.grid.stacks[0])
	player.global_position = NavigationServer2D.map_get_closest_point(player.get_world_2d().navigation_map, prop.global_position)
	player.reset_physics_interpolation()
	return Iso.direction(player.global_position, prop.global_position)


func _around(main: Main) -> Dictionary[StringName, int]:
	var found: Dictionary[StringName, int] = {}
	for pile: GroundPile in get_tree().get_nodes_in_group(&"ground_piles"):
		if Iso.distance(pile.global_position, main.player.global_position) < 1.5:
			for stack in pile.container.get_grid().stacks:
				found[stack.item.id] = found.get(stack.item.id, 0) + stack.count
	return found


func test_a_table_becomes_firewood() -> void:
	var main := await start_game()
	await remove_zombies(main)
	var piece := _piece("/table@")
	var prop := piece.get_parent() as Prop
	var aim := _stand_at(main, piece, &"axe")
	await get_tree().physics_frame
	var noises: Array[float] = []
	NoiseBus.noise_made.connect(func(_at: Vector2, radius_m: float, _source: Node) -> void: noises.append(radius_m))
	var stack := main.player.inventory.get_equipped(ItemDefinition.Slot.HAND)
	var durability := stack.durability
	var blows := 0
	while not piece.is_broken and blows < 10:
		blows += 1
		main.player.stamina.restore(100.0, false)
		check(main.player.try_attack(aim), "blow %d" % blows)
		await seconds(1.2)
	check(piece.is_broken and blows == 2, "an axe needs %d blows" % blows)
	check(stack.durability == durability - blows, "which it feels")
	check(noises.size() >= blows and noises.max() >= 12.0, "and everybody hears: %s" % [noises])
	check(_around(main) == ({&"firewood": 1, &"wooden_plank": 1} as Dictionary[StringName, int]), "wood: %s" % _around(main))
	check(not (prop.get_node(^"Visual") as CanvasItem).visible and (prop.get_node(^"Debris") as CanvasItem).visible, "splinters on the floor")
	check(prop.collision_layer == 0, "nothing in the way")
	check(not main.player.interactor.focus is RestSpot, "nothing to use but the wood")


func test_what_was_inside_falls_out() -> void:
	var main := await start_game()
	await remove_zombies(main)
	var piece := _piece("wardrobe")
	var container := piece.get_parent().get_node(^"Container") as LootContainer
	container.get_grid().stacks.clear()
	container.get_grid().add(ItemDatabase.make(&"fur_hat"))
	container.get_grid().add(ItemDatabase.make(&"canned_beef", 3))
	_stand_at(main, piece, &"axe")
	piece.receive_hit(1000.0, main.player)
	var found := _around(main)
	check(found.get(&"fur_hat") == 1 and found.get(&"canned_beef") == 3, "contents: %s" % found)
	check(found.get(&"firewood") == 2 and found.get(&"wooden_plank") == 2, "and wood: %s" % found)
	check(container.get_grid().is_empty() and not container.enabled, "an empty cupboard that cannot be opened")


## Nobody shall lose loot because they never looked, and it is the same loot.
func test_unopened_furniture_keeps_its_loot() -> void:
	SandboxSettings.active.world_seed = 41
	var main := await start_game()
	await remove_zombies(main)
	for piece: Breakable in get_tree().get_nodes_in_group(&"furniture"):
		var container := piece.get_parent().get_node_or_null(^"Container") as LootContainer
		if container == null:
			continue
		var expected := {}
		var rng := RandomNumberGenerator.new()
		rng.seed = SandboxSettings.active.seed_for(EntityId.of(container))
		var grid := InventoryGrid.new(container.type.columns, container.type.rows, container.type.capacity_kg)
		for stack in container.get_loot().roll(rng, container.stock):
			grid.add(stack)
		for stack in grid.stacks:
			expected[stack.item.id] = expected.get(stack.item.id, 0) + stack.count
		if container.type.id == &"workbench" and main.sister.home.building.is_ancestor_of(container):
			expected[&"axe"] = expected.get(&"axe", 0) + 1       # father's, see Home.begin()
		for id in piece.yields:
			expected[id] = expected.get(id, 0) + piece.yields[id]
		for pile in get_tree().get_nodes_in_group(&"ground_piles"):
			pile.free()
		main.player.global_position = container.global_position
		piece.receive_hit(1000.0, main.player)
		var found := _around(main)
		check(found.size() == expected.size() and expected.keys().all(func(id: StringName) -> bool: return found.get(id) == expected[id]), "%s: %s, expected %s" % [EntityId.of(piece), found, expected])


func test_the_right_tool() -> void:
	var main := await start_game()
	await remove_zombies(main)
	var piece := _piece("/table@")
	var player := main.player
	for case: Array in [[&"kitchen_knife", false], [&"flashlight", false], [&"hammer", true], [&"crowbar", true]]:
		piece.damage = 0.0
		var aim := _stand_at(main, piece, case[0])
		await get_tree().physics_frame
		var stack := player.inventory.get_equipped(ItemDefinition.Slot.HAND)
		var durability := stack.durability
		player.stamina.restore(100.0, false)
		player.melee.strike(aim)
		check((piece.damage > 0.0) == case[1], "%s does %.0f" % [case[0], piece.damage])
		check((stack.durability < durability) == case[1], "and wears only if it does something")
	player.inventory.load_dict({})
	piece.damage = 0.0
	player.try_attack(Iso.direction(player.global_position, (piece.get_parent() as Prop).global_position))
	await seconds(1.0)
	check(piece.damage == 0.0, "bare hands do nothing")


## Somebody in front matters more than the table behind.
func test_zombies_first() -> void:
	var main := await start_game()
	await remove_zombies(main)
	var piece := _piece("/table@")
	var aim := _stand_at(main, piece, &"axe")
	var zombie := main.spawn_zombie(main.player.global_position + Iso.to_screen(aim * 0.7), load("res://entities/zombie/walker.tres") as ZombieConfig)
	await get_tree().physics_frame
	main.player.melee.strike(aim)
	check(zombie.health.current < zombie.health.maximum and piece.damage == 0.0, "the zombie takes it")


func test_a_broken_bed_is_no_bed() -> void:
	var main := await start_game()
	await remove_zombies(main)
	var piece := _piece("ger_a@5.60,32.40/bed_y")
	var spot := piece.get_parent().get_node(^"Rest") as RestSpot
	_stand_at(main, piece, &"axe")
	spot.interact(main.player)
	check(main.rest_panel.is_open(), "still a bed")
	piece.receive_hit(1000.0, main.player)
	await get_tree().process_frame
	await get_tree().process_frame
	check(not spot.enabled and not main.rest_panel.is_open(), "not any more")
	check(_around(main).get(&"rag") == 1, "a rag, too")


## The closest walkable point in the same room; the closest of all may be behind the wall.
func _way_to(main: Main, prop: Prop) -> Vector2:
	var map := main.player.get_world_2d().navigation_map
	var climate := District.building_at(prop).get_climate()
	var best := Vector2.INF
	for i in 24:
		var point := NavigationServer2D.map_get_closest_point(map, prop.global_position + Iso.to_screen(Vector2.from_angle(i * TAU / 24.0)))
		if climate.get_room(point) == climate.get_room(prop.global_position) and Iso.distance(point, prop.global_position) < Iso.distance(best, prop.global_position):
			best = point
	return best


## Where the bed was there is a hole in the walkable map. It must not be a safe place.
func test_no_hiding_in_the_gap() -> void:
	var main := await start_game()
	await remove_zombies(main)
	var pieces := get_tree().get_nodes_in_group(&"furniture").filter(func(node: Node) -> bool:
		return "ger_a@5.60,32.40/bed" in EntityId.of(node) or "apartment_block@3.00,4.00/bed" in EntityId.of(node) or "wardrobe" in EntityId.of(node))
	check(pieces.size() >= 5, "%d gaps" % pieces.size())
	for piece: Breakable in pieces:
		var prop := piece.get_parent() as Prop
		var here := _way_to(main, prop)
		check(here != Vector2.INF, "one can stand next to %s" % EntityId.of(piece))
		main.player.global_position = here
		piece.receive_hit(1000.0, main.player)
		await seconds(0.2)
		# as far into the gap as one can get
		main.player.global_position = prop.global_position
		var away := Iso.direction(here, prop.global_position)
		for _i in 40:
			main.player.move_and_collide(Iso.to_screen(away * 0.03))
		main.player.reset_physics_interpolation()
		main.player.health.current = 100.0
		var zombie := main.spawn_zombie(here, load("res://entities/zombie/walker.tres") as ZombieConfig)
		zombie.perception.alert(main.player.global_position)
		zombie.change_state(&"chase")
		var took := await wait_for(func() -> bool: return main.player.health.current < 100.0, 8.0)
		check(took >= 0.0, "%s: found after %.1f s, distance %.2f" % [EntityId.of(piece), took, Iso.distance(zombie.global_position, main.player.global_position)])
		# and it finds its way out again
		var climate := District.building_at(prop).get_climate()
		var middle := climate.global_position + Iso.tile_to_screen(Rect2(climate.rooms[climate.get_room(prop.global_position)]).get_center())
		main.player.global_position = NavigationServer2D.map_get_closest_point(main.player.get_world_2d().navigation_map, middle)
		main.player.health.current = 100.0
		took = await wait_for(func() -> bool: return main.player.health.current < 100.0, 8.0)
		check(took >= 0.0, "%s: follows out of the gap after %.1f s, distance %.2f" % [EntityId.of(piece), took, Iso.distance(zombie.global_position, main.player.global_position)])
		zombie.queue_free()
		await get_tree().physics_frame


func test_it_stays_broken() -> void:
	var main := await start_game()
	await remove_zombies(main)
	var table := EntityId.of(_piece("/table@"))
	var crates := EntityId.of(_piece("/crates@"))
	_stand_at(main, _piece(table), &"axe")
	_piece(table).receive_hit(1000.0, main.player)
	_piece(crates).receive_hit(20.0, main.player)
	check(main.save_game() and main.load_game(), "saved")
	var piece := _piece(table)
	check(piece.is_broken and (piece.get_parent() as Prop).collision_layer == 0, "gone")
	check((piece.get_parent().get_node(^"Debris") as CanvasItem).visible, "splinters")
	check(_piece(crates).damage == 20.0 and not _piece(crates).is_broken, "half done stays half done")
	check(_around(main).get(&"firewood") == 1, "the wood is still there, once: %s" % _around(main))


## Enough to help, not so much that fuel stops being a question.
func test_how_much_wood_there_is() -> void:
	var main := await start_game()
	check(main != null, "")
	var total := {}
	var trees := 0
	var pieces := get_tree().get_nodes_in_group(&"furniture")
	for piece: Breakable in pieces:
		check(piece.get_parent().has_node(^"Debris") and not piece.yields.is_empty(), "%s is complete" % EntityId.of(piece))
		if piece.needs_axe:                       # living trees, a day's work with an axe
			trees += piece.yields[&"firewood"]
			continue
		for id in piece.yields:
			total[id] = total.get(id, 0) + piece.yields[id]
	print("        %d pieces of furniture: %s, and %d in the trees" % [pieces.size(), total, trees])
	check(total[&"firewood"] > 40 and total[&"firewood"] < 110, "firewood")
	check(trees > 100 and trees < 220, "in the trees")
