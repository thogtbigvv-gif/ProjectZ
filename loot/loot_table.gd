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
		found.append_array(_make(entry, rng, odds))
	return found


## What somebody has left behind in it: never nothing, little of each, and nothing that is there
## only once.
func roll_some(rng: RandomNumberGenerator, amount := 1.0, odds: LootOdds = null) -> Array[ItemStack]:
	return _roll(rng, amount, odds, 1)


## Less in a place means fewer finds, not a larger chance of none on top of that: 0.4 would
## otherwise leave a fifth and not two fifths.
func _roll(rng: RandomNumberGenerator, amount: float, odds: LootOdds, at_least := 0) -> Array[ItemStack]:
	var found: Array[ItemStack] = []
	if entries.is_empty() or at_least == 0 and rng.randf() < empty_chance / maxf(amount, 1.0):
		return found
	var wanted := rng.randi_range(rolls_min, rolls_max) * amount
	var rolls := maxi(floori(wanted) + int(rng.randf() < wanted - floorf(wanted)), at_least)
	var weights := PackedFloat32Array(entries.map(func(entry: LootEntry) -> float:
		return get_weight(entry) * (odds.get_chance(entry.item) if odds != null else 1.0)))
	for _i in rolls:
		var line := rng.rand_weighted(weights)
		if line < 0:
			break                       # nothing left that could be here
		found.append_array(_make(entries[line], rng, odds, at_least > 0))
		if not entries[line].may_repeat:
			weights[line] = 0.0
	return found


## As many stacks as it takes: planks lie side by side.
static func _make(entry: LootEntry, rng: RandomNumberGenerator, odds: LootOdds, is_little := false) -> Array[ItemStack]:
	if odds != null:
		odds.count(entry.item)
	var count := entry.count_min if is_little else rng.randi_range(entry.count_min, entry.count_max)
	var condition := rng.randf_range(entry.condition_min, entry.condition_max)
	if entry.item.rarity >= ItemDefinition.Rarity.RARE:
		condition = lerpf(condition, 1.0, RARE_CONDITION)
	var stacks: Array[ItemStack] = []
	while count > 0:
		stacks.append(ItemStack.create(entry.item, count, condition))
		count -= stacks[-1].count
	return stacks


static func get_weight(entry: LootEntry) -> float:
	return entry.weight * RARITY[entry.item.rarity]
