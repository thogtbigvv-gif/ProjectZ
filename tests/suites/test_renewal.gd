extends TestSuite
## What the settlement gives again: emptied places, branches, crates from the air, and what cars
## and barrels are made of.


func after_each() -> void:
	SandboxSettings.active = SandboxSettings.new()
	await super()


func _begin() -> Main:
	SandboxSettings.active.needs_rate = 0.0
	var main := await start_game()
	await remove_zombies(main)
	main.renewal.rng.seed = 3
	main.clock.minutes = 12.0 * 60.0
	put(main.player, Iso.screen_to_tile(Home.find(main).get_centre()))
	return main


## On him and at his feet.
func _count(main: Main, id: StringName) -> int:
	var sum := main.player.inventory.grid.count_of(id)
	for pile: GroundPile in get_tree().get_nodes_in_group(&"ground_piles"):
		sum += pile.container.get_grid().count_of(id) if pile.kind.is_empty() else 0
	return sum


func _get_places() -> Array[LootContainer]:
	var result: Array[LootContainer] = []
	for container: LootContainer in get_tree().get_nodes_in_group(&"containers"):
		if container.get_parent() is Prop and Renewal.can_refill(container):
			result.append(container)
	return result


func _empty(container: LootContainer) -> void:
	for stack: ItemStack in container.get_grid().stacks.duplicate():
		container.get_grid().remove(stack)


# --- emptied places -------------------------------------------------------------------------------------

func test_others_leave_something_where_he_took_everything() -> void:
	var main := await _begin()
	var places := _get_places()
	check(places.size() > 60, "%d places that others can get at" % places.size())
	for one in places:
		_empty(one)
	for day in main.renewal.empty_days:
		main.renewal.dawn()
		check(places.all(func(one: LootContainer) -> bool: return one.is_spent()), "nothing after %d days" % day)
	var back: Array[int] = []
	for _day in 8:
		main.renewal.dawn()
		back.append(places.filter(func(one: LootContainer) -> bool: return not one.is_opened()).size())
	check(back[0] > 0 and back[0] < places.size() / 2, "then some, not all at once: %s" % [back])
	check(back[7] > places.size() * 0.6, "and most of them in time: %d of %d" % [back[7], places.size()])
	var filled := places.filter(func(one: LootContainer) -> bool: return not one.is_opened())
	check(filled.all(func(one: LootContainer) -> bool: return not (one.get_parent() as Prop).is_open and one.get_work_seconds() > 0.0), "one has to search them again, and sees that")
	var finds := 0
	for one: LootContainer in filled:
		finds += one.get_grid().stacks.size()
	check(finds > filled.size() * 0.3 and finds < filled.size() * 1.6, "a little in each: %d in %d" % [finds, filled.size()])


func test_what_stays_as_it_is() -> void:
	var main := await _begin()
	for container: LootContainer in get_tree().get_nodes_in_group(&"containers"):
		if container.is_familiar or not container.get_parent() is Prop:
			check(not Renewal.can_refill(container), "%s is nobody else's business" % EntityId.of(container))
		elif container.get_loot() != null and not container.get_loot().certain.is_empty():
			check(not Renewal.can_refill(container), "what the story needs is there once: %s" % EntityId.of(container))
	var places := _get_places()
	var half_full := places[0]
	half_full.get_grid().add(ItemDatabase.make(&"rag"))
	for _day in 30:
		main.renewal.dawn()
	check(half_full.refills == 0, "where he left something, nobody adds to it")
	check(places[1].refills == 0 and not places[1].is_opened(), "nor where he has never been")


func test_never_before_his_eyes() -> void:
	var main := await _begin()
	var place := _get_places()[0]
	_empty(place)
	put(main.player, Iso.screen_to_tile(place.global_position) + Vector2(0.4, 0.4))
	for _day in 30:
		main.renewal.dawn()
	check(place.is_spent(), "he stands in front of it")


func test_it_can_be_switched_off() -> void:
	SandboxSettings.active.renewal = 0.0
	var main := await _begin()
	var place := _get_places()[0]
	_empty(place)
	for _day in 40:
		main.renewal.dawn()
	check(place.is_spent() and get_tree().get_node_count_in_group(&"ground_piles") == 0, "nothing comes back")


func test_it_happens_at_dawn() -> void:
	var main := await _begin()
	var place := _get_places()[0]
	_empty(place)
	main.renewal.is_paused = false
	main.renewal.empty_days = 0
	main.renewal.refill_chance = 1.0
	main.clock.minutes = (24.0 + 4.9) * 60.0
	main.renewal._on_ticked()
	check(place.is_spent(), "not in the night")
	main.clock.minutes += 12.0
	main.renewal._on_ticked()
	check(not place.is_opened(), "but at five in the morning")


# --- branches -------------------------------------------------------------------------------------------------

func test_the_wind_brings_down_branches() -> void:
	var main := await _begin()
	main.renewal.dawn()
	var piles := get_tree().get_nodes_in_group(&"ground_piles")
	check(piles.size() == 1 and (piles[0] as GroundPile).kind == &"branches", "one after a calm night")
	for _day in 20:
		main.renewal._has_stormed = true
		main.renewal.dawn()
	piles = get_tree().get_nodes_in_group(&"ground_piles")
	check(piles.size() == main.renewal.most_lying, "%d, and no more than that" % piles.size())
	var pile := piles[0] as GroundPile
	put(main.player, Iso.screen_to_tile(pile.global_position))
	await seconds(0.3)
	check(pile.container.get_action() == tr("ACTION_PICK_UP") and tr("ITEM_FIREWOOD") in pile.container.get_subject(), pile.container.get_prompt())
	var before := main.player.inventory.grid.count_of(&"firewood")
	pile.container.interact(main.player)
	check(main.player.inventory.grid.count_of(&"firewood") > before, "good dry wood")
	await get_tree().process_frame
	check(not is_instance_valid(pile), "and it is gone")


# --- crates ----------------------------------------------------------------------------------------------------

func test_a_crate_from_the_air() -> void:
	var main := await _begin()
	put(main.player, Vector2(26.0, 24.0))
	await seconds(0.2)
	var fell: Array[GroundPile] = []
	main.events.crate_fell.connect(func(pile: GroundPile) -> void: fell.append(pile))
	var heard: Array[float] = []
	var on_noise := func(at: Vector2, radius: float, _source: Node) -> void:
		if not fell.is_empty() or radius > 30.0:
			heard.append(Iso.distance(at, main.player.global_position))
	NoiseBus.noise_made.connect(on_noise)
	check(main.events.work.run("crate"), "it comes")
	check(not main.events.work.run("crate"), "one at a time")
	await seconds(9.5)
	NoiseBus.noise_made.disconnect(on_noise)
	check(fell.size() == 1 and heard.size() == 1 and heard[0] > 20.0, "all of them hear it hit the ground: %s" % [heard])
	var crate := fell[0]
	check(not crate.container.is_opened() and crate.container.get_work_seconds() > 1.0, "it is nailed up")
	check(crate.container.get_action() == tr("ACTION_SEARCH") and tr("CONTAINER_CRATE") in crate.container.get_subject(), crate.container.get_prompt())
	var state: Dictionary = JSON.parse_string(JSON.stringify(SessionState.capture(main)))
	main.start_session(SandboxSettings.from_dict(state.settings), state)
	var crates := get_tree().get_nodes_in_group(&"ground_piles").filter(func(pile: GroundPile) -> bool: return not pile.is_queued_for_deletion() and pile.kind == &"crate")
	check(crates.size() == 1, "it is still there after loading")
	crate = crates[0]
	check(not crate.container.is_opened(), "and still nailed up")
	crate.container.interact(main.player)
	var grid := crate.container.get_grid()
	check(grid.stacks.size() >= 6 and grid.count_of(&"wooden_plank") == 2 and grid.count_of(&"felt") == 2, "the boards, the cloth and what was in it: %d" % grid.stacks.size())
	state = JSON.parse_string(JSON.stringify(SessionState.capture(main)))
	main.start_session(SandboxSettings.from_dict(state.settings), state)
	crates = get_tree().get_nodes_in_group(&"ground_piles").filter(func(pile: GroundPile) -> bool: return not pile.is_queued_for_deletion() and pile.kind == &"crate")
	check(crates.size() == 1 and (crates[0] as GroundPile).container.get_grid().stacks.size() == grid.stacks.size(), "opened and saved")
	_empty((crates[0] as GroundPile).container)
	await get_tree().process_frame
	check(not is_instance_valid(crates[0]), "nothing is left of it")


# --- cars and barrels ----------------------------------------------------------------------------------------------

func _get_salvage(part: String) -> Salvage:
	for one: Salvage in get_tree().get_nodes_in_group(&"salvage"):
		if part in EntityId.of(one):
			return one
	return null


func test_taking_a_car_apart() -> void:
	var main := await _begin()
	var car := _get_salvage("car_blue_x")
	var player := main.player
	var before := ((car.get_parent() as Prop).get_node(^"Visual") as DepthSlicedSprite2D).texture
	check(car.get_action().is_empty() and tr("ITEM_CROWBAR") in car.get_subject(), "not with bare hands: %s" % car.get_subject())
	var hammer := ItemDatabase.make(&"hammer")
	player.inventory.grid.add(hammer)
	put(player, Iso.screen_to_tile(stand_before(car)))
	player.face(Iso.direction(player.global_position, car.global_position))
	await seconds(0.3)
	check(player.interactor.focus == car, "he is offered it: %s" % player.interactor.focus)
	var worn := hammer.durability
	for step in car.steps.size():
		check(car.get_action() == tr("ACTION_TAKE_APART") and "%d/%d" % [step + 1, car.steps.size()] == car.get_subject(), car.get_prompt())
		check(await use_up(player), "piece %d" % step)
		check(car.done == step + 1, "is off")
	check(car.is_spent() and hammer.durability < worn, "it costs the hammer something")
	check(_count(main, &"sheet_metal") == 1 and _count(main, &"wire") == 1 and _count(main, &"nails") == 2, "metal, wire, nails")
	check(((car.get_parent() as Prop).get_node(^"Visual") as DepthSlicedSprite2D).texture != before, "one can see it")
	player.interactor.refresh()
	check(player.interactor.focus != car, "nothing more to do here")
	var container := (car.get_parent() as Prop).get_node(^"Container") as LootContainer
	container.interact(player)
	check(((car.get_parent() as Prop).get_node(^"Visual") as DepthSlicedSprite2D).texture == car.stripped_picture, "also after somebody has opened its door")
	var state: Dictionary = JSON.parse_string(JSON.stringify(SessionState.capture(main)))
	main.start_session(SandboxSettings.from_dict(state.settings), state)
	car = _get_salvage("car_blue_x")
	check(car.is_spent() and ((car.get_parent() as Prop).get_node(^"Visual") as DepthSlicedSprite2D).texture == car.stripped_picture, "and after loading")


func test_there_is_enough_to_take_apart() -> void:
	await _begin()
	var all := get_tree().get_nodes_in_group(&"salvage")
	check(all.size() >= 16, "%d cars and barrels" % all.size())
	var sum := {}
	for one: Salvage in all:
		check(one.stripped_picture != null and not one.steps.is_empty(), EntityId.of(one))
		for step in one.steps:
			for entry in step.split(", "):
				var id := StringName(entry.get_slice(" ", 0))
				check(ItemDatabase.get_item(id) != null, "%s exists" % id)
				sum[id] = sum.get(id, 0.0) + entry.get_slice(" ", 1).to_float()
	print("        in all cars and barrels: %s" % [sum])


func test_tools_can_be_anywhere_on_him() -> void:
	var main := await _begin()
	var player := main.player
	check(Tools.find(player, &"pry") == null, "none")
	player.inventory.grid.load_array([])
	var hammer := ItemDatabase.make(&"hammer")
	player.inventory.grid.add(hammer)
	check(Tools.find(player, &"pry") == hammer, "in the bag")
	var crowbar := ItemDatabase.make(&"crowbar")
	player.inventory.grid.add(crowbar)
	check(Tools.find(player, &"pry") == crowbar, "the better one first")
	player.inventory.equip(crowbar)
	check(Tools.find(player, &"pry") == crowbar, "in the hand")
	crowbar.durability = 2.0
	Tools.wear(player, crowbar, 5.0)
	check(player.inventory.get_equipped(ItemDefinition.Slot.HAND) == null, "until it breaks")
	hammer.durability = 2.0
	Tools.wear(player, hammer, 5.0)
	check(player.inventory.grid.count_of(&"hammer") == 0, "in the bag as well")
	for kind in Tools.KINDS:
		check(not Tools.get_names(kind).is_empty(), "%s has a name" % kind)
