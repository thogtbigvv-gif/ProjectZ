class_name Prop
extends StaticBody2D
## Static scenery. Tall, wide props fade while the player stands behind them.

const CHECK_SECONDS := 0.12
const FADED_ALPHA := 0.38

## Stable ID, written by the bakers. See EntityId.
@export var entity_id: StringName
@export var fades := false
## Sprite area relative to this node, used to tell whether it covers the player.
@export var cover_rect := Rect2()
## What it looks like with its doors, its drawers or its lid open, and the pixel of that picture that sits
## on this node. Null for things that cannot be opened.
@export var open_picture: Texture2D
@export var open_origin := Vector2.ZERO
## For things that hold something: see LootContainer. They are set here because a scene
## can only change the root of the scenes it is made of.
@export var loot: LootTable
@export_range(0, 2) var stock := 1.0
## For things one can read: the translation key of the text. See Note.
@export var text_key := ""

var is_open := false

var _check_left := 0.0
var _faded := false
## He stands on it, not behind it.
var is_climbed := false
var _closed_picture: Texture2D
var _closed_origin := Vector2.ZERO


func _ready() -> void:
	set_physics_process(fades)
	var container := get_node_or_null(^"Container") as LootContainer
	if container != null:
		container.loot = loot
		container.stock = stock
	var note := get_node_or_null(^"Note") as Note
	if note != null:
		note.text_key = text_key


## Changes the picture and nothing else: whatever else is done to it goes for both of them.
func set_open(wanted: bool) -> void:
	if open_picture == null or wanted == is_open:
		return
	is_open = wanted
	var sliced := $Visual as DepthSlicedSprite2D
	var plain := $Visual as Sprite2D
	if _closed_picture == null:
		_closed_picture = sliced.texture if sliced != null else plain.texture
		_closed_origin = sliced.origin if sliced != null else -plain.offset
	_show(open_picture if wanted else _closed_picture, open_origin if wanted else _closed_origin)


func _show(picture: Texture2D, origin: Vector2) -> void:
	var sliced := $Visual as DepthSlicedSprite2D
	var plain := $Visual as Sprite2D
	if sliced != null:
		sliced.texture = picture
		sliced.origin = origin
	else:
		plain.texture = picture
		plain.offset = -origin


## Something has been taken off it for good, see Salvage. Open or not, it looks like this from now on.
func set_picture(picture: Texture2D, origin: Vector2) -> void:
	open_picture = null
	_show(picture, origin)


## The point of its outline that is nearest to `from`, all in global coordinates.
func get_nearest_edge(from: Vector2) -> Vector2:
	var best := Vector2.INF
	for child in get_children():
		if not child is CollisionPolygon2D:
			continue
		var shape := child as CollisionPolygon2D
		var points := shape.global_transform * shape.polygon
		for i in points.size():
			var at := Geometry2D.get_closest_point_to_segment(Vector2.ZERO, Iso.to_ground(points[i - 1] - from), Iso.to_ground(points[i] - from))
			if at.length_squared() < best.length_squared():
				best = at
	return from + Iso.to_screen(best) if best != Vector2.INF else global_position


func _physics_process(delta: float) -> void:
	_check_left -= delta
	if _check_left > 0.0:
		return
	_check_left = CHECK_SECONDS
	var player := get_tree().get_first_node_in_group(&"player") as Node2D
	if player == null:
		return
	var offset := player.global_position - global_position
	var covered := offset.y < 0.0 and cover_rect.grow_individual(-6, 0, -6, 0).has_point(offset - Vector2(0, 14))
	covered = covered and not is_climbed
	if covered != _faded:
		_faded = covered
		create_tween().tween_property($Visual, "modulate:a", FADED_ALPHA if covered else 1.0, 0.2)
