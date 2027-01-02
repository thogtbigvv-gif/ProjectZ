class_name WinterSuite
extends TestSuite
## For the suites about the great cold: a house after one of several weeks, and somebody who lives in it.

## What somebody has done in the seven days: [works, windows with boards, food and firewood as
## shares of what is needed, other things].
const WEEKS: Dictionary[StringName, Dictionary] = {
	&"good": {works = {&"shell": 2, &"door": 2, &"insulation": 2, &"stove": 2, &"chest": 1}, boards = 1.0, food = 1.0, firewood = 1.0,
		things = {&"painkillers": 3, &"bandage": 4, &"wooden_plank": 6, &"nails": 4, &"rag": 6, &"empty_bottle": 5, &"lighter": 1, &"wire": 2}},
	&"modest": {works = {&"shell": 1, &"door": 1, &"insulation": 1, &"stove": 1}, boards = 0.6, food = 0.6, firewood = 0.6,
		things = {&"painkillers": 1, &"bandage": 2, &"wooden_plank": 4, &"nails": 3, &"rag": 6, &"empty_bottle": 3, &"wire": 1}},
	&"careless": {works = {&"door": 1}, boards = 0.3, food = 0.35, firewood = 0.35, things = {&"rag": 4, &"wooden_plank": 2, &"nails": 1, &"empty_bottle": 2, &"painkillers": 1}},
	&"poor": {works = {}, boards = 0.0, food = 0.2, firewood = 0.2, things = {&"rag": 3, &"wooden_plank": 1, &"empty_bottle": 1}},
}
const STEP := 10.0
const DAYS := 7


func after_each() -> void:
	await super()
	TranslationServer.set_locale("en")


## The story as it is, on the evening before the door is shut.
func _begin(week: StringName, hour := 20.0) -> Main:
	var main := await start_story()
	main.season.is_paused = false
	main.home_watch.is_paused = true             # it has its own suite
	var home := main.sister.home
	for id: StringName in WEEKS[week].works:
		home.levels[id] = WEEKS[week].works[id]
		home.apply(id)
	var windows := home.get_windows()
	for i in windows.size():
		windows[i].is_boarded = i < windows.size() * WEEKS[week].boards
	for box: LootContainer in get_tree().get_nodes_in_group(&"containers"):
		if home.building.contains(box.global_position):
			box.get_grid().restore([])
	_fill(main, &"canned_beef", func() -> bool: return Readiness.get_part(main, &"food").share < WEEKS[week].food)
	_fill(main, &"firewood", func() -> bool: return Readiness.get_part(main, &"firewood").share < WEEKS[week].firewood)
	for id: StringName in WEEKS[week].things:
		for _i in WEEKS[week].things[id]:
			main.player.inventory.grid.add(ItemDatabase.make(id)) if not home.get_stores().put(ItemDatabase.make(id)) else true
	main.player.global_position = home.get_centre()
	main.player.reset_physics_interpolation()
	_go_to(main, 9, hour)
	_be_well(main)
	return main


## Until `is_wanted` says that it is enough, or there is no room left.
func _fill(main: Main, id: StringName, is_wanted: Callable) -> void:
	while is_wanted.call():
		if not main.sister.home.get_stores().put(ItemDatabase.make(id)):
			for box: LootContainer in get_tree().get_nodes_in_group(&"containers"):        # as if it lay in heaps beside them
				if main.sister.home.building.contains(box.global_position):
					box.get_grid().rows += 4
					box.get_grid().capacity_kg += 200.0
					break


func _be_well(main: Main) -> void:
	main.sister.needs.load_state({satiety = 80.0, warmth = 90.0, health = 100.0, joy = 60.0, fear = 10.0, energy = 90.0, illness = 0.0, bond = 60.0})
	main.player.needs.set_values(80.0, 80.0)
	main.player.health.restore(100.0)
	main.player.rest.set_value(90.0)
	main.player.body_temperature.set_value(BodyTemperatureComponent.NORMAL)
	var stove := main.sister.home.get_stove()
	stove.add_fuel(stove.type.capacity_minutes)
	stove.ignite()


func _go_to(main: Main, day: int, hour: float) -> void:
	main.clock.load_state({minutes = ((day - 1) * 24.0 + hour) * 60.0})
	if day < main.season.winter_day and main.season.phase == Season.Phase.FREEZE:      # back in time
		main.season.load_state({})
	main.season._update()
	main.weather._blend(1.0)


func _pass(main: Main, hours: float) -> void:
	for _i in ceili(hours * 60.0 / 5.0):
		main.clock.advance(5.0)
		await get_tree().process_frame


## Reads a card to its end and answers whatever is asked. `best`: with what helps, if he has it.
func _answer(main: Main, best := true) -> void:
	if main.card.visible:
		main.card.close()
	while main.talk_panel.is_open():
		if (main.talk_panel.get_node(^"%Next") as Button).visible:
			main.talk_panel.go_on()
			continue
		var choices := main.talk_panel.line.choices
		var possible := range(choices.size()).filter(func(i: int) -> bool: return main.talk_panel.can_answer(choices[i]))
		main.talk_panel.answer(possible[0 if best else -1])


## What somebody does who looks after things: feeds the stove, eats before it hurts, shares,
## closes what is open, and burns the furniture when there is nothing else.
func _look_after(main: Main, does_work: bool) -> void:
	var home := main.sister.home
	var stores := home.get_stores()
	stores.grids.append(main.player.inventory.grid)
	var stove := home.get_stove()
	if stove.get_minutes_left() < (30.0 if home.get_temperature() > 15.0 and does_work else 90.0) and (home.get_temperature() < 17.0 or not does_work):
		if stores.count(&"firewood") == 0 and does_work:
			for breakable: Breakable in main.district.find_children("*", "Breakable", true, false):
				if not breakable.is_broken and home.building.contains((breakable.get_parent() as Node2D).global_position):
					breakable.receive_hit(1000.0, main.player)
					break
			for pile: GroundPile in get_tree().get_nodes_in_group(&"ground_piles"):
				var grid := pile.container.get_grid()
				for stack in grid.stacks.duplicate():
					grid.remove(stack)
					stores.put(stack)
		if stores.take(&"firewood"):
			stove.add_fuel((ItemDatabase.get_item(&"firewood").find(FuelProperties) as FuelProperties).minutes)
			stove.ignite()
	for is_her: bool in [true, false]:
		if (main.sister.needs.satiety if is_her else main.player.needs.satiety) < 45.0:
			var food := _take_food(stores)
			if food != null and is_her:
				main.sister.needs.eat(food)
			elif food != null:
				main.player.needs.consume(food)
	if main.player.needs.hydration < 50.0 and stove.is_burning:
		main.player.needs.hydration = 95.0        # from the door, see test_snow_at_the_door
	if does_work:
		for work in home.get_work():
			if (work.id in ["gap", "stuffed", "one_room", "flue"] or work.id.begins_with("window")) and stores.can_pay(work.costs):
				stores.pay(work.costs)
				work.finish.call()
				break


func _take_food(stores: Stores) -> ConsumableProperties:
	for grid in stores.grids:
		for stack in grid.stacks:
			var food := stack.item.find(ConsumableProperties) as ConsumableProperties
			if food != null and food.satiety > 5.0:
				grid.consume(stack)
				return food
	return null


## Day after day until it is over, or until somebody does not live any more.
func _live_through(main: Main, does_work := true) -> Dictionary:
	var told: Array[StringName] = []
	main.story.told.connect(func(line: DialogueLine, _title: String) -> void: told.append(line.topic))
	var coldest := INF
	var worst_her := 100.0
	var worst_him := 100.0
	var clock := main.clock
	var until := clock.minutes + DAYS * 1440.0
	while clock.minutes < until and main.season.phase != Season.Phase.THAW:
		var is_night := clock.hour >= 23.0 or clock.hour < 7.0
		main.player.rest.is_asleep = is_night
		clock.advance(STEP)
		var seconds := STEP / clock.get_speed()
		main.player.needs.advance(seconds * (0.5 if is_night else 1.0))
		for _i in 5:
			main.player.body_temperature.advance(seconds / 5.0)
		if is_night:
			main.player.rest.sleep(STEP, 1.0)
		_look_after(main, does_work)
		main.long_night._look_left = 0.0
		await get_tree().process_frame
		_answer(main, does_work)
		if not main.player.is_alive() or main.sister.needs.health <= 0.0:
			break
		if main.season.is_shut_in():
			coldest = minf(coldest, main.sister.home.get_temperature())
			worst_her = minf(worst_her, main.sister.needs.health)
			worst_him = minf(worst_him, main.player.health.current)
	return {told = told, coldest = coldest, her = worst_her, him = worst_him, outcome = main.long_night.get_outcome(), is_over = main.season.phase == Season.Phase.THAW,
		food = main.sister.home.get_stores().count(&"canned_beef"), wood = main.sister.home.get_stores().count(&"firewood"), verdict = main.long_night.get_verdict()}
