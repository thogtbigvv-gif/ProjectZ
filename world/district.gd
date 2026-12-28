class_name District
extends Node2D
## Root of a playable map. Everything that must depth-sort lives under `Sorted`.

## Area the player can reach, in tiles.
@export var playable_tiles := Rect2i(0, 0, 40, 40)
## The camera centre stays this many tiles inside the playable area.
@export var camera_inset := 2.0

@onready var sorted: Node2D = $Sorted
@onready var player_start: Marker2D = $PlayerStart


func _ready() -> void:
	add_to_group(&"district")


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


## Ground at `point` outside of buildings. Patches of snow lie on top of the rest.
func get_ground(point: Vector2) -> FloorType:
	var tile := Iso.screen_to_tile(point - global_position)
	var cell := Vector2i(tile.floor())
	# The column of a snow tile says which corners are covered: 1 top, 2 right, 4 bottom, 8 left.
	var corner := Vector2i((tile - Vector2(cell)).round())
	var covered := ($Snow as TileMapLayer).get_cell_atlas_coords(cell).x
	if covered > 0 and covered & {Vector2i(0, 0): 1, Vector2i(1, 0): 2, Vector2i(1, 1): 4, Vector2i(0, 1): 8}[corner]:
		return FloorType.find(&"snow")
	return read_floor($Ground as TileMapLayer, cell)


func get_camera_bounds() -> Rect2:
	return Rect2(playable_tiles).grow(-camera_inset)


func get_spawn_points() -> Array[SpawnPoint]:
	var result: Array[SpawnPoint] = []
	for node in $SpawnPoints.get_children():
		if node is SpawnPoint:
			result.append(node)
	return result
