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

enum View { OUTSIDE, INSIDE, BEHIND }

const CHECK_SECONDS := 0.1
const FADE_SECONDS := 0.22
const BEHIND_BACK_WALL_ALPHA := 0.35

## Ground area in tiles, from this node's position.
## Stable ID, written by the bakers. See EntityId.
@export var entity_id: StringName
@export var footprint := Vector2i(4, 4)
@export var storeys := 1

var view := View.OUTSIDE

var _check_left := 0.0
var _tween: Tween


func _physics_process(delta: float) -> void:
	_check_left -= delta
	if _check_left > 0.0:
		return
	_check_left = CHECK_SECONDS
	var player := get_tree().get_first_node_in_group(&"player") as Node2D
	if player != null:
		set_view(view_for(player.global_position))


## How the building should be shown when the player stands at `point`.
func view_for(point: Vector2) -> View:
	var tile := Iso.screen_to_tile(point - global_position)
	if Rect2(Vector2.ZERO, footprint).has_point(tile):
		return View.INSIDE
	# Moving straight down the screen adds the same amount to both tile axes, so the
	# building hides `point` if that diagonal enters the footprint within its height.
	var enter := maxf(-tile.x, -tile.y)
	var leave := minf(footprint.x - tile.x, footprint.y - tile.y)
	var height_tiles := (storeys * Iso.STOREY_PX) / float(Iso.TILE_SIZE.y)
	if enter > 0.0 and enter < leave and enter < height_tiles:
		return View.BEHIND
	return View.OUTSIDE


func set_view(new_view: View) -> void:
	if new_view == view:
		return
	view = new_view
	if _tween != null:
		_tween.kill()
	_tween = create_tween().set_parallel()
	var open := view != View.OUTSIDE
	_fade(^"Upper", 0.0 if open else 1.0)
	_fade(^"FrontWalls", 0.0 if open else 1.0)
	_fade(^"Fixtures", 0.0 if open else 1.0)
	_fade(^"BackWalls", [0.0, 1.0, BEHIND_BACK_WALL_ALPHA][view])


func _fade(path: NodePath, alpha: float) -> void:
	var node := get_node_or_null(path) as CanvasItem
	if node == null:
		return
	node.show()
	_tween.tween_property(node, "modulate:a", alpha, FADE_SECONDS)
	if alpha <= 0.0:                    # hidden layers cost nothing but still collide
		_tween.tween_callback(node.hide).set_delay(FADE_SECONDS)
