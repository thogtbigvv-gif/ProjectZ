class_name SessionState
extends RefCounted
## Turns the running session into plain data and back. Every entity describes itself
## with save_state() and load_state(); this only decides who is asked and in what order.
##
## Everything is stored under its EntityId, so the district can change between versions:
## what is missing from the save stays as the district has it.


static func capture(main: Main) -> Dictionary:
	var data := {
		settings = SandboxSettings.active.to_dict(),
		next_id = EntityId.next_number,
		player = main.player.save_state(),
		zombies = _collect(main, &"zombies"),
		corpses = _collect(main, &"corpses"),
		piles = _collect(main, &"ground_piles"),
		doors = _collect(main, &"doors"),
		world = {clock = main.clock.save_state(), weather = main.weather.save_state(), population = main.population.save_state()},
		rooms = _collect(main, &"room_climates"),
		fires = {},
		windows = {},
		containers = {},
		furniture = {},
		traps = _collect(main, &"traps"),
		snares = _collect(main, &"snares"),
		story = main.story.save_state(),
	}
	var home := Home.find(main)
	if home != null:
		data.home = home.save_state()
	if is_instance_valid(main.sister):
		data.sister = main.sister.save_state()
	for fire: HeatSource in main.get_tree().get_nodes_in_group(&"heat_sources"):
		if fire.fuel_minutes > 0.0:
			data.fires[EntityId.of(fire)] = fire.save_state()
	for window: WindowPane in main.get_tree().get_nodes_in_group(&"windows"):
		if window.is_broken or window.is_boarded:
			data.windows[EntityId.of(window)] = window.save_state()
	for container: LootContainer in main.get_tree().get_nodes_in_group(&"containers"):
		if container.is_opened():
			data.containers[EntityId.of(container)] = container.save_state()
	for furniture: Breakable in main.get_tree().get_nodes_in_group(&"furniture"):
		if furniture.damage > 0.0:
			data.furniture[EntityId.of(furniture)] = furniture.save_state()
	return data


## Fills a freshly loaded district that has a player but nobody else.
static func restore(main: Main, data: Dictionary) -> void:
	EntityId.next_number = int(data.get("next_id", 1))
	main.clock.load_state(data.world.get("clock", {}))
	main.weather.load_state(data.world.get("weather", {}))
	main.population.load_state(data.world.get("population", {}))
	# What was built brings containers, traps and stronger doors with it, so it comes first.
	main.story.load_state(data.get("story", {}))
	var home := Home.find(main)
	if home != null and data.has("home"):
		home.load_state(data.home)
	for climate: RoomClimate in main.get_tree().get_nodes_in_group(&"room_climates"):
		climate.load_state(data.rooms.get(EntityId.of(climate), {}))
	for fire: HeatSource in main.get_tree().get_nodes_in_group(&"heat_sources"):
		fire.load_state(data.fires.get(EntityId.of(fire), {}))
	for id: String in data.piles:
		main.item_drops.create_pile(SaveFile.unpack_point(data.piles[id].get("position")), StringName(id))
	for id: String in data.corpses:
		var corpse := Corpse.create(_config(data.corpses[id]), 0, StringName(id))
		main.district.sorted.add_child(corpse)
		corpse.load_state(data.corpses[id])
		if not data.world.has("population"):     # from before anybody kept count: as if they had just fallen
			main.population.remember(corpse)
	# Containers include those of piles and corpses, so these must exist by now.
	for container: LootContainer in main.get_tree().get_nodes_in_group(&"containers"):
		var id := EntityId.of(container)
		if data.containers.has(id):
			container.load_state(data.containers[id])
	LootPlace.decide_all(main.get_tree())
	for furniture: Breakable in main.get_tree().get_nodes_in_group(&"furniture"):
		furniture.load_state(data.furniture.get(EntityId.of(furniture), {}))
	for pile: GroundPile in main.get_tree().get_nodes_in_group(&"ground_piles"):
		pile.watch()
	for door: Door in main.get_tree().get_nodes_in_group(&"doors"):
		var id := EntityId.of(door)
		if data.doors.has(id):
			door.load_state(data.doors[id])
	for window: WindowPane in main.get_tree().get_nodes_in_group(&"windows"):
		window.load_state(data.windows.get(EntityId.of(window), {}))
	for group: StringName in [&"traps", &"snares"]:
		var saved: Dictionary = data.get(String(group), {})
		for thing: Node in main.get_tree().get_nodes_in_group(group):
			if saved.has(EntityId.of(thing)):
				thing.call(&"load_state", saved[EntityId.of(thing)])
	for stack in main.player.load_state(data.player):
		main.item_drops.drop(stack, main.player.global_position)
	if is_instance_valid(main.sister):
		main.sister.load_state(data.get("sister", {}))
	if home != null and not data.has("home"):    # from before there was a home: they have just arrived
		home.begin()
	for id: String in data.zombies:
		var state: Dictionary = data.zombies[id]
		main.spawn_zombie(SaveFile.unpack_point(state.get("position")), _config(state), StringName(id)).load_state(state)
	# A spawn point that is neither known nor alive nor dead in the save is new in this version.
	# Nobody shall wake up beside one: those that would be too close come later, like all others.
	for point in main.district.get_spawn_points():
		if point.is_wanted() and main.population.count() < SandboxSettings.active.zombie_maximum and not main.population.knows(point) and not data.zombies.has(String(point.entity_id)) and not data.corpses.has(Corpse.id_for(point.entity_id)) \
				and Iso.distance(point.position, main.player.position) > main.population.config.keep_away_m:
			main.spawn_zombie(point.position, point.config, point.entity_id)


## The district may have been furnished since the save was written. Nobody shall wake up
## inside a cupboard: whoever is further than this from walkable ground is moved there.
static func free_the_stuck(main: Main) -> void:
	const TOLERANCE_M := 0.3
	const GAP_M := 1.2                         # broken furniture leaves a hole in the map, too
	var district := main.district
	var map := district.get_world_2d().navigation_map
	while not PathFollower.is_map_ready(map):
		await main.get_tree().physics_frame
		if not is_instance_valid(district) or main.district != district:
			return
	var bodies: Array[Node2D] = [main.player]
	bodies.append_array(main.get_tree().get_nodes_in_group(&"zombies").filter(func(zombie: Node) -> bool: return zombie is Zombie))
	var gaps := main.get_tree().get_nodes_in_group(&"furniture").filter(func(furniture: Breakable) -> bool: return furniture.is_broken)
	for body in bodies:
		if gaps.any(func(gap: Breakable) -> bool: return Iso.distance((gap.get_parent() as Node2D).global_position, body.global_position) < GAP_M):
			continue
		var free := NavigationServer2D.map_get_closest_point(map, body.global_position)
		if Iso.distance(body.global_position, free) > TOLERANCE_M:
			body.global_position = free
			body.reset_physics_interpolation()


static func _collect(main: Main, group: StringName) -> Dictionary:
	var result := {}
	for node in main.get_tree().get_nodes_in_group(group):
		if not node.is_queued_for_deletion():
			result[EntityId.of(node)] = node.call(&"save_state")
	return result


static func _config(state: Dictionary) -> ZombieConfig:
	return ZombieConfig.find(StringName(state.get("type", "walker")))
