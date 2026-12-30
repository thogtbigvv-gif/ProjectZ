class_name ItemDrops
extends Node
## Puts items on the ground: onto a pile close by if it has room, else onto a new one.

const PILE := preload("res://world/ground_pile.tscn")
const MERGE_DISTANCE_M := 1.2
## What does not lie there because somebody dropped it, by GroundPile.kind: picture and container.
const KINDS: Dictionary[StringName, Array] = {
	&"crate": ["res://world/props/baked/supply_crate.tres", "res://data/containers/supply_crate.tres"],
	&"branches": ["res://world/props/baked/branches.tres", "res://data/containers/branches.tres"],
}

## Y-sorted node the piles go into.
var parent: Node2D


func _ready() -> void:
	add_to_group(&"item_drops")


## Null where nothing can be dropped, as in small tests.
static func find(node: Node) -> ItemDrops:
	return node.get_tree().get_first_node_in_group(&"item_drops") as ItemDrops


## Returns false, leaving `stack` untouched, if there is nothing to drop.
func drop(stack: ItemStack, at: Vector2) -> bool:
	if stack == null or stack.count <= 0:
		return false
	for pile: GroundPile in get_tree().get_nodes_in_group(&"ground_piles"):
		if pile.kind.is_empty() and not pile.is_queued_for_deletion() and Iso.distance(pile.global_position, at) <= MERGE_DISTANCE_M and pile.container.get_grid().add(stack):
			return true
	var pile := create_pile(at)
	pile.container.get_grid().add(stack)
	pile.watch()
	return true


func create_pile(at: Vector2, id := &"", kind := &"") -> GroundPile:
	var pile := PILE.instantiate() as GroundPile
	if KINDS.has(kind):
		pile.kind = kind
		(pile.get_node(^"Visual") as Sprite2D).texture = load(KINDS[kind][0]) as Texture2D
		(pile.get_node(^"Container") as LootContainer).type = load(KINDS[kind][1]) as LootContainerType
	pile.entity_id = id if not id.is_empty() else EntityId.create("pile")
	pile.position = at
	parent.add_child(pile)
	return pile
