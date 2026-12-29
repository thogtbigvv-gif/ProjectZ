class_name Ger
extends Building
## A round felt tent with one room. Its position is the middle of the floor, not a corner.
## Uses the same parts as every building: `Upper` is the tent as seen from outside.

## In metres from the middle: the woven rug around the stove.
const RUG_FROM := 0.62
const RUG_TO := 1.62

@export var radius_m := 2.5


func contains(point: Vector2) -> bool:
	return Iso.distance(global_position, point) < radius_m


func get_tile_rect() -> Rect2:
	var radius := radius_m / Iso.TILE_SIDE_M
	return Rect2(Vector2.ONE * -radius, Vector2.ONE * radius * 2.0)


func get_floor(point: Vector2) -> FloorType:
	var distance := Iso.distance(global_position, point)
	return FloorType.find(&"soft" if distance > RUG_FROM and distance < RUG_TO else &"wood")


func hides(_point: Vector2) -> bool:
	return view == View.OUTSIDE and not is_closed


func set_view(new_view: View, at_once := false) -> void:
	super(new_view, at_once)
	if is_closed:
		return
	# From outside the tent covers what stands in it and a door that swings inwards. Sorting
	# by position cannot know that, so they are not drawn.
	$Furniture.visible = view != View.OUTSIDE
	# The dead and dropped things do not move. Zombies look after themselves.
	for group: StringName in [&"corpses", &"ground_piles"]:
		for thing: Node2D in get_tree().get_nodes_in_group(group):
			if contains(thing.global_position):
				thing.visible = view != View.OUTSIDE
	for door in $Doors.get_children():
		(door.get_node(^"Open") as CanvasItem).modulate.a = 0.0 if view == View.OUTSIDE else 1.0
