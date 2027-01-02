class_name District
extends Node2D
## Root of a playable map. Everything that must depth-sort lives under `Sorted`.

## The street seen from a room, where sunlit snow would otherwise outshine everything.
const SEEN_FROM_INSIDE := Color(0.60, 0.64, 0.72)
const SHADE_SECONDS := 0.35
const EDGE_TILES := 2.0
## Which pixels of the ground atlas and, below it, of the snow overlay show snow.
const SNOW_MASK := preload("res://assets/prototype/tiles/snow_mask.png")

## Area the player can reach, in tiles.
@export var playable_tiles := Rect2i(0, 0, 40, 40)
## The camera centre stays this many tiles inside the playable area.
@export var camera_inset := 2.0

## Share of the ground under the deep snow of the great cold, see SnowCover.
var snow_cover := 0.0

var _seen_from: Building
var _shade: Tween

@onready var sorted: Node2D = $Sorted
@onready var player_start: Marker2D = $PlayerStart
## The floors above the ground, or null where there are none.
@onready var storeys := get_node_or_null(^"Storeys") as Storeys


func _ready() -> void:
	add_to_group(&"district")
	for node in sorted.get_children():
		if node is Building:
			(node as Building).view_changed.connect(_on_view_changed.bind(node))


func _on_view_changed(view: Building.View, building: Building) -> void:
	if view == Building.View.INSIDE:
		_seen_from = building
	elif _seen_from == building:
		_seen_from = null
	else:
		return
	if _shade != null:
		_shade.kill()
	_shade = create_tween().set_parallel()
	for layer: CanvasItem in [$Ground, $Snow, $Decals]:
		_shade_to(layer, _seen_from != null)
	for node in sorted.get_children():
		if node is Prop or node is TileMapLayer or node is Building or node is UpgradePart:
			var is_outdoors := _seen_from != null and node != _seen_from and not (node is Prop and _seen_from.contains((node as Prop).global_position))
			var is_drift := node is UpgradePart and (node as UpgradePart).upgrade == SnowCover.WINTER
			if is_drift and is_outdoors:             # goes with the walls it leans against, or it would hide the rooms
				_shade.tween_property(node, "modulate", Color(SEEN_FROM_INSIDE, 0.0), SHADE_SECONDS)
			else:
				_shade_to(node as CanvasItem, is_outdoors)


## Without waiting, for whoever comes back from an upper floor.
func finish_shading() -> void:
	if _shade != null and _shade.is_valid():
		_shade.custom_step(SHADE_SECONDS)


## People and what they dropped keep their colours: they are what one looks out for.
func _shade_to(item: CanvasItem, is_shaded: bool) -> void:
	_shade.tween_property(item, "modulate", SEEN_FROM_INSIDE if is_shaded else Color.WHITE, SHADE_SECONDS)


## The building somebody is in, or null out in the open.
static func building_at(who: Node2D) -> Building:
	return building_at_point(who, who.global_position)


static func building_at_point(node: Node, point: Vector2) -> Building:
	for building: Building in node.get_tree().get_nodes_in_group(&"buildings"):
		if building.contains(point):
			return building
	return null


## What is under somebody's feet. Snow where there is no map, as in small tests.
static func floor_at(who: Node2D, building := building_at(who)) -> FloorType:
	var found: FloorType = null
	var district := who.get_tree().get_first_node_in_group(&"district") as District
	if building != null:
		found = building.get_floor(who.global_position)
	elif district != null:
		found = district.get_ground(who.global_position)
	return found if found != null else FloorType.find(&"snow")


## Floor type named by a tile of the ground tile set, or null.
static func read_floor(layer: TileMapLayer, cell: Vector2i) -> FloorType:
	var data := layer.get_cell_tile_data(cell) if layer != null else null
	var id: String = data.get_custom_data("floor") if data != null else ""
	return FloorType.find(id) if not id.is_empty() else null


func cover_with_snow(share: float) -> void:
	if snow_cover == share:
		return
	snow_cover = share
	var layer := get_node_or_null(^"Decals/DeepSnow") as TileMapLayer
	if layer != null:
		layer.visible = share > 0.0
		(layer.material as ShaderMaterial).set_shader_parameter(&"cover", share)


## Ground at `point` outside of buildings. Patches of snow lie on top of the rest.
func get_ground(point: Vector2) -> FloorType:
	if snow_cover >= 0.5:
		return FloorType.find(&"snow")
	var tile := Iso.screen_to_tile(point - global_position)
	var cell := Vector2i(tile.floor())
	# The column of a snow tile says which corners are covered: 1 top, 2 right, 4 bottom, 8 left.
	var corner := Vector2i((tile - Vector2(cell)).round())
	var covered := ($Snow as TileMapLayer).get_cell_atlas_coords(cell).x
	if covered > 0 and covered & {Vector2i(0, 0): 1, Vector2i(1, 0): 2, Vector2i(1, 1): 4, Vector2i(0, 1): 8}[corner]:
		return FloorType.find(&"snow")
	return read_floor($Ground as TileMapLayer, cell)


## True if the pixel at `point` shows snow. The floor type is the same for a quarter of a
## tile; the ragged edges of the snow, and the bare spots in a trampled yard, are not.
func is_snow_at(point: Vector2) -> bool:
	if snow_cover >= 0.5:
		return true
	var middle := (point - global_position).floor() + Vector2(0.5, 0.5)       # or it might belong to the tile next to it
	var cell := Vector2i(Iso.screen_to_tile(middle).floor())
	var pixel := Vector2i((middle - Iso.tile_to_screen(cell) + Vector2(Iso.HALF_TILE.x, 0.0)).floor())
	return _shows_snow($Snow as TileMapLayer, cell, pixel) or _shows_snow($Ground as TileMapLayer, cell, pixel)


func _shows_snow(layer: TileMapLayer, cell: Vector2i, pixel: Vector2i) -> bool:
	var source := layer.get_cell_source_id(cell)
	if source < 0:
		return false
	var ground := layer.tile_set.get_source(0) as TileSetAtlasSource
	var from := layer.get_cell_atlas_coords(cell) * Iso.TILE_SIZE + Vector2i(0, ground.texture.get_height() * source)
	return SNOW_MASK.get_bitv(from + pixel)


## Of the floor the player is on.
func get_camera_bounds() -> Rect2:
	return Rect2(playable_tiles).grow(-camera_inset) if storeys == null or storeys.level == 0 else storeys.get_camera_bounds(storeys.level)


## Close to where the map ends, so that whoever appears there has come from further away.
func is_at_edge(point: Vector2) -> bool:
	return not Rect2(playable_tiles).grow(-EDGE_TILES).has_point(Iso.screen_to_tile(point - global_position))


func get_spawn_points() -> Array[SpawnPoint]:
	var result: Array[SpawnPoint] = []
	for node in $SpawnPoints.get_children():
		if node is SpawnPoint:
			result.append(node)
	return result
