class_name ItemUseComponent
extends Node
## Eating, bandaging, repairing: things that take a moment and can be interrupted.
## The item is only used up when the time has run out.

signal started(stack: ItemStack)
signal ended(completed: bool)
## Eaten, applied, repaired with: it is gone now.
signal used(item: ItemDefinition)
## Something came out of it that nobody has room for.
signal left_over(stack: ItemStack)

## Whoever goes further away than this from the cupboard they eat from has stopped eating.
const REACH_M := 2.4

@export var needs: NeedsComponent
@export var rest: RestComponent
@export var body_temperature: BodyTemperatureComponent
@export var inventory: InventoryComponent
@export var skills: SkillsComponent

var stack: ItemStack
## 0..1 while something is being used.
var progress := 0.0

var _grid: InventoryGrid
var _seconds := 0.0
var _begun_at := Vector2.ZERO

@onready var _body: Node2D = get_parent()


## Why `candidate` cannot be used, as a translation key. Empty if it can.
func refusal(candidate: ItemStack) -> String:
	var usable := candidate.item.find(UsableProperties)
	if usable is RepairProperties:
		var held := inventory.get_equipped(ItemDefinition.Slot.HAND)
		if held == null:
			return "NOTICE_NOTHING_TO_REPAIR"
		return "NOTICE_NOT_DAMAGED" if held.get_condition() >= 1.0 else ""
	if usable is LessonProperties:
		return "NOTICE_KNOWN" if candidate.item.id in _get_deeds().lessons else ""
	if usable is TransformProperties:
		var change := usable as TransformProperties
		return "" if change.is_possible(_body) else "NOTICE_NEEDS_" + (TransformProperties.Place.find_key(change.place) as String)
	return "" if usable != null else "NOTICE_NOT_USABLE"


## Share of what food or medicine promises that the body has room for: 0 for a bandage without a
## wound. Always 1 for everything else.
func get_benefit(candidate: ItemStack) -> float:
	var food := candidate.item.find(UsableProperties) as ConsumableProperties
	if food == null:
		return 1.0
	var best := 0.0
	for pair: Array in [[food.satiety, NeedsComponent.MAXIMUM - needs.satiety], [food.hydration, NeedsComponent.MAXIMUM - needs.hydration],
			[food.health, needs.health.maximum - needs.health.current], [food.rest, RestComponent.MAXIMUM - rest.value], [food.warmth, (1.0 - body_temperature.get_ratio()) * 100.0]]:
		if pair[0] > 0.0:
			best = maxf(best, minf(pair[1] / pair[0], 1.0))
	return best


func is_busy() -> bool:
	return stack != null


## What the body does meanwhile, see PlayerAnimation. Empty while the hands are free.
func get_posture() -> StringName:
	return (stack.item.find(UsableProperties) as UsableProperties).posture if is_busy() else &""


## `grid` is where the stack lies: one can eat straight out of a fridge.
func start(candidate: ItemStack, grid: InventoryGrid) -> bool:
	if is_busy() or candidate not in grid.stacks or not refusal(candidate).is_empty():
		return false
	_seconds = (candidate.item.find(UsableProperties) as UsableProperties).use_seconds
	stack = candidate
	_grid = grid
	_begun_at = _body.global_position
	progress = 0.0
	started.emit(stack)
	return true


func cancel() -> void:
	if is_busy():
		stack = null
		ended.emit(false)


func _physics_process(delta: float) -> void:
	if not is_busy():
		return
	var is_out_of_reach := _grid != inventory.grid and Iso.distance(_begun_at, _body.global_position) > REACH_M
	if stack not in _grid.stacks or is_out_of_reach or not refusal(stack).is_empty():
		cancel()
		return
	progress += delta / _seconds
	if progress >= 1.0:
		var spent := stack
		stack = null
		if spent.item.find(LessonProperties) == null:
			_grid.consume(spent)         # first, so that its place is free for what comes out of it
		_apply(spent.item.find(UsableProperties) as UsableProperties)
		if spent.item.find(LessonProperties) != null:
			_get_deeds().learn(spent.item)
		used.emit(spent.item)
		ended.emit(true)


func _apply(usable: UsableProperties) -> void:
	if usable is ConsumableProperties:
		var food := usable as ConsumableProperties
		needs.consume(food, skills.get_factor(&"healing") if skills != null else 1.0)
		rest.refresh_by(food.rest)
		body_temperature.warm_by(food.warmth)
		if not food.leaves.is_empty():
			_hand_over(food.leaves)
	elif usable is TransformProperties:
		var change := usable as TransformProperties
		if change.place == TransformProperties.Place.FIRE:
			HeatSource.find_burning(_body, TransformProperties.FIRE_REACH_M).draw_heat(change.fuel_minutes)
		_hand_over(change.becomes)
	elif usable is RepairProperties:
		var held := inventory.get_equipped(ItemDefinition.Slot.HAND)
		held.durability = minf(held.durability + held.item.max_durability * (usable as RepairProperties).restores, held.item.max_durability)
		inventory.notify_equipment(ItemDefinition.Slot.HAND)


func _get_deeds() -> DeedsComponent:
	return (_body as Player).deeds


func _hand_over(id: StringName) -> void:
	var made := ItemDatabase.make(id)
	if not inventory.grid.add(made):
		left_over.emit(made)
