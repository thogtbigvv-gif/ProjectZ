class_name Reach
extends RefCounted
## Whether an arm gets from one place to another. One sees through a window, but it is still a
## wall; furniture in between is only leaned over.

## Pieces of furniture that may stand in between.
const MOST_BETWEEN := 6


## `ignored`: bodies that belong to the thing itself. A door leaf does not hide its own handle.
static func is_free(node: Node2D, from: Vector2, to: Vector2, ignored: Array[RID] = []) -> bool:
	var space := node.get_world_2d().direct_space_state
	var query := PhysicsRayQueryParameters2D.create(from, to, CollisionLayers.SIGHT | CollisionLayers.WORLD)
	var passed := ignored.duplicate()
	for _i in MOST_BETWEEN:
		query.exclude = passed
		var hit := space.intersect_ray(query)
		if hit.is_empty():
			return true
		if hit.collider is TileMapLayer or (hit.collider as CollisionObject2D).collision_layer & CollisionLayers.SIGHT:
			return false
		passed.append(hit.rid)
	return true


## The bodies of a node and of its children.
static func get_bodies(of: Node) -> Array[RID]:
	var bodies: Array[RID] = []
	for node: Node in [of] + of.get_children():
		if node is CollisionObject2D:
			bodies.append((node as CollisionObject2D).get_rid())
	return bodies
