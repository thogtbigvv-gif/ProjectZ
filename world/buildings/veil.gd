class_name Veil
extends Node2D
## Keeps the rooms of a floor dark until there is an open way to them: nobody sees through a
## closed door. Of a room one has seen before one remembers the furniture, but not who is in it.
##
## A child of the building, with an area above the floor and the far walls and below everything else.

const CHECK_SECONDS := 0.1
const FADE_PER_SECOND := 5.0
const DARK := Color(0.035, 0.045, 0.07)
## How much of it lies over a room that is unknown, and over one that is remembered.
const UNKNOWN := 0.93
const REMEMBERED := 0.5

## Rooms he has looked into.
var seen: Array[int] = []

var _open: Array[int] = []
## What lies over every room, by its number in the RoomClimate: four points for each tile.
var _shapes: Array[PackedVector2Array] = []
var _alphas := PackedFloat32Array()
## Things that stand or hang in a room, by its number.
var _things: Array[Array] = []
var _check_left := 0.0

@onready var _building: Building = get_parent()
@onready var _climate: RoomClimate = _building.get_climate()


func _ready() -> void:
	var cells: Array[Array] = []
	for room in _climate.rooms.size():
		cells.append([])
		_things.append([])
		_alphas.append(UNKNOWN)
	for y in _building.footprint.y:
		for x in _building.footprint.x:
			cells[_room_at(Vector2(x + 0.5, y + 0.5))].append(Vector2i(x, y))
	for room in cells:
		_shapes.append(_get_shape(room))
	for path: NodePath in [^"Furniture", ^"Hangings"]:
		var group := _building.get_node_or_null(path)
		for thing: Node2D in group.get_children() if group != null else [] as Array[Node]:
			# What hangs on a wall has the wall's corner as its position.
			var at := Iso.screen_to_tile(thing.position)
			_things[_room_at(at + (Vector2(0.5, 0.1) if at.y <= 0.0 else Vector2(0.1, 0.5) if at.x <= 0.0 else Vector2.ZERO))].append(thing)


func _process(delta: float) -> void:
	_check_left -= delta
	if _check_left <= 0.0:
		_check_left = CHECK_SECONDS
		look()
	var has_changed := false
	for room in _alphas.size():
		var wanted := _get_wanted(room)
		if not is_equal_approx(_alphas[room], wanted):
			_alphas[room] = move_toward(_alphas[room], wanted, FADE_PER_SECOND * delta)
			has_changed = true
	if has_changed:
		queue_redraw()


## Finds out what can be seen from where the player is.
func look() -> void:
	var player := get_tree().get_first_node_in_group(&"player") as Node2D
	_open.clear()
	if player != null and _building.contains(player.global_position):
		_open = _climate.get_connected_rooms(_climate.get_room(player.global_position))
	for room in _open:
		if room != RoomClimate.OUTSIDE and room not in seen:
			seen.append(room)
	for room in _things.size():
		for thing: Variant in _things[room]:
			if is_instance_valid(thing):
				(thing as Node2D).visible = room in seen
	for group: StringName in [&"corpses", &"ground_piles"]:
		for thing: Node2D in get_tree().get_nodes_in_group(group):
			if _building.contains(thing.global_position):
				thing.visible = _climate.get_room(thing.global_position) in seen


## Without waiting for the darkness to lift, for the moment one arrives.
func look_at_once() -> void:
	look()
	for room in _alphas.size():
		_alphas[room] = _get_wanted(room)
	queue_redraw()


## True if nobody can see who is at `point`.
func hides(point: Vector2) -> bool:
	return _climate.get_room(point) not in _open


func is_seen(point: Vector2) -> bool:
	return _climate.get_room(point) in seen


## All rooms in one go: a polygon for every tile would be a draw call for every tile.
func _draw() -> void:
	var points := PackedVector2Array()
	var colours := PackedColorArray()
	for room in _shapes.size():
		if _alphas[room] <= 0.0:
			continue
		var colour := Color(DARK, _alphas[room])
		points.append_array(_shapes[room])
		for i in _shapes[room].size():
			colours.append(colour)
	if points.is_empty():
		return
	var order := PackedInt32Array()
	@warning_ignore("integer_division")
	for quad in points.size() / 4:
		for corner: int in [0, 1, 2, 0, 2, 3]:
			order.append(quad * 4 + corner)
	RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), order, points, colours)


## Four points for each tile of floor or wall there is in a room.
func _get_shape(cells: Array) -> PackedVector2Array:
	var shape := PackedVector2Array()
	for cell: Vector2i in cells:
		var corner := Vector2(cell)
		shape.append_array(_quad(corner, corner + Vector2(1, 0), corner + Vector2(1, 1), corner + Vector2(0, 1), 0.0))
		if cell.y == 0:
			shape.append_array(_quad(corner, corner + Vector2(1, 0), corner + Vector2(1, 0), corner, Iso.STOREY_PX))
		if cell.x == 0:
			shape.append_array(_quad(corner, corner + Vector2(0, 1), corner + Vector2(0, 1), corner, Iso.STOREY_PX))
	return shape


## Corners in tiles. The first two are drawn `up` pixels higher.
func _quad(a: Vector2, b: Vector2, c: Vector2, d: Vector2, up: float) -> PackedVector2Array:
	var lift := Vector2(0, up)
	return PackedVector2Array([Iso.tile_to_screen(a) - lift, Iso.tile_to_screen(b) - lift, Iso.tile_to_screen(c), Iso.tile_to_screen(d)])


func _get_wanted(room: int) -> float:
	return 0.0 if room in _open else REMEMBERED if room in seen else UNKNOWN


func _room_at(tile: Vector2) -> int:
	return _climate.get_room(_building.to_global(Iso.tile_to_screen(tile)))
