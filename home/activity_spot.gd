class_name ActivitySpot
extends Node2D
## A place in the house where somebody can do something: a chair, a bed, the rug with the
## toys. Its position is where the body sorts and, for those who sit or lie, where they sit.

## What it is for. See SisterActivity.spots.
@export var id: StringName
## One of Facing.
@export var facing := 0
## How far above the floor the seat or the mattress is, on the screen.
@export var lift_px := 0.0


func _ready() -> void:
	add_to_group(&"activity_spots")


## All places of that kind in `building`.
static func find_all(building: Building, wanted: StringName) -> Array[ActivitySpot]:
	var result: Array[ActivitySpot] = []
	for spot: ActivitySpot in building.get_tree().get_nodes_in_group(&"activity_spots"):
		if spot.id == wanted and building.is_ancestor_of(spot):
			result.append(spot)
	return result
