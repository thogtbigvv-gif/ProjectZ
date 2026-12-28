class_name ItemDrops
extends Node
## Puts items on the ground: onto a pile close by if it has room, else onto a new one.

const PILE := preload("res://world/ground_pile.tscn")
const MERGE_DISTANCE_M := 1.2

## Y-sorted node the piles go into.
var parent: Node2D

var _next_id := 1


## Returns false, leaving `stack` untouched, if there is nothing to drop.
func drop(stack: ItemStack, at: Vector2) -> bool:
	if stack == null or stack.count <= 0:
		return false
	for pile: GroundPile in get_tree().get_nodes_in_group(&"ground_piles"):
		if not pile.is_queued_for_deletion() and Iso.distance(pile.global_position, at) <= MERGE_DISTANCE_M and pile.container.get_grid().add(stack):
			return true
	var pile := create_pile(at)
	pile.container.get_grid().add(stack)
	pile.watch()
	return true


func create_pile(at: Vector2, id := &"") -> GroundPile:
	var pile := PILE.instantiate() as GroundPile
	pile.entity_id = id if not id.is_empty() else StringName("pile#%d" % _next_id)
	_next_id = maxi(_next_id, String(pile.entity_id).get_slice("#", 1).to_int()) + 1
	pile.position = at
	parent.add_child(pile)
	return pile
