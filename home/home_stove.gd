class_name HomeStove
extends HeatSource
## The stove of the family. Using it opens a panel with everything one does at a stove: the
## fire, the wood that is left, how warm the rooms are, and cooking. See StovePanel.

signal opened(stove: HomeStove)

const RECIPES := "res://data/home/recipes/"

static var _recipes: Array[Recipe] = []


static func get_recipes() -> Array[Recipe]:
	if _recipes.is_empty():
		for file in ResourceLoader.list_directory(RECIPES):
			_recipes.append(load(RECIPES + file) as Recipe)
		_recipes.sort_custom(func(a: Recipe, b: Recipe) -> bool: return a.order < b.order)
	return _recipes


func get_action() -> String:
	return tr("ACTION_TEND_STOVE")


func get_subject() -> String:
	return "%s  %s" % [tr(type.name_key), _get_time_text() if is_burning else tr("STOVE_OUT")]


func interact(by: Node2D) -> void:
	interacted.emit(by)
	if by is Player:
		(by as Player).stove_opened.emit(self)


## Puts one more piece of `item` in. False if it is full or there is none.
func feed(item: ItemDefinition, stores: Stores, by: Node) -> bool:
	if not has_room() or not stores.take(item.id):
		return false
	add_fuel((item.find(FuelProperties) as FuelProperties).minutes)
	Sounds.play(&"fire_feed", global_position, by)
	return true


## Lights it, if somebody has something to do it with.
func light(stores: Stores, by: Node) -> bool:
	if is_burning or fuel_minutes <= 0.0:
		return false
	for grid in stores.grids:
		var igniter := _find_igniter(grid)
		if igniter != null:
			_use_igniter(igniter, grid)
			ignite(by)
			return true
	return false


## Things that burn, those that are good for nothing else first.
static func get_fuels(stores: Stores) -> Array[ItemStack]:
	return stores.find_all(func(item: ItemDefinition) -> bool: return item.find(FuelProperties) != null,
			func(item: ItemDefinition) -> float: return -item.properties.size() * 1000.0 + (100.0 if item.id == &"firewood" else 0.0))


## Hours that this stove burns with what is in it and all that is good for nothing but burning.
func get_fuel_hours(stores: Stores) -> float:
	var sum := fuel_minutes
	for grid in stores.grids:
		for stack in grid.stacks:
			if stack.item.properties.size() == 1 and stack.item.properties[0] is FuelProperties:
				sum += (stack.item.properties[0] as FuelProperties).minutes * stack.count
	return sum / type.burn_rate / 60.0


## What can be cooked now, as a list of things to do.
func get_cooking(player: Player) -> Array[Work]:
	var result: Array[Work] = []
	for recipe in get_recipes():
		var work := Work.new()
		var dish := ItemDatabase.get_item(recipe.makes)
		work.id = "cook_" + recipe.id
		work.title = tr(recipe.name_key) + ("  x%d" % recipe.count if recipe.count > 1 else "")
		work.text = (tr("RECIPE_PORTIONS") % recipe.count + "\n" if recipe.count > 1 else "") + "  ".join(dish.find(ConsumableProperties).describe())
		work.fuel_minutes = recipe.fuel_minutes
		work.icon = dish.icon
		work.action_key = "ACTION_COOK"
		work.costs = recipe.costs
		work.seconds = recipe.seconds
		work.sound = &"cook"
		work.posture = &"search"
		work.done_key = "NOTICE_COOKED"
		work.problem = "" if is_burning else tr("STOVE_NEEDS_FIRE")
		work.finish = _finish_cooking.bind(recipe, player)
		result.append(work)
	return result


func _finish_cooking(recipe: Recipe, player: Player) -> void:
	draw_heat(recipe.fuel_minutes)
	var stores := Stores.around(player)
	var made: Array[ItemStack] = []
	var left := recipe.count
	while left > 0:
		var stack := ItemDatabase.make(recipe.makes, left)
		left -= stack.count
		made.append(stack)
	if not recipe.leaves.is_empty():
		made.append(ItemDatabase.make(recipe.leaves))
	for stack in made:
		if not stores.put(stack):
			player.item_use.left_over.emit(stack)


## What only has to be put on the stove: snow, and what is frozen. The same as from the bag.
func get_heating(player: Player) -> Array[Work]:
	var result: Array[Work] = []
	for stack in Stores.around(player).find_all(func(item: ItemDefinition) -> bool: return _get_change(item) != null, func(item: ItemDefinition) -> float: return -item.weight_kg):
		var change := _get_change(stack.item)
		var made := ItemDatabase.get_item(change.becomes)
		var work := Work.new()
		work.id = "heat_" + stack.item.id
		work.title = tr(made.name_key)
		work.text = change.describe()[0]
		work.fuel_minutes = change.fuel_minutes
		work.icon = made.icon
		work.action_key = change.action_key
		work.costs = {stack.item.id: 1}
		work.seconds = change.use_seconds
		work.sound = change.use_sound
		work.posture = change.posture
		work.done_key = "NOTICE_COOKED"
		work.problem = "" if is_burning else tr("STOVE_NEEDS_FIRE")
		work.finish = func() -> void:
			draw_heat(change.fuel_minutes)
			var warm := ItemDatabase.make(change.becomes)
			if not Stores.around(player).put(warm):
				player.item_use.left_over.emit(warm)
		result.append(work)
	return result


static func _get_change(item: ItemDefinition) -> TransformProperties:
	var change := item.find(TransformProperties) as TransformProperties
	return change if change != null and change.place == TransformProperties.Place.FIRE else null
