class_name SessionState
extends RefCounted
## Turns the running session into plain data and back. Every entity describes itself
## with save_state() and load_state(); this only decides who is asked and in what order.
##
## Everything is stored under its EntityId, so the district can change between versions:
## what is missing from the save stays as the district has it.

## Name in the save -> group in the game, for everything that belongs to a place.
const PLACE: Dictionary[String, StringName] = {
	zombies = &"zombies", corpses = &"corpses", piles = &"ground_piles", doors = &"doors", rooms = &"room_climates", fires = &"heat_sources",
	windows = &"windows", containers = &"containers", furniture = &"furniture", traps = &"traps", snares = &"snares",
	lamps = &"street_lamps", salvage = &"salvage", ripeners = &"ripeners",
}


static func capture(main: Main) -> Dictionary:
	var data := capture_place(0, main)
	data.merge({
		settings = SandboxSettings.active.to_dict(),
		next_id = EntityId.next_number,
		player = main.player.save_state(),
		world = {clock = main.clock.save_state(), season = main.season.save_state(), weather = main.weather.save_state(), population = main.population.save_state(), events = main.events.save_state(), horde = main.horde.save_state(), renewal = main.renewal.save_state(), day_plan = main.day_plan.save_state(), long_night = main.long_night.save_state()},
		story = main.story.save_state(),
	})
	var home := Home.find(main)
	if home != null:
		data.home = home.save_state()
	if is_instance_valid(main.sister):
		data.sister = main.sister.save_state()
	if main.district.storeys != null:
		data.storeys = main.district.storeys.save_state()
	return data


## Everything on one floor of the block that can change. 0 is the ground floor with the whole
## settlement, see Storeys.
static func capture_place(level: int, main: Main) -> Dictionary:
	var place := {}
	for key: String in PLACE:
		place[key] = {}
		for thing in _find(main, level, PLACE[key]):
			if _is_worth_saving(thing):
				place[key][EntityId.of(thing)] = thing.call(&"save_state")
	return place


## Fills a freshly loaded district that has a player but nobody else.
static func restore(main: Main, data: Dictionary) -> void:
	EntityId.next_number = int(data.get("next_id", 1))
	main.clock.load_state(data.world.get("clock", {}))
	if data.world.has("season"):
		main.season.load_state(data.world.season)
	else:
		main.season.begin_late()
	main.weather.load_state(data.world.get("weather", {}))
	main.population.load_state(data.world.get("population", {}))
	main.events.load_state(data.world.get("events", {}))
	main.horde.load_state(data.world.get("horde", {}))
	main.renewal.load_state(data.world.get("renewal", {}))
	main.day_plan.load_state(data.world.get("day_plan", {}))
	# What was built brings containers, traps and stronger doors with it, so it comes first.
	main.story.load_state(data.get("story", {}))
	var home := Home.find(main)
	if home != null and data.has("home"):
		home.load_state(data.home)
	_restore_things(0, data, main)
	if not data.world.has("population"):         # from before anybody kept count: as if they had just fallen
		for corpse: Corpse in main.get_tree().get_nodes_in_group(&"corpses"):
			main.population.remember(corpse)
	if main.district.storeys != null:
		main.district.storeys.load_state(data.get("storeys", {}))
	for stack in main.player.load_state(data.player):
		main.item_drops.drop(stack, main.player.global_position)
	if is_instance_valid(main.sister):
		main.sister.load_state(data.get("sister", {}))
	if home != null and not data.has("home"):    # from before there was a home: they have just arrived
		home.begin()
	main.long_night.load_state(data.world.get("long_night", {}))
	_restore_zombies(data, main)
	# A spawn point that is neither known nor alive nor dead in the save is new in this version.
	# Nobody shall wake up beside one: those that would be too close come later, like all others.
	for point in main.district.get_spawn_points():
		if point.is_wanted() and main.population.count() < SandboxSettings.active.zombie_maximum and not main.population.knows(point) and not data.zombies.has(String(point.entity_id)) and not data.corpses.has(Corpse.id_for(point.entity_id)) \
				and Iso.distance(point.position, main.player.position) > main.population.config.keep_away_m:
			main.spawn_zombie(point.position, point.config, point.entity_id)


## Fills a floor that has just been built. An empty `place` leaves it as it was built.
static func restore_place(level: int, place: Dictionary, main: Main) -> void:
	_restore_things(level, place, main)
	_restore_zombies(place, main)


static func _restore_things(level: int, place: Dictionary, main: Main) -> void:
	var rooms: Dictionary = place.get("rooms", {})
	for climate: RoomClimate in _find(main, level, &"room_climates"):
		climate.load_state(rooms.get(EntityId.of(climate), {}))
	var fires: Dictionary = place.get("fires", {})
	for fire: HeatSource in _find(main, level, &"heat_sources"):
		fire.load_state(fires.get(EntityId.of(fire), {}))
	var piles: Dictionary = place.get("piles", {})
	for id: String in piles:
		main.item_drops.create_pile(SaveFile.unpack_point(piles[id].get("position")), StringName(id), StringName(piles[id].get("kind", "")))
	var corpses: Dictionary = place.get("corpses", {})
	for id: String in corpses:
		var corpse := Corpse.create(_config(corpses[id]), 0, StringName(id))
		main.district.sorted.add_child(corpse)
		corpse.load_state(corpses[id])
	# Containers include those of piles and corpses, so these must exist by now.
	_load_known(main, level, &"containers", place.get("containers", {}))
	for corpse: Corpse in _find(main, level, &"corpses"):       # a day may have passed since he left this floor
		if corpse.is_over(main.clock.minutes):
			corpse.queue_free()
	LootPlace.decide_all(main.get_tree())
	var furniture: Dictionary = place.get("furniture", {})
	for piece: Breakable in _find(main, level, &"furniture"):
		piece.load_state(furniture.get(EntityId.of(piece), {}))
	for pile: GroundPile in _find(main, level, &"ground_piles"):
		pile.watch()
	_load_known(main, level, &"doors", place.get("doors", {}))
	var windows: Dictionary = place.get("windows", {})
	for window: WindowPane in _find(main, level, &"windows"):
		window.load_state(windows.get(EntityId.of(window), {}))
	_load_known(main, level, &"traps", place.get("traps", {}))
	_load_known(main, level, &"snares", place.get("snares", {}))
	_load_known(main, level, &"street_lamps", place.get("lamps", {}))
	_load_known(main, level, &"salvage", place.get("salvage", {}))
	_load_known(main, level, &"ripeners", place.get("ripeners", {}))


static func _restore_zombies(place: Dictionary, main: Main) -> void:
	var zombies: Dictionary = place.get("zombies", {})
	for id: String in zombies:
		var state: Dictionary = zombies[id]
		main.spawn_zombie(SaveFile.unpack_point(state.get("position")), _config(state), StringName(id)).load_state(state)


## What the save does not know stays as the blueprints have it.
static func _load_known(main: Main, level: int, group: StringName, saved: Dictionary) -> void:
	for thing in _find(main, level, group):
		var id := EntityId.of(thing)
		if saved.has(id):
			thing.call(&"load_state", saved[id])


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


## Members of a group on one floor.
static func _find(main: Main, level: int, group: StringName) -> Array[Node]:
	var all := main.get_tree().get_nodes_in_group(group).filter(func(node: Node) -> bool: return not node.is_queued_for_deletion())
	var storeys := main.district.storeys
	if storeys == null or storeys.level == 0 and level == 0:
		return all                               # there is nothing else
	return all.filter(func(node: Node) -> bool:
		return storeys.level_at((node if node is Node2D else node.get_parent() as Node2D).global_position) == level)


## Of what there is a lot of, only what is not as it was.
static func _is_worth_saving(thing: Node) -> bool:
	if thing is HomeStove and (thing as HomeStove).soot > 0.0:
		return true
	if thing is HeatSource:
		return (thing as HeatSource).fuel_minutes > 0.0
	if thing is WindowPane:
		return (thing as WindowPane).is_broken or (thing as WindowPane).is_boarded
	if thing is LootContainer:
		return (thing as LootContainer).is_opened() or (thing as LootContainer).refills > 0
	if thing is Breakable:
		return (thing as Breakable).damage > 0.0
	if thing is Salvage:
		return (thing as Salvage).done > 0
	if thing is StreetLamp:
		return (thing as StreetLamp).minutes_left > 0.0
	return true


static func _config(state: Dictionary) -> ZombieConfig:
	return ZombieConfig.find(StringName(state.get("type", "walker")))
