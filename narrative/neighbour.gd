class_name Neighbour
extends Node
## Somebody who lives behind a door that does not open. They are never seen: there is smoke
## in the evening, a voice when one knocks, and a basket. What one leaves in it is gone after
## a while, and something else may lie there instead. Child of the basket.

## What comes back, in this order; the last ones repeat. [item, number]
const GIFTS: Array[Array] = [[&"felt", 2], [&"battery", 2], [&"rag_doll", 1], [&"nails", 4], [&"firewood", 4], [&"painkillers", 1]]
const FIRST_REPEATED := 3
## Nobody takes anything while somebody is watching.
const UNSEEN_M := 7.0
const HOURS_UNTIL_TAKEN := 1.5
const HOURS_UNTIL_GIFT := 9.0
## Smaller than this is not a meal.
const LEAST_SATIETY := 8.0

## What she asks for once she trusts him, one after the other: [item, number, what she gives, number].
const ERRANDS: Array[Array] = [
	[&"firewood", 5, &"book_first_aid", 1], [&"painkillers", 1, &"felt", 3], [&"hot_soup", 2, &"mittens", 1], [&"coal", 2, &"wire", 4],
	[&"rag", 3, &"winter_deel", 1], [&"onion", 2, &"nails", 6], [&"battery", 1, &"book_mountains", 1], [&"borts", 2, &"painkillers", 2], [&"bandage", 2, &"felt", 3], [&"water_bottle", 2, &"book_hunter", 1],
]
const TRUST_AFTER_MEALS := 2
const DAYS_BETWEEN_ERRANDS := 2

@onready var _basket: LootContainer = get_node(^"../Container")


func _ready() -> void:
	var clock := GameClock.find(self)
	if clock != null:
		clock.ticked.connect(func() -> void: _wait(clock))
	for door: Door in get_tree().get_nodes_in_group(&"doors"):
		if door.is_sealed:
			door.knocked.connect(_on_knocked)


## The door may be created after the basket.
func _enter_tree() -> void:
	get_tree().node_added.connect(_on_node_added)


func _exit_tree() -> void:
	get_tree().node_added.disconnect(_on_node_added)


func _on_node_added(node: Node) -> void:
	if node is Door and (node as Door).is_sealed and not (node as Door).knocked.is_connected(_on_knocked):
		(node as Door).knocked.connect(_on_knocked)


func _on_knocked(_by: Node2D) -> void:
	var story := Story.find(self)
	if story != null:
		story.tell(&"neighbour", "SPEAKER_NEIGHBOUR" if story.chapter >= 3 else "")


func _wait(clock: GameClock) -> void:
	var story := Story.find(self)
	if story == null:
		return
	for smoke: ChimneySmoke in get_tree().get_nodes_in_group(&"neighbour_smoke"):
		smoke.is_wanted = story.has_flag(&"neighbour_smoke") and (clock.hour >= 16.5 and clock.hour < 20.5 or clock.hour >= 7.0 and clock.hour < 9.0)
	if not story.has_flag(&"knocked"):
		return
	_see_to_errands(story, clock)
	var due := StringName("basket_due")
	if story.get_count(due) > 0:
		if clock.minutes >= story.get_count(due) and _is_unseen():
			_give(story)
		return
	if _get_meal() < LEAST_SATIETY:
		story.counts[&"basket_since"] = 0
	elif story.get_count(&"basket_since") <= 0:
		story.counts[&"basket_since"] = int(clock.minutes)
	elif clock.minutes - story.get_count(&"basket_since") > HOURS_UNTIL_TAKEN * 60.0 and _is_unseen():
		_take(story, clock)


## What she is waiting for now, a row of ERRANDS, or empty.
static func get_errand(story: Story) -> Array:
	var number := story.get_count(&"errand_open")
	return ERRANDS[(number - 1) % ERRANDS.size()] if number > 0 else []


func _see_to_errands(story: Story, clock: GameClock) -> void:
	var errand := get_errand(story)
	if errand.is_empty():
		var days: int = clock.day - story.marks.get(&"errand", clock.day - DAYS_BETWEEN_ERRANDS)
		if story.get_count(&"basket_given") >= TRUST_AFTER_MEALS and days >= DAYS_BETWEEN_ERRANDS and clock.hour >= 8.0 and clock.hour < 16.0 and _is_at_home():
			story.counts[&"errand_open"] = story.get_count(&"errands") + 1
			story.remark(&"errand")
		return
	var grid := _basket.get_grid()
	if grid.count_of(errand[0]) < errand[1] or not _is_unseen():
		return
	var left: int = errand[1]
	while left > 0:
		var stack := grid.stacks[grid.stacks.find_custom(func(one: ItemStack) -> bool: return one.item.id == errand[0])]
		var taken := mini(left, stack.count)
		grid.consume(stack, taken)
		left -= taken
	_lay(errand[2], errand[3])
	story.counts[&"errand_open"] = 0
	story.counts[&"basket_since"] = 0
	story.add(&"errands")
	story.run(["mark errand", "bond 1"])
	var player := get_tree().get_first_node_in_group(&"player") as Player
	if player != null:
		player.deeds.add(&"errand")


func _take(story: Story, clock: GameClock) -> void:
	var grid := _basket.get_grid()
	for stack: ItemStack in grid.stacks.duplicate():
		if _is_food(stack.item):
			grid.remove(stack)
	story.counts[&"basket_since"] = 0
	story.counts[&"basket_due"] = int(clock.minutes + HOURS_UNTIL_GIFT * 60.0)
	story.add(&"basket_given")


func _give(story: Story) -> void:
	var number := story.get_count(&"basket_gifts")
	var gift := GIFTS[number] if number < GIFTS.size() else GIFTS[FIRST_REPEATED + (number - FIRST_REPEATED) % (GIFTS.size() - FIRST_REPEATED)]
	_lay(gift[0], gift[1])
	story.counts[&"basket_due"] = 0
	story.add(&"basket_gifts")


## Into the basket, or beside it if that is full of other things.
func _lay(id: StringName, number: int) -> void:
	while number > 0:
		var stack := ItemDatabase.make(id, number)
		number -= stack.count
		if not _basket.get_grid().add(stack):
			ItemDrops.find(self).drop(stack, _basket.global_position)


## The slip of paper lies under his gate.
func _is_at_home() -> bool:
	var home := Home.find(self)
	var player := get_tree().get_first_node_in_group(&"player") as Player
	return home != null and player != null and (home.is_inside(player.global_position) or home.is_in_yard(player.global_position))


func _get_meal() -> float:
	var sum := 0.0
	for stack in _basket.get_grid().stacks:
		if _is_food(stack.item):
			sum += (stack.item.find(ConsumableProperties) as ConsumableProperties).satiety * stack.count
	return sum


func _is_unseen() -> bool:
	var player := get_tree().get_first_node_in_group(&"player") as Player
	return player == null or Iso.distance(player.global_position, _basket.global_position) > UNSEEN_M


static func _is_food(item: ItemDefinition) -> bool:
	var food := item.find(ConsumableProperties) as ConsumableProperties
	return food != null and food.satiety > 0.0
