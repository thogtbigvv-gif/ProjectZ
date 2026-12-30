class_name LootPlace
extends Node
## Containers that belong together: a flat, a shop, a street. What is in them is decided for
## all of them at once when the first is opened, so that one flat does not hold three
## flashlights, and so that a whole place can turn out rich or bare. Everything follows from
## the world seed: nothing about it needs to be saved.

enum State { UNTOUCHED, SEARCHED, PLUNDERED }

## How much is left, by State.
const LEFT: Array[float] = [1.4, 0.95, 0.3]
## Limits for LootOdds.quality, so that luck stays luck.
const WORST := 0.35
const BEST := 1.5

## Which one it is within its building. Part of the seed, not of saved games.
@export var id: StringName
@export var kind: LootPlaceKind
## In tiles, from the parent's position. Empty for everything that no other place covers.
@export var areas: Array[Rect2i] = []

## EntityId of a container -> what is in it.
var _contents: Dictionary[String, Array] = {}
## The rules `_contents` were made for.
var _made_for := {}


func _ready() -> void:
	add_to_group(&"loot_places")


## The place a container belongs to. Null for corpses, piles and the family's own cupboards.
static func of(container: LootContainer) -> LootPlace:
	var prop := container.get_parent() as Prop
	if prop == null:
		return null
	var host := prop.get_parent()
	while host != null and not host is Building and not host is District:
		host = host.get_parent()
	var rest: LootPlace = null
	for place: LootPlace in container.get_tree().get_nodes_in_group(&"loot_places"):
		if place.get_parent() != host:
			continue
		if place.areas.is_empty():
			rest = place
		elif place.covers(prop.global_position):
			return place
	return rest


func covers(point: Vector2) -> bool:
	var tile := Iso.screen_to_tile(point - (get_parent() as Node2D).global_position)
	return areas.any(func(area: Rect2i) -> bool: return Rect2(area).has_point(tile))


## What became of it. With a fate of its own for every container, that of `container`.
func get_state(container: LootContainer = null) -> State:
	var rng := _get_rng("state" if kind.is_shared or container == null else "state/" + EntityId.of(container))
	return rng.rand_weighted(PackedFloat32Array([kind.untouched, kind.searched, kind.plundered])) as State


## Settles what is where, while everything still stands: furniture that is broken up in a saved
## game must not change what its neighbours hold.
static func decide_all(tree: SceneTree) -> void:
	for place: LootPlace in tree.get_nodes_in_group(&"loot_places"):
		place.decide()


## What is in `container`. To be asked once, by the container itself.
func get_contents(container: LootContainer) -> Array[ItemStack]:
	decide()
	var found: Array[ItemStack] = []
	found.assign(_contents.get(EntityId.of(container), []))
	return found


## Once for a world is enough.
func decide() -> void:
	var settings := SandboxSettings.active
	var rules := settings.to_dict()
	if _made_for == rules:
		return
	_made_for = rules
	_contents.clear()
	var here: Dictionary[int, LootContainer] = {}
	for container: LootContainer in get_tree().get_nodes_in_group(&"containers"):
		if get_parent().is_ancestor_of(container) and of(container) == self and container.get_loot() != null:
			here[settings.seed_for(EntityId.of(container))] = container
	# Whoever comes first has the best chances, so the order is a different one in every world.
	var order := here.keys()
	order.sort()
	var odds := LootOdds.new(kind)
	for number: int in order:
		var container := here[number]
		var rng := RandomNumberGenerator.new()
		rng.seed = number
		var amount := LEFT[get_state(container)] * container.stock * rng.randf_range(1.0 - kind.spread, 1.0 + kind.spread)
		odds.quality = clampf(amount, WORST, BEST)
		_contents[EntityId.of(container)] = container.get_loot().roll(rng, settings.loot_amount * amount, odds)


func _get_rng(about: String) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = SandboxSettings.active.seed_for("%s/%s/%s" % [EntityId.of(get_parent()), id, about])
	return rng
