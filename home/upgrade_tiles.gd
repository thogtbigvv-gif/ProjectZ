class_name UpgradeTiles
extends UpgradePart
## Walls, fences or floors of the house that an upgrade replaces by better ones.

## From this node to the TileMapLayer.
@export var layer: NodePath
## Map tiles whose far edge carries the wall, see Building.put_wall(), and its row in the atlas.
@export var north: Array[Vector2i] = []
@export var west: Array[Vector2i] = []
@export var wall_row := -1
## Tiles of the ground layer, and what is to lie on them.
@export var ground: Array[Vector2i] = []
@export var ground_row := -1

## What was there before: cell -> atlas coordinates, one for each of the two wall layers.
var _before: Array[Dictionary] = [{}, {}]
var _is_shown := false


func show_level(level: int) -> void:
	var is_wanted := level >= from_level
	if is_wanted == _is_shown:
		return
	_is_shown = is_wanted
	if is_wanted:
		_remember()
		for i in get_pieces():
			_put(_get_layer(), i)
	else:
		for i in 2:
			for cell: Vector2i in _before[i]:
				_get_layer(i).set_cell(cell, 0, _before[i][cell])
			_before[i].clear()


func is_there() -> bool:
	return _is_shown


func get_middle() -> Vector2:
	var area := Rect2()
	for i in get_pieces():
		var at := get_place(i)
		area = Rect2(at, Vector2.ZERO) if i == 0 else area.expand(at)
	return area.get_center()


func get_pieces() -> int:
	return north.size() + west.size() + ground.size()


func make_ghost() -> Node2D:
	var ghost := TileMapLayer.new()
	var real := _get_layer()
	ghost.tile_set = real.tile_set
	ghost.y_sort_enabled = real.y_sort_enabled
	ghost.collision_enabled = false
	ghost.navigation_enabled = false
	ghost.z_index = real.z_index
	if ground.is_empty():
		var other := ghost.duplicate() as TileMapLayer
		other.name = "West"
		other.position = _get_layer(1).position
		ghost.add_child(other)
	for i in get_pieces():
		_put(ghost, i)
	return ghost


func place_ghost(ghost: Node2D) -> void:
	var real := _get_layer()
	ghost.transform = real.transform
	real.add_sibling(ghost)


## The old tile until it is its turn.
func reveal(index: int) -> void:
	if _is_shown:
		_put(_get_layer(), index)


## Takes back what show_level() has painted, so that reveal() can do it piece by piece.
func begin_reveal() -> void:
	for i in 2:
		for cell: Vector2i in _before[i]:
			_get_layer(i).set_cell(cell, 0, _before[i][cell])


func finish_reveal() -> void:
	if _is_shown:
		for i in get_pieces():
			_put(_get_layer(), i)


## Where a piece is, on the ground, in global coordinates.
func get_place(index: int) -> Vector2:
	var tile: Vector2
	if index < north.size():
		tile = Vector2(north[index]) + Vector2(0.5, 0)
	elif index < north.size() + west.size():
		tile = Vector2(west[index - north.size()]) + Vector2(0, 0.5)
	else:
		tile = Vector2(ground[index - north.size() - west.size()]) + Vector2(0.5, 0.5)
	return (_get_layer().get_parent() as Node2D).to_global(Iso.tile_to_screen(tile))


func _remember() -> void:
	var scratch := make_ghost() as TileMapLayer
	for i in 2:
		var painted := scratch if i == 0 else scratch.get_node_or_null(^"West") as TileMapLayer
		if painted != null:
			for cell in painted.get_used_cells():
				_before[i][cell] = _get_layer(i).get_cell_atlas_coords(cell)
	scratch.free()


func _get_layer(index := 0) -> TileMapLayer:
	var real := get_node(layer) as TileMapLayer
	return real if index == 0 else real.get_node(^"West") as TileMapLayer


func _put(on: TileMapLayer, index: int) -> void:
	if index < north.size():
		Building.put_wall(on, "n", north[index], wall_row)
	elif index < north.size() + west.size():
		Building.put_wall(on, "w", west[index - north.size()], wall_row)
	else:
		var cell := ground[index - north.size() - west.size()]
		on.set_cell(cell, 0, Vector2i(posmod(cell.x, 4) + 4 * posmod(cell.y, 4), ground_row))
