class_name Building
extends Node2D
## A multi-storey building that opens up when the player needs to see inside.
##
## Child nodes, all optional and produced by tools/bake/building_baker.gd:
##   BackWalls   far walls, showing their interior side
##   FrontWalls  near walls, showing the facade;  FrontStubs  their cut-down version
##   Partitions  interior walls, collision only;  PartitionStubs  what is drawn
##   Fixtures    signs and canopies mounted on the facade
##   Upper       every storey above ground level plus the roof
##   Floor       the ground floor's tiles;  Doors, Windows, Furniture  what stands in it
##   Climate     the temperature of every room
##   Hangings    what hangs on the far walls, seen only from inside
##   Spots       where people can do something, see ActivitySpot
##   Stains      what lies on the floor and is part of it;  Ledges  balconies seen from above
##   Veil        keeps closed rooms dark, on the upper floors

signal view_changed(view: View)

enum View { OUTSIDE, INSIDE, BEHIND }

const CHECK_SECONDS := 0.1
const FADE_SECONDS := 0.22
const BEHIND_BACK_WALL_ALPHA := 0.35
const CLOSED_ALPHA := 0.45
## See tools/art/tiles.py.
const WALLS_PER_BLOCK := 14

## Stable ID, written by the bakers. See EntityId.
@export var entity_id: StringName
## Ground area in tiles, from this node's position.
@export var footprint := Vector2i(4, 4)
@export var storeys := 1
## How far a roof that is not flat rises above the top storey.
@export var roof_height_px := 0
## Nobody gets in: whoever lives there keeps the door shut. One does not see inside either.
@export var is_closed := false

var view := View.OUTSIDE
## Somebody looks in through a window.
var is_peeked := false
## Shown from the street although he stands in it: he looks at what is, or will be, out there.
var is_seen_from_outside := false

var _check_left := 0.0
var _tween: Tween


func _ready() -> void:
	add_to_group(&"buildings")
	for path: NodePath in [^"Floor", ^"BackWalls", ^"Hangings", ^"PartitionStubs", ^"Furniture"]:
		if has_node(path):
			WorldLight.set_place(get_node(path), WorldLight.INDOORS)
	for path: NodePath in [^"FrontStubs", ^"Doors"]:
		if has_node(path):
			WorldLight.set_place(get_node(path), WorldLight.ANYWHERE)


func _physics_process(delta: float) -> void:
	_check_left -= delta
	if _check_left > 0.0:
		return
	_check_left = CHECK_SECONDS
	var player := get_tree().get_first_node_in_group(&"player") as Node2D
	if player != null:
		set_view(View.OUTSIDE if is_seen_from_outside else View.INSIDE if is_peeked else view_for(player.global_position))


## The temperature of its rooms, or null.
func get_climate() -> RoomClimate:
	return get_node_or_null(^"Climate") as RoomClimate


## Ground area in tiles, relative to this node.
func get_tile_rect() -> Rect2:
	return Rect2(Vector2.ZERO, footprint)


func contains(point: Vector2) -> bool:
	return get_tile_rect().has_point(Iso.screen_to_tile(point - global_position))


## One of the upper floors of the block, see Storeys.
func is_storey() -> bool:
	return has_node(^"Veil")


## True if somebody at `point`, inside, cannot be seen from where the player is, and sorting by
## position would draw them anyway.
func hides(point: Vector2) -> bool:
	var veil := get_node_or_null(^"Veil") as Veil
	return veil != null and veil.hides(point)


## Takes off everything from storey `from` on, as if one stood on it and looked down. 0 = nothing.
func set_cut(from: int) -> void:
	for part in $Upper.get_children():
		var storey := storeys
		if part is MountedProp:
			storey = roundi((part as MountedProp).lift_px / float(Iso.STOREY_PX))
		elif part.name.begins_with("Storey"):
			storey = int(String(part.name).trim_prefix("Storey"))
		(part as CanvasItem).visible = from == 0 or storey < from
	for part in $Fixtures.get_children():
		if part is MountedProp:
			(part as MountedProp).visible = from == 0 or (part as MountedProp).lift_px <= from * Iso.STOREY_PX


## What one walks on at `point`, or null where there is no floor.
func get_floor(point: Vector2) -> FloorType:
	return District.read_floor(get_node_or_null(^"Floor") as TileMapLayer, Vector2i(Iso.screen_to_tile(point - global_position).floor()))


## Sets one full-tile wall as two half tiles. `cell` is the map tile whose far edge
## ("n" = up-right side, "w" = up-left side) carries the wall, `row` its row in the atlas.
static func put_wall(layer: TileMapLayer, axis: String, cell: Vector2i, row: int) -> void:
	var sub := cell * 2
	if axis == "n":
		layer.set_cell(sub, 0, wall_tile(0, row))
		layer.set_cell(sub + Vector2i(1, 0), 0, wall_tile(1, row))
	else:
		# The two axes share the corner cell, so west walls live in a sibling layer.
		var west := layer.get_node(^"West") as TileMapLayer
		west.set_cell(sub + Vector2i(0, 1), 0, wall_tile(2, row))
		west.set_cell(sub, 0, wall_tile(3, row))


## The row of the wall that stands there, or -1.
static func get_wall(layer: TileMapLayer, axis: String, cell: Vector2i) -> int:
	var at := layer.get_cell_atlas_coords(cell * 2) if axis == "n" else (layer.get_node(^"West") as TileMapLayer).get_cell_atlas_coords(cell * 2 + Vector2i(0, 1))
	@warning_ignore("integer_division")
	return at.y + at.x / 4 * WALLS_PER_BLOCK if at.y >= 0 else -1


## Where half a wall is in the atlas, which is folded to fit beside the props.
static func wall_tile(column: int, row: int) -> Vector2i:
	@warning_ignore("integer_division")
	return Vector2i(column + 4 * (row / WALLS_PER_BLOCK), row % WALLS_PER_BLOCK)


## How the building should be shown when the player stands at `point`.
func view_for(point: Vector2) -> View:
	if contains(point):
		return View.INSIDE
	var tile := Iso.screen_to_tile(point - global_position)
	# Moving straight down the screen adds the same amount to both tile axes, so the
	# building hides `point` if that diagonal enters the footprint within its height.
	var area := get_tile_rect()
	var enter := maxf(area.position.x - tile.x, area.position.y - tile.y)
	var leave := minf(area.end.x - tile.x, area.end.y - tile.y)
	var height_tiles := (storeys * Iso.STOREY_PX + roof_height_px) / float(Iso.TILE_SIZE.y)
	if enter > 0.0 and enter < leave and enter < height_tiles:
		return View.BEHIND
	return View.OUTSIDE


func set_view(new_view: View, at_once := false) -> void:
	if new_view == view:
		return
	view = new_view
	if _tween != null:
		_tween.kill()
	_tween = create_tween().set_parallel()
	var open := view != View.OUTSIDE
	if is_closed:
		_fade(^"Upper", CLOSED_ALPHA if open else 1.0)
		view_changed.emit(view)
		return
	_fade(^"Upper", 0.0 if open else 1.0)
	_fade(^"FrontWalls", 0.0 if open else 1.0)
	_fade(^"Fixtures", 0.0 if open else 1.0)
	for path: NodePath in [^"BackWalls", ^"Hangings"]:
		_fade(path, [0.0, 1.0, BEHIND_BACK_WALL_ALPHA][view])
	view_changed.emit(view)
	if at_once:
		_tween.custom_step(FADE_SECONDS * 2.0)


func _fade(path: NodePath, alpha: float) -> void:
	var node := get_node_or_null(path) as CanvasItem
	if node == null:
		return
	node.show()
	_tween.tween_property(node, "modulate:a", alpha, FADE_SECONDS)
	if alpha <= 0.0:                    # hidden layers cost nothing but still collide
		_tween.tween_callback(node.hide).set_delay(FADE_SECONDS)
