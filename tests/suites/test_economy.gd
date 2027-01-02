extends TestSuite
## Seven days of looting, day by day: how much is out there, how much is brought home, how much is
## still unexplored, and whether two people can live on it. Different players search different
## amounts of places a day; the way is always to the nearest one.
##
## Not a person: nobody is in the way here, no bag is full for long and nothing burns on the stove.
## The numbers are what the settlement has to offer, docs/LOOT_AUDIT_076.md says how they compare.

const DAYS := 7
## What the two of them eat in a day of 60 minutes.
const FOOD_A_DAY := 185.0
const FIRE_MINUTES_A_DAY := 420.0
const MATERIALS: Array[StringName] = [&"wooden_plank", &"nails", &"felt", &"sheet_metal", &"wire", &"duct_tape"]
const MEDICINE: Array[StringName] = [&"bandage", &"painkillers", &"antiseptic", &"first_aid_kit"]

var _main: Main


func after_each() -> void:
	SandboxSettings.active = SandboxSettings.new()
	_main = null
	await super()


func _begin(world: int) -> void:
	if _main != null:                              # or the last world would be searched as well
		_main.queue_free()
		await get_tree().process_frame
	SandboxSettings.active.needs_rate = 0.0
	SandboxSettings.active.world_seed = world
	_main = await start_game()
	await remove_zombies(_main)
	_main.renewal.rng.seed = world
	_go_home()


func _go_home() -> void:
	_main.district.storeys.go_to(_main.player, 0)
	put(_main.player, Iso.screen_to_tile(Home.find(_main).get_centre()))


## All that can be searched on the floor he is on; only that one is there.
func _get_here() -> Array[LootContainer]:
	var level := _main.district.storeys.level
	var result: Array[LootContainer] = []
	for one: LootContainer in get_tree().get_nodes_in_group(&"containers"):
		if not one.is_queued_for_deletion() and one.get_parent() is Prop and one.get_loot() != null and not one.is_familiar and one.enabled \
				and not one.has_node(^"../Neighbour") and Storeys.level_of(one, one.global_position) == level:
			result.append(one)
	return result


func _on_every_floor(what: Callable) -> void:
	for level in _main.district.storeys.plans.size():
		_main.district.storeys.go_to(_main.player, level)
		await get_tree().physics_frame
		what.call(_get_here())
	_go_home()
	await get_tree().physics_frame


func _satiety(item: ItemDefinition) -> float:
	var eaten := item.find(ConsumableProperties) as ConsumableProperties
	if eaten == null and item.category == ItemDefinition.Category.FOOD and item.find(TransformProperties) != null:
		eaten = ItemDatabase.get_item((item.find(TransformProperties) as TransformProperties).becomes).find(ConsumableProperties) as ConsumableProperties
	return maxf(eaten.satiety, 0.0) if eaten != null else 0.0


## Closed places by ID, with what is in them. Looks without touching.
func _survey() -> Dictionary[String, Dictionary]:
	var closed: Dictionary[String, Dictionary] = {}
	await _on_every_floor(func(here: Array[LootContainer]) -> void:
		for one in here:
			if not one.is_opened():
				var inside := {}
				for stack in one._find_contents():
					inside[stack.item.id] = inside.get(stack.item.id, 0) + stack.count
				closed[EntityId.of(one)] = inside)
	return closed


## Days of food they have at home when it begins, eaten as it is.
func _get_supplies() -> float:
	var sum := 0.0
	for grid in Home.find(_main).get_stores().grids:
		for stack: ItemStack in grid.stacks:
			sum += _satiety(stack.item) * stack.count / FOOD_A_DAY
	return sum


## Goes through `wanted` places, floor by floor, and takes everything but the empty bottles.
func _loot(wanted: int, bag: Dictionary[StringName, int]) -> int:
	var left := [wanted]
	await _on_every_floor(func(here: Array[LootContainer]) -> void:
		var at := _main.player.global_position
		here = here.filter(func(one: LootContainer) -> bool: return not one.is_opened())
		while left[0] > 0 and not here.is_empty():
			var next: LootContainer = here.reduce(func(best: LootContainer, one: LootContainer) -> LootContainer:
				return one if at.distance_squared_to(one.global_position) < at.distance_squared_to(best.global_position) else best)
			here.erase(next)
			at = next.global_position
			left[0] -= 1
			for stack: ItemStack in next.get_grid().stacks.duplicate():
				if stack.item.id != &"empty_bottle":
					bag[stack.item.id] = bag.get(stack.item.id, 0) + stack.count
					next.get_grid().remove(stack))
	return wanted - left[0]


## One week. `places_a_day` is as many as he gets through on each day.
func _live(player: String, world: int, places_a_day: Array[int]) -> Array[Dictionary]:
	await _begin(world)
	var days: Array[Dictionary] = []
	var all: int = (await _survey()).size()
	var stock := {food = _get_supplies(), fire = 0.0, medicine = 0}
	var at_home: float = stock.food
	check(at_home > 1.0 and at_home < 5.0, "they do not begin with nothing: food for %.1f days" % at_home)
	for day in range(1, DAYS + 1):
		var closed := await _survey()
		var bag: Dictionary[StringName, int] = {}
		var today := {
			closed = closed.size(), full = closed.values().filter(func(inside: Dictionary) -> bool: return not inside.is_empty()).size(),
			food = 0.0, material = 0, lacks_food = 0.0, searched = await _loot(places_a_day[day - 1], bag),
		}
		for id in bag:
			var item := ItemDatabase.get_item(id)
			today.food += _satiety(item) * bag[id] / FOOD_A_DAY
			today.material += bag[id] if id in MATERIALS else 0
			stock.fire += (item.find(FuelProperties) as FuelProperties).minutes * bag[id] / FIRE_MINUTES_A_DAY if id in [&"firewood", &"coal"] else 0.0
			stock.medicine += bag[id] if id in MEDICINE else 0
		stock.food += today.food
		today.lacks_food = maxf(1.0 - stock.food, 0.0)
		stock.food = maxf(stock.food - 1.0, 0.0)
		stock.fire = maxf(stock.fire - 1.0, 0.0)
		today.merge(stock.duplicate(), false)
		today.stock = stock.food
		today.left = closed.size() - today.searched
		days.append(today)
		print("        %-8s day %d: %3d of %d closed, %3d hold something | searched %3d | brought food for %4.1f days, %2d material | %3d unexplored | stock: food %4.1f, fire %4.1f days, medicine %d" % [
				player, day, today.closed, all, today.full, today.searched, today.food, today.material, today.left, stock.food, stock.fire, stock.medicine])
		_main.renewal.dawn()
	return days


# --- what the house is built from ---------------------------------------------------------------------

## Everything that can be built has to be out there somewhere: in cupboards, in cars, in fridges and shelves.
## What turns up again later comes on top.
func test_enough_to_build_the_house() -> void:
	const WORLDS := 3
	var there := {}
	var add := func(id: StringName, count: float) -> void: there[id] = there.get(id, 0.0) + count / WORLDS
	for world in WORLDS:
		await _begin(40 + world)
		for inside: Dictionary in (await _survey()).values():
			for id: StringName in inside:
				add.call(id, inside[id])
		for grid in Home.find(_main).get_stores().grids:
			for stack: ItemStack in grid.stacks:
				add.call(stack.item.id, stack.count)
		await _on_every_floor(func(_here: Array[LootContainer]) -> void:
			var level := _main.district.storeys.level
			for one: Breakable in get_tree().get_nodes_in_group(&"furniture"):
				var prop := one.get_parent() as Node2D
				if not one.needs_axe and Storeys.level_of(prop, prop.global_position) == level and District.building_at(prop) != Home.find(_main).building:
					for id in one.yields:
						add.call(id, one.yields[id])
			if level == 0:
				for one: Salvage in get_tree().get_nodes_in_group(&"salvage"):
					for line in one.steps:
						for entry in line.split(", "):
							add.call(StringName(entry.get_slice(" ", 0)), entry.get_slice(" ", 1).to_float()))
	var needed := {}
	for upgrade in Home.get_upgrades():
		for level in range(1, upgrade.levels + 1):
			var costs := upgrade.get_step(level).costs
			for id in costs:
				needed[id] = needed.get(id, 0) + costs[id]
	for id: StringName in needed:
		print("        the whole house: %d %s, out there %.1f" % [needed[id], id, there.get(id, 0.0)])
		if id not in [&"onion", &"hare_pelt"]:          # one is grown, the other comes out of a snare
			check(there.get(id, 0.0) >= needed[id] * 0.9, "%d %s are needed, %.1f are there" % [needed[id], id, there.get(id, 0.0)])


# --- the players ---------------------------------------------------------------------------------------

## Everything on the first two days. In 0.7.5 there was nothing at all to be found on days 3 and 4.
func test_who_takes_everything_at_once() -> void:
	for world in [11, 12]:
		var days := await _live("rushes", world, [110, 110, 110, 110, 110, 110, 110])
		check(days[1].left == 0, "after two days he has been everywhere")
		var later := days.slice(2)
		check(later.all(func(day: Dictionary) -> bool: return day.full >= 8), "there is a reason to go out on every day: %s" % [later.map(func(day: Dictionary) -> int: return day.full)])
		check(later.all(func(day: Dictionary) -> bool: return day.full <= 20 and day.food < 1.5), "but it is no second settlement")
		check(later.reduce(func(sum: float, day: Dictionary) -> float: return sum + day.food, 0.0) < later.size() * 0.8, "and nobody can live on that alone")
		check(later.any(func(day: Dictionary) -> bool: return day.material > 0), "material for the house among it")
		check(days.all(func(day: Dictionary) -> bool: return day.lacks_food <= 0.0), "who has collected everything does not starve in the week")


func test_who_searches_steadily() -> void:
	var days := await _live("steady", 13, [36, 25, 28, 30, 32, 28, 28])
	check(days[6].closed >= 15, "on the seventh day there is still something he has not seen: %d" % days[6].closed)
	check(days.slice(1).all(func(day: Dictionary) -> bool: return day.stock > 0.5), "they get by: %s" % [days.map(func(day: Dictionary) -> String: return "%.1f" % day.stock)])
	check(days[2].full > days[4].full and days[4].full > days[6].full, "and it does get less: %s" % [days.map(func(day: Dictionary) -> int: return day.full)])

	# And the week is long enough for the great cold, see Readiness.
	SandboxSettings.active.needs_rate = 1.0
	var food: float = days[6].stock * FOOD_A_DAY / Readiness.get_food_a_day()
	check(food >= _main.season.hold_days, "what is left feeds them until the thaw: %.1f days" % food)
	var fire: float = days[6].fire * FIRE_MINUTES_A_DAY / 60.0 / (load("res://data/heat/home_stove_better.tres") as HeatSourceType).burn_rate
	check(fire >= _main.season.hold_days * Readiness.FIRE_HOURS, "and keeps the better stove burning: %.0f hours" % fire)


func test_who_is_careful() -> void:
	var days := await _live("careful", 14, [16, 14, 12, 12, 12, 12, 12])
	check(days[6].closed > 70, "most of it is still to be explored: %d" % days[6].closed)
	check(days.slice(1).all(func(day: Dictionary) -> bool: return day.lacks_food <= 0.0), "even so they have enough to eat: %s" % [days.map(func(day: Dictionary) -> String: return "%.1f" % day.stock)])


# --- nothing is lost and nothing comes from nowhere --------------------------------------------------------

## Looting one place takes nothing out of another, whatever the order.
func test_one_place_does_not_empty_another() -> void:
	await _begin(15)
	var before := await _survey()
	await _loot(30, {})
	var after := await _survey()
	check(after.size() == before.size() - 30, "thirty fewer: %d, %d" % [before.size(), after.size()])
	for id in after:
		check(after[id] == before[id], "%s is as it was" % id)


## Neither refills anything nor forgets anything, on any floor.
func test_saving_and_loading_in_the_middle_of_the_week() -> void:
	await _begin(16)
	for _day in 3:
		await _loot(70, {})
		_main.renewal.dawn()
	var before := await _survey()
	check(before.size() > 5, "some are closed: %d" % before.size())
	for _time in 2:
		var state: Dictionary = JSON.parse_string(JSON.stringify(SessionState.capture(_main)))
		_main.start_session(SandboxSettings.from_dict(state.settings), state)
		await seconds(0.2)
		var after := await _survey()
		check(after.keys().all(func(id: String) -> bool: return before.has(id)) and after.size() == before.size(), "the same are closed: %d, %d" % [before.size(), after.size()])
		for id in after:
			check(before.has(id) and after[id] == before[id], "%s holds the same" % id)
