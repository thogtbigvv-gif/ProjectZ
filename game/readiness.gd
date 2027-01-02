class_name Readiness
extends RefCounted
## Whether the house is ready for the great cold: six things, each from 0 to 1, each with what is
## still missing. Everything that tells him how well he is prepared asks here: the page in his
## panel, the goals of the day, Nomin, and the verdict when the door is shut. So they all agree.
##
## Reckons with the same rules as the game does: how warm it will be comes out of the walls and
## the stove as they are, not out of a list of what was built.

## The order in which they are told.
const PARTS: Array[StringName] = [&"food", &"firewood", &"house", &"warmth", &"supplies", &"nomin"]
## What each of them counts for.
const WEIGHTS: Dictionary[StringName, float] = {&"food": 0.22, &"firewood": 0.22, &"house": 0.16, &"warmth": 0.18, &"supplies": 0.1, &"nomin": 0.12}
## Hours of fire a day that a house in order needs.
const FIRE_HOURS := 22.0
## Indoors at the worst, in °C: nothing is good about the first, the second is enough for a child.
const TOO_COLD := -8.0
const WARM_ENOUGH := 14.0
const GOOD_FROM := 0.7
## Nobody is full all the time: so much of it is really eaten.
const EATEN := 0.75
const FAIR_FROM := 0.4
## Item IDs of which one is as good as the other, and how many there should be.
const SUPPLIES: Array[Array] = [
	["READY_MEDICINE", [&"painkillers", &"antiseptic", &"first_aid_kit"], 3], ["READY_BANDAGES", [&"bandage"], 3], ["READY_BOTTLES", [&"water_bottle", &"empty_bottle"], 4],
	["READY_LIGHTER", [&"lighter"], 1], ["READY_PLANKS", [&"wooden_plank"], 4], ["READY_NAILS", [&"nails"], 2], ["READY_RAGS", [&"rag"], 4],
]


class Part:
	var id: StringName
	var share := 0.0
	## What there is, in a few characters.
	var number := ""
	## What is missing or wrong, already translated. Empty if nothing is.
	var missing := PackedStringArray()

	func get_level() -> Condition.Level:
		return Condition.Level.FINE if share >= GOOD_FROM else Condition.Level.WARN if share >= FAIR_FROM else Condition.Level.DANGER


## All six. `node` is anything in the running game.
static func get_parts(node: Node) -> Array[Part]:
	var result: Array[Part] = []
	for id in PARTS:
		result.append(get_part(node, id))
	return result


static func get_part(node: Node, id: StringName) -> Part:
	var part := Part.new()
	part.id = id
	var home := Home.find(node)
	if home == null:
		return part
	match id:
		&"food": _count_food(part, node, home)
		&"firewood": _count_firewood(part, node, home)
		&"house": _look_at_house(part, home)
		&"warmth": _reckon_warmth(part, node, home)
		&"supplies": _count_supplies(part, node, home)
		&"nomin": _look_at_her(part, node)
	part.share = clampf(part.share, 0.0, 1.0)
	return part


static func get_total(parts: Array[Part]) -> float:
	return parts.reduce(func(sum: float, part: Part) -> float: return sum + part.share * WEIGHTS[part.id], 0.0)


## "good", "fair" or "poor".
static func get_word(share: float) -> StringName:
	return &"good" if share >= GOOD_FROM else &"fair" if share >= FAIR_FROM else &"poor"


## How long there is until the great cold, or until it eases off.
static func get_countdown(season: Season) -> String:
	match season.phase:
		Season.Phase.PREPARE:
			return _tr("WINTER_IN") % season.get_days_left() if season.get_days_left() > 1 else _tr("WINTER_TOMORROW")
		Season.Phase.FREEZE:
			return _tr("WINTER_HERE")
	var days := ceili(season.get_days_until_thaw())
	return _tr("WINTER_SHUT") % days if days > 1 else _tr("WINTER_SHUT_LAST")


## How long the house has to do without the world outside, in days.
static func get_days(node: Node) -> float:
	var season := Season.find(node)
	if season == null:
		return 6.0
	return maxf(season.get_days_until_thaw(), 0.1) if season.is_shut_in() else season.hold_days


## Everything he has, at home and in his bag.
static func get_all_stores(node: Node, home: Home) -> Stores:
	var stores := home.get_stores()
	var player := node.get_tree().get_first_node_in_group(&"player") as Player
	if player != null:
		stores.grids.append(player.inventory.grid)
	return stores


## Days that the food in `stores` lasts as they live now: out and about, or behind a closed door with
## the portions they have agreed on. What he is told in the morning is what his page says.
static func get_food_left(node: Node, stores: Stores) -> float:
	var season := Season.find(node)
	if season == null or not season.is_shut_in():
		return Facts.get_food_days(stores)
	var night := LongNight.find(node)
	return get_food_days(stores, night.his_portion, night.her_portion) if night != null else get_food_days(stores)


## Days that the food lasts for both of them, with what can be cooked from it, as they live when
## nobody can go out.
static func get_food_days(stores: Stores, his_portion := 1.0, her_portion := 1.0) -> float:
	var sum := 0.0
	for grid in stores.grids:
		for stack in grid.stacks:
			sum += get_food_value(stack.item) * stack.count
	return sum / maxf(get_food_a_day(his_portion, her_portion), 0.01)


## Percent of a full stomach that both of them need in a day indoors.
static func get_food_a_day(his_portion := 1.0, her_portion := 1.0) -> float:
	var settings := SandboxSettings.active
	return settings.day_minutes * maxf(settings.needs_rate, 0.01) * 100.0 * EATEN * LongNight.QUIET_LIFE * (his_portion / NeedsComponent.SATIETY_MINUTES + her_portion / SisterNeeds.SATIETY_MINUTES)


## What one piece is worth to somebody who has a stove. Flour is nothing by itself and six pieces
## of boortsog in the pan.
static func get_food_value(item: ItemDefinition) -> float:
	var eaten := item.find(ConsumableProperties) as ConsumableProperties
	if eaten != null:
		return maxf(eaten.satiety, 0.0)
	var change := item.find(TransformProperties) as TransformProperties
	if change != null:
		var warm := ItemDatabase.get_item(change.becomes).find(ConsumableProperties) as ConsumableProperties
		return maxf(warm.satiety, 0.0) if warm != null else 0.0
	var best := 0.0
	for recipe in HomeStove.get_recipes():
		if recipe.costs.has(item.id) and recipe.level == 0 and recipe.book.is_empty():
			best = maxf(best, (ItemDatabase.get_item(recipe.makes).find(ConsumableProperties) as ConsumableProperties).satiety * recipe.count)
	return best


static func _count_food(part: Part, node: Node, home: Home) -> void:
	var night := LongNight.find(node)
	var days := get_food_days(get_all_stores(node, home), night.his_portion if night != null else 1.0, night.her_portion if night != null else 1.0)
	var wanted := get_days(node)
	part.share = days / wanted
	part.number = _tr("READY_DAYS") % minf(days, 99.0)
	if days < wanted:
		part.missing.append(_tr("READY_FOOD_MISSING") % (wanted - days))


static func _count_firewood(part: Part, node: Node, home: Home) -> void:
	var stove := home.get_stove()
	if stove == null:
		return
	var hours := stove.get_fuel_hours(get_all_stores(node, home))
	var wanted := get_days(node) * FIRE_HOURS
	part.share = hours / wanted
	part.number = _tr("READY_HOURS") % roundi(hours)
	if hours < wanted:
		part.missing.append(_tr("READY_WOOD_MISSING") % ceili((wanted - hours) * 60.0 * stove.type.burn_rate / (ItemDatabase.get_item(&"firewood").find(FuelProperties) as FuelProperties).minutes))


static func _look_at_house(part: Part, home: Home) -> void:
	var door := home.get_front_door()
	var at_door := 0.0
	if door != null and not door.is_broken:
		at_door = (0.3 + 0.35 * minf(home.get_level(&"door"), 2.0)) * lerpf(0.5, 1.0, door.health.current / door.health.maximum)
	if home.get_level(&"door") < 1:
		part.missing.append(_tr("UPGRADE_DOOR"))
	var windows := home.get_windows()
	var covered := windows.filter(func(window: WindowPane) -> bool: return window.is_boarded).size()
	if covered < windows.size():
		part.missing.append(_tr("READY_WINDOWS") % (windows.size() - covered))
	if home.get_level(&"insulation") < 1:
		part.missing.append(_tr("UPGRADE_INSULATION"))
	if home.get_level(&"shell") < 1 and not home.is_snowed_in():
		part.missing.append(_tr("UPGRADE_SHELL"))
	if home.draught > 0.0 or door != null and door.is_damaged():
		part.missing.append(_tr("WORK_REPAIRS"))
	part.share = 0.25 * at_door + 0.25 * covered / maxf(windows.size(), 1.0) + 0.25 * minf(home.get_level(&"insulation") / 2.0, 1.0) + 0.25 * minf(home.get_level(&"shell"), 1.0) - home.draught * 0.3
	part.number = "%d %%" % roundi(clampf(part.share, 0.0, 1.0) * 100.0)


static func _reckon_warmth(part: Part, node: Node, home: Home) -> void:
	var degrees := get_expected(node, home)
	part.share = inverse_lerp(TOO_COLD, WARM_ENOUGH, degrees)
	part.number = "%d°" % roundi(degrees)
	if degrees >= WARM_ENOUGH:
		return
	for id: StringName in [&"stove", &"insulation", &"shell"]:
		if home.get_level(id) < 2 and not (id == &"shell" and home.is_snowed_in()):
			part.missing.append(_tr(Home.find_upgrade(id).get_name_key(home.get_level(id) + 1)))
	if home.get_stove() != null and home.get_stove().needs_sweeping():
		part.missing.append(_tr("WORK_SWEEP_FLUE"))


## How warm the living room stays at the worst of it with a fire day and night.
static func get_expected(node: Node, home: Home) -> float:
	var season := Season.find(node)
	var stove := home.get_stove()
	if stove == null:
		return 0.0
	return home.building.get_climate().expect(Home.LIVING_ROOM, season.get_lowest() if season != null else -45.0, stove.get_warmth_when_lit())


static func _count_supplies(part: Part, node: Node, home: Home) -> void:
	var stores := get_all_stores(node, home)
	var sum := 0.0
	for entry in SUPPLIES:
		var count := 0
		for id: StringName in entry[1]:
			count += stores.count(id)
		if entry[0] == "READY_BOTTLES":
			count += floori(home.water.water + home.water.snow)
		sum += minf(count / float(entry[2]), 1.0)
		if count < entry[2]:
			part.missing.append("%s  %d/%d" % [_tr(entry[0]), count, entry[2]])
	part.share = sum / SUPPLIES.size()
	part.number = "%d/%d" % [SUPPLIES.size() - part.missing.size(), SUPPLIES.size()]


static func _look_at_her(part: Part, node: Node) -> void:
	var sister := Sister.find(node)
	if sister == null:
		return
	var needs := sister.needs
	part.share = (needs.health * 2.0 + needs.warmth + needs.satiety + needs.joy + needs.bond + (100.0 - needs.fear) + (100.0 - needs.illness)) / 800.0
	part.number = "%d %%" % roundi(part.share * 100.0)
	for trouble in needs.get_troubles():
		part.missing.append(_tr("READY_HER_" + trouble.to_upper()))
	if needs.bond < 50.0:
		part.missing.append(_tr("READY_HER_TRUST"))


static func _tr(key: String) -> String:
	return TranslationServer.translate(key)
