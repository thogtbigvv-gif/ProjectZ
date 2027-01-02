class_name HomeStove
extends HeatSource
## The stove of the family. Using it opens a panel with everything one does at a stove: the
## fire, the wood that is left, how warm the rooms are, and cooking. See StovePanel.

signal opened(stove: HomeStove)

const PICTURE_FLUE := preload("res://assets/prototype/ui/works/flue.png")
## Minutes of fire after which the flue is full.
const SOOTY_AFTER := 5.0 * 24.0 * 60.0
## So full, and it begins to matter.
const MATTERS_FROM := 0.5
## The part of the warmth that a full flue costs.
const LOST_BY_SOOT := 0.4
## Share of the time that snow still takes in the boiler.
const BOILER := 0.3

## 0 to 1.
var soot := 0.0


static func get_recipes() -> Array[Recipe]:
	return Recipe.get_all([Recipe.Place.STOVE])


func get_warmth_when_lit() -> float:
	return super() * (1.0 - LOST_BY_SOOT * clampf((soot - MATTERS_FROM) / (1.0 - MATTERS_FROM), 0.0, 1.0))


func needs_sweeping() -> bool:
	return soot >= MATTERS_FROM


func get_sweeping() -> Work:
	var work := Work.new()
	work.id = "flue"
	work.title = tr("WORK_SWEEP_FLUE")
	work.short_title = work.title
	work.icon = PICTURE_FLUE
	work.text = tr("WORK_SWEEP_FLUE_TEXT")
	work.action_key = "ACTION_SWEEP"
	work.deed = &"repair"
	var season := Season.find(self)
	if season == null or not season.is_shut_in():        # then a branch on a rope has to do
		work.costs = {&"rag": 1}
	work.seconds = 5.0
	work.sound = &"rustle"
	work.problem = tr("STOVE_TOO_HOT") if is_burning else ""
	work.finish = func() -> void: soot = 0.0
	return work


func pass_time(minutes: float) -> void:
	if is_burning:
		soot = minf(soot + minf(maxf(minutes, 0.0), get_minutes_left()) / SOOTY_AFTER, 1.0)
	super(minutes)


func save_state() -> Dictionary:
	return super().merged({soot = snappedf(soot, 0.0001)})


func load_state(state: Dictionary) -> void:
	super(state)
	soot = clampf(float(state.get("soot", 0.0)), 0.0, 1.0)


func _on_ticked() -> void:
	if is_burning:
		soot = minf(soot + GameClock.TICK_MINUTES / SOOTY_AFTER, 1.0)
	super()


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
	var home := Home.find(self)
	var pace := 1.0 - home.get_value(&"kitchen") if home != null else 1.0
	for recipe in get_recipes():
		var work := Work.new()
		var dish := ItemDatabase.get_item(recipe.makes)
		work.id = "cook_" + recipe.id
		work.title = tr(recipe.get_name_key()) + ("  x%d" % recipe.count if recipe.count > 1 else "")
		work.text = (tr("RECIPE_PORTIONS") % recipe.count + "\n" if recipe.count > 1 else "") + Crafting.describe(dish)
		work.fuel_minutes = recipe.fuel_minutes
		work.icon = dish.get_small_icon()
		work.action_key = "ACTION_COOK"
		work.deed = &"cook"
		work.costs = recipe.costs
		work.seconds = recipe.seconds * pace
		work.sound = &"cook"
		work.posture = &"search"
		work.done_key = "NOTICE_COOKED"
		recipe.demand(work, player)
		if work.problem.is_empty() and not is_burning:
			work.problem = tr("STOVE_NEEDS_FIRE")
		work.finish = _finish_cooking.bind(recipe, player)
		result.append(work)
	return result


func _finish_cooking(recipe: Recipe, player: Player) -> void:
	draw_heat(recipe.fuel_minutes)
	var stores := Stores.around(player)
	var pieces := recipe.count + int(recipe.count > 1 and randf() < player.skills.get_bonus(&"extra_portion") + _get_portions())
	for stack in recipe.make(pieces, 1.0):
		if not stores.put(stack):
			player.item_use.left_over.emit(stack)


## Chance of one portion more, for somebody with a proper kitchen.
func _get_portions() -> float:
	var home := Home.find(self)
	return home.get_value(&"portions") if home != null else 0.0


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
		var boils := home_has_boiler()
		var fuel := 0.0 if boils else change.fuel_minutes      # the lambda below must not hold the work it belongs to
		work.fuel_minutes = fuel
		work.icon = made.get_small_icon()
		work.action_key = change.action_key
		work.deed = &""
		work.costs = {stack.item.id: 1}
		work.seconds = change.use_seconds * (BOILER if boils else 1.0)
		work.sound = change.use_sound
		work.posture = change.posture
		work.done_key = "NOTICE_COOKED"
		work.problem = "" if is_burning else tr("STOVE_NEEDS_FIRE")
		work.finish = func() -> void:
			draw_heat(fuel)
			var warm := ItemDatabase.make(change.becomes)
			if not Stores.around(player).put(warm):
				player.item_use.left_over.emit(warm)
		result.append(work)
	return result


## It is hot as long as the fire burns: what is put into it takes no wood of its own.
func home_has_boiler() -> bool:
	var home := Home.find(self)
	return home != null and home.get_value(&"water") > 0.0


static func _get_change(item: ItemDefinition) -> TransformProperties:
	var change := item.find(TransformProperties) as TransformProperties
	return change if change != null and change.place == TransformProperties.Place.FIRE else null
