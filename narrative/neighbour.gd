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
	var left: int = gift[1]
	while left > 0:
		var stack := ItemDatabase.make(gift[0], left)
		left -= stack.count
		if not _basket.get_grid().add(stack):
			break                               # the basket is full of other things
	story.counts[&"basket_due"] = 0
	story.add(&"basket_gifts")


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
