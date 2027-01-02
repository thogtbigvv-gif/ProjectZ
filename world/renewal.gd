class_name Renewal
extends Node
## What the settlement gives again. Nothing refills by itself: others pass through and leave
## something behind, the wind brings down branches. It happens at dawn, out of his sight and never
## at home. A place that he has cleared stays so for a day at least, it holds less every time, and
## after a few times nobody comes any more: whoever takes everything has seen the last of it in a month.
##
## Upper floors only exist while he is on them. On the others it is written into what is known
## about them, see Storeys.get_left_floors().
##
## Crates from the air are world events (data/events/crate.tres), cars that can be taken apart are
## Salvage.

const DAWN_HOUR := 5.0
## Of what a place held in the beginning, and what is left of that every further time.
const SHARE := 0.55
const LESS_EVERY_TIME := 0.75
## They keep the good things. See LootOdds.quality.
const QUALITY := 0.6
## And they are hungry themselves: what they leave is rarely food, and never enough to live on.
const FOOD := 0.4
## A place counts as cleared with not more than so many things in it that he did not want.
const LEFTOVERS := 2

@export_group("Others who pass through")
## Whole days a place has been cleared before anything can be in it again.
@export var empty_days := 1
## Not more than so many places in one night, and not more than this share of the cleared ones.
@export var most_places := 14
@export_range(0, 1) var most_share := 0.25
## So often does it happen to the same place.
@export var most_times := 3
## Nobody passes by so close to him.
@export var keep_away_m := 12.0

@export_group("Branches")
## Per dawn, and after a night of storm.
@export var falls := 1
@export var falls_after_storm := 3
## Nobody's firewood piles up for ever.
@export var most_lying := 5
@export var pieces_min := 1
@export var pieces_max := 3

var is_paused := false
var rng := RandomNumberGenerator.new()

## EntityId -> dawns since he cleared it.
var _empty: Dictionary[String, int] = {}
var _hours := -1.0
var _has_stormed := false

@onready var _clock := GameClock.find(self)


func _ready() -> void:
	add_to_group(&"renewal")
	rng.randomize()
	if _clock != null:
		_clock.ticked.connect(_on_ticked)


func _on_ticked() -> void:
	var before := _hours
	_hours = _clock.minutes / 60.0
	var weather := Weather.find(self)
	_has_stormed = _has_stormed or weather != null and weather.wind > 0.6
	if before >= 0.0 and floori((before - DAWN_HOUR) / 24.0) < floori((_hours - DAWN_HOUR) / 24.0) and not is_paused:
		dawn()


## Once a day.
func dawn() -> void:
	var amount := SandboxSettings.active.renewal
	if amount > 0.0:
		_refill(amount)
		_bring_down(roundi((falls_after_storm if _has_stormed else falls) * maxf(amount, 1.0)))
	_has_stormed = false


# --- cupboards ----------------------------------------------------------------------------------------

func _refill(amount: float) -> void:
	var cleared := _find_cleared()
	var now_empty: Dictionary[String, int] = {}
	var possible: Array[String] = []
	for id in cleared:
		now_empty[id] = _empty.get(id, -1) + 1
		if now_empty[id] >= empty_days and not (cleared[id] is LootContainer and _is_near(cleared[id])):
			possible.append(id)
	possible.sort()                                # the same dice, the same places
	for _i in mini(roundi(most_places * amount), ceili(possible.size() * minf(most_share * amount, 1.0))):
		var id: String = possible.pop_at(rng.randi() % possible.size())
		if cleared[id] is LootContainer:
			(cleared[id] as LootContainer).refill()
		else:
			LootContainer.refill_state(cleared[id])
		now_empty.erase(id)
	_empty = now_empty


## EntityId -> the container, or what is known about it if it stands on a floor where nobody is.
func _find_cleared() -> Dictionary[String, Variant]:
	var found: Dictionary[String, Variant] = {}
	for container: LootContainer in get_tree().get_nodes_in_group(&"containers"):
		if container.is_opened() and container.refills < most_times and container.get_grid().stacks.size() <= LEFTOVERS and can_refill(container):
			found[EntityId.of(container)] = container
	var storeys := Storeys.find(self)
	if storeys != null:
		var floors := storeys.get_left_floors()
		for at in floors:
			var containers: Dictionary = floors[at].get("containers", {})
			for id: String in containers:            # what belongs to the building: no corpse, nothing he dropped
				if floors[at].get("furniture", {}).get(id, {}).get("broken", false):
					continue                         # in pieces
				if id.begins_with(storeys.get_plan(at).entity_id + "/") and LootContainer.is_bare(containers[id]) and int(containers[id].get("refills", 0)) < most_times:
					found[id] = containers[id]
	return found


## Nothing appears around him: neither within reach of his ears nor before his eyes, and nothing on the
## floor he sleeps on.
func _is_near(container: LootContainer) -> bool:
	var population := Population.find(self)
	return Storeys.level_of(container, container.global_position) > 0 or population != null and population.is_in_view(container.global_position, keep_away_m)


## How much there is in a place for the nth time.
static func get_share(times: int) -> float:
	return SHARE * pow(LESS_EVERY_TIME, times - 1)


## Not at home, not what belongs to the story, nothing that lies about, and nothing behind a door that
## nobody can open.
static func can_refill(container: LootContainer) -> bool:
	var prop := container.get_parent() as Prop
	if prop == null or container.is_familiar or container.get_loot() == null or not container.get_loot().certain.is_empty() or prop.has_node(^"Neighbour"):
		return false
	if not container.enabled:
		return false
	var building := District.building_at_point(container, prop.global_position)
	return building == null or not building.is_closed


# --- wood ---------------------------------------------------------------------------------------------

func _bring_down(number: int) -> void:
	var drops := ItemDrops.find(self)
	if drops == null:
		return
	var lying := get_tree().get_nodes_in_group(&"ground_piles").filter(func(pile: GroundPile) -> bool: return pile.kind == &"branches").size()
	var trees := get_tree().get_nodes_in_group(&"furniture").filter(func(one: Breakable) -> bool: return one.needs_axe and not one.is_broken)
	for _i in mini(number, most_lying - lying):
		if trees.is_empty():
			return
		var tree := (trees.pop_at(rng.randi() % trees.size()) as Breakable).get_parent() as Prop
		var at := PathFollower.nearest_walkable(tree, tree.global_position + Iso.to_screen(Vector2.from_angle(rng.randf() * TAU) * 1.1))
		var population := Population.find(self)
		if Iso.distance(at, tree.global_position) > 2.5 or population != null and population.is_in_view(at, population.config.keep_away_m):
			continue
		var pile := drops.create_pile(at, &"", &"branches")
		pile.container.get_grid().add(ItemDatabase.make(&"firewood", rng.randi_range(pieces_min, pieces_max)))
		pile.watch()


# --- saved games -----------------------------------------------------------------------------------------

func save_state() -> Dictionary:
	return {empty = _empty.duplicate(), storm = _has_stormed}


## An empty state is a new game, or one from before 0.7.5: what is empty then has just been emptied.
func load_state(state: Dictionary) -> void:
	_empty.clear()
	var saved: Dictionary = state.get("empty", {})
	for id: String in saved:
		_empty[id] = int(saved[id])
	_has_stormed = state.get("storm", false)
	_hours = _clock.minutes / 60.0
