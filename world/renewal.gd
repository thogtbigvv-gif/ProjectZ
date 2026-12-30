class_name Renewal
extends Node
## What the settlement gives again. Nothing refills by itself: others pass through and leave
## something behind, the wind brings down branches. It happens at dawn, out of his sight, never
## at home, and an emptied place stays empty for days.
##
## Crates from the air are world events (data/events/crate.tres), cars that can be taken apart are
## Salvage.

const DAWN_HOUR := 5.0
## Of what a place held in the beginning.
const SHARE := 0.55

@export_group("Others who pass through")
## Whole days a place has been empty before anything can be in it again.
@export var empty_days := 3
## Chance per dawn from then on.
@export_range(0, 1) var refill_chance := 0.28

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

## EntityId -> dawns since it was seen to be empty.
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
	var population := Population.find(self)
	var now_empty: Dictionary[String, int] = {}
	for container: LootContainer in get_tree().get_nodes_in_group(&"containers"):
		if not container.is_spent() or not can_refill(container):
			continue
		var id := EntityId.of(container)
		var days: int = _empty.get(id, -1) + 1
		if days >= empty_days and rng.randf() < refill_chance * amount and (population == null or not population.is_in_view(container.global_position, population.config.keep_away_m)):
			container.refill()
		else:
			now_empty[id] = days
	_empty = now_empty


## Not at home, not what belongs to the story, nothing that lies about, and nothing behind a door that
## nobody can open.
static func can_refill(container: LootContainer) -> bool:
	var prop := container.get_parent() as Prop
	if prop == null or container.is_familiar or container.get_loot() == null or not container.get_loot().certain.is_empty() or prop.has_node(^"Neighbour"):
		return false
	if not container.enabled or Storeys.level_of(container, container.global_position) > 0:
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
