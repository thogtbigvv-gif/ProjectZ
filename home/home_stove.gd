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
		work.text = "  ".join(dish.find(ConsumableProperties).describe())
		work.icon = dish.icon
		work.costs = recipe.costs
		work.seconds = recipe.seconds
		work.sound = &"cook"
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
	player.cooked.emit(recipe)
