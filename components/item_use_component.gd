class_name ItemUseComponent
extends Node
## Eating, bandaging, repairing: things that take a moment and can be interrupted.
## The item is only used up when the time has run out.

signal started(stack: ItemStack)
signal ended(completed: bool)

@export var needs: NeedsComponent
@export var inventory: InventoryComponent

var stack: ItemStack
## 0..1 while something is being used.
var progress := 0.0

var _grid: InventoryGrid
var _seconds := 0.0


## Why `candidate` cannot be used, as a translation key. Empty if it can.
func refusal(candidate: ItemStack) -> String:
	if candidate.item.find(ConsumableProperties) != null:
		return ""
	if candidate.item.find(RepairProperties) != null:
		var held := inventory.get_equipped(ItemDefinition.Slot.HAND)
		if held == null:
			return "NOTICE_NOTHING_TO_REPAIR"
		return "NOTICE_NOT_DAMAGED" if held.get_condition() >= 1.0 else ""
	return "NOTICE_NOT_USABLE"


func is_busy() -> bool:
	return stack != null


## `grid` is where the stack lies: one can eat straight out of a fridge.
func start(candidate: ItemStack, grid: InventoryGrid) -> bool:
	if is_busy() or candidate not in grid.stacks or not refusal(candidate).is_empty():
		return false
	var food := candidate.item.find(ConsumableProperties) as ConsumableProperties
	_seconds = food.use_seconds if food != null else (candidate.item.find(RepairProperties) as RepairProperties).use_seconds
	stack = candidate
	_grid = grid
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
	if stack not in _grid.stacks or not refusal(stack).is_empty():
		cancel()
		return
	progress += delta / _seconds
	if progress >= 1.0:
		var used := stack
		stack = null
		_apply(used.item)
		_grid.consume(used)
		ended.emit(true)


func _apply(item: ItemDefinition) -> void:
	var food := item.find(ConsumableProperties) as ConsumableProperties
	if food != null:
		needs.consume(food)
		return
	var repair := item.find(RepairProperties) as RepairProperties
	var held := inventory.get_equipped(ItemDefinition.Slot.HAND)
	held.durability = minf(held.durability + held.item.max_durability * repair.restores, held.item.max_durability)
	inventory.notify_equipment(ItemDefinition.Slot.HAND)
