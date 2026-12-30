class_name LootOdds
extends RefCounted
## What makes a find more or less likely than its table says: how good the place is, and what
## has turned up in it already.

## Whoever came first took the best. Below 1 rare things are rarer still, above 1 there are
## more of them. Counts once per step of ItemDefinition.Rarity.
var quality := 1.0
## The same for food: hungry people leave everything else behind.
var food := 1.0

var _kind: LootPlaceKind
var _found: Dictionary[StringName, int] = {}


func _init(kind: LootPlaceKind) -> void:
	_kind = kind


## Factor for the weight of `item` in any table.
func get_chance(item: ItemDefinition) -> float:
	var found: int = _found.get(item.id, 0)
	if found > 0 and (item.rarity >= ItemDefinition.Rarity.RARE and found >= _kind.most_rare or is_lasting(item) and found >= _kind.most_lasting):
		return 0.0
	return pow(quality, item.rarity) * pow(_kind.repeat, found) * (food if item.category == ItemDefinition.Category.FOOD else 1.0)


func count(item: ItemDefinition) -> void:
	_found[item.id] = _found.get(item.id, 0) + 1


## Things one needs once, and that are worth something. Neither food nor an empty bottle.
static func is_lasting(item: ItemDefinition) -> bool:
	return item.max_stack == 1 and item.rarity > ItemDefinition.Rarity.COMMON \
			and item.category not in [ItemDefinition.Category.FOOD, ItemDefinition.Category.DRINK]
