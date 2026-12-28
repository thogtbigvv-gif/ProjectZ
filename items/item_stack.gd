class_name ItemStack
extends RefCounted
## Some units of one item, with their condition. `cell` and `rotated` say where it
## lies and only mean something while an InventoryGrid holds it.

var item: ItemDefinition
var count := 1
var durability := 0.0
var cell := Vector2i.ZERO
var rotated := false


static func create(definition: ItemDefinition, amount := 1, condition := 1.0) -> ItemStack:
	var stack := ItemStack.new()
	stack.item = definition
	stack.count = clampi(amount, 1, definition.max_stack)
	stack.durability = definition.max_durability * clampf(condition, 0.0, 1.0)
	return stack


func get_size() -> Vector2i:
	return Vector2i(item.grid_size.y, item.grid_size.x) if rotated else item.grid_size


func get_rect() -> Rect2i:
	return Rect2i(cell, get_size())


func get_weight() -> float:
	return item.weight_kg * count


## 0 = broken, 1 = new. Always 1 for things that do not wear out.
func get_condition() -> float:
	return durability / item.max_durability if item.has_durability() else 1.0


func can_merge(other: ItemStack) -> bool:
	return other != self and other.item == item and item.max_stack > 1


func to_dict() -> Dictionary:
	var data := {id = String(item.id), count = count, x = cell.x, y = cell.y}
	if item.has_durability():
		data.durability = snappedf(durability, 0.01)
	if rotated:
		data.rotated = true
	return data


## Null if the item no longer exists.
static func from_dict(data: Dictionary) -> ItemStack:
	var definition := ItemDatabase.get_item(StringName(data.get("id", "")))
	if definition == null:
		return null
	var stack := create(definition, int(data.get("count", 1)))
	stack.durability = clampf(float(data.get("durability", definition.max_durability)), 0.0, definition.max_durability)
	stack.cell = Vector2i(int(data.get("x", 0)), int(data.get("y", 0)))
	stack.rotated = data.get("rotated", false)
	return stack
