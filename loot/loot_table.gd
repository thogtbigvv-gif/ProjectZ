class_name LootTable
extends Resource
## What may be found in one kind of place.

## Share of an item's weight that is left, by ItemDefinition.Rarity. The one dial for how
## precious medicine and good tools are.
const RARITY: Array[float] = [1.0, 0.5, 0.2, 0.08]
## A rare find is worth it: it is closer to new than anything else by this share.
const RARE_CONDITION := 0.5

@export_range(0, 1) var empty_chance := 0.15
@export var rolls_min := 2
@export var rolls_max := 4
@export var entries: Array[LootEntry] = []
## Always there, whatever the dice say: for what the story and the house cannot do without.
@export var certain: Array[LootEntry] = []


## The same `rng` state gives the same result. `amount` scales the number of finds, `odds` is
## for containers that belong together, see LootPlace.
func roll(rng: RandomNumberGenerator, amount := 1.0, odds: LootOdds = null) -> Array[ItemStack]:
	var found := _roll(rng, amount, odds)
	for entry in certain:
		found.append(_make(entry, rng, odds))
	return found


func _roll(rng: RandomNumberGenerator, amount: float, odds: LootOdds) -> Array[ItemStack]:
	var found: Array[ItemStack] = []
	if entries.is_empty() or rng.randf() < empty_chance / maxf(amount, 0.01):
		return found
	var wanted := rng.randi_range(rolls_min, rolls_max) * amount
	var rolls := floori(wanted) + int(rng.randf() < wanted - floorf(wanted))
	var weights := PackedFloat32Array(entries.map(func(entry: LootEntry) -> float:
		return get_weight(entry) * (odds.get_chance(entry.item) if odds != null else 1.0)))
	for _i in rolls:
		var line := rng.rand_weighted(weights)
		if line < 0:
			break                       # nothing left that could be here
		found.append(_make(entries[line], rng, odds))
		if not entries[line].may_repeat:
			weights[line] = 0.0
	return found


static func _make(entry: LootEntry, rng: RandomNumberGenerator, odds: LootOdds) -> ItemStack:
	if odds != null:
		odds.count(entry.item)
	var count := rng.randi_range(entry.count_min, entry.count_max)
	var condition := rng.randf_range(entry.condition_min, entry.condition_max)
	if entry.item.rarity >= ItemDefinition.Rarity.RARE:
		condition = lerpf(condition, 1.0, RARE_CONDITION)
	return ItemStack.create(entry.item, count, condition)


static func get_weight(entry: LootEntry) -> float:
	return entry.weight * RARITY[entry.item.rarity]
