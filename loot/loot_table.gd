class_name LootTable
extends Resource
## What may be found in one kind of place.

## Share of an item's weight that is left, by ItemDefinition.Rarity. The one dial for how
## precious medicine and good tools are.
const RARITY: Array[float] = [1.0, 0.5, 0.2, 0.08]

@export_range(0, 1) var empty_chance := 0.15
@export var rolls_min := 2
@export var rolls_max := 4
@export var entries: Array[LootEntry] = []


## The same `rng` state gives the same result. `amount` scales the number of finds.
func roll(rng: RandomNumberGenerator, amount := 1.0) -> Array[ItemStack]:
	var found: Array[ItemStack] = []
	if entries.is_empty() or rng.randf() < empty_chance / maxf(amount, 0.01):
		return found
	var wanted := rng.randi_range(rolls_min, rolls_max) * amount
	var rolls := floori(wanted) + int(rng.randf() < wanted - floorf(wanted))
	var weights := PackedFloat32Array(entries.map(func(entry: LootEntry) -> float: return get_weight(entry)))
	for _i in rolls:
		var entry := entries[rng.rand_weighted(weights)]
		found.append(ItemStack.create(entry.item, rng.randi_range(entry.count_min, entry.count_max), rng.randf_range(entry.condition_min, entry.condition_max)))
	return found


static func get_weight(entry: LootEntry) -> float:
	return entry.weight * RARITY[entry.item.rarity]
