class_name UpgradeRoof
extends UpgradePart
## The same roof with another picture. Both have the same size and the same origin.

const CROSS_SECONDS := 0.7

@export var halves: Array[NodePath] = []
@export var picture: Texture2D

var _before: Texture2D


func show_level(level: int) -> void:
	var is_wanted := level >= from_level
	if is_wanted == (_before != null):
		return
	if is_wanted:
		_before = _get_half(0).texture
	for i in halves.size():
		_get_half(i).texture = picture if is_wanted else _before
	if not is_wanted:
		_before = null


func is_there() -> bool:
	return _before != null


func get_middle() -> Vector2:
	var building := _get_half(0).get_parent().get_parent() as Building
	return building.to_global(Iso.tile_to_screen(Vector2(building.footprint) * 0.5))


func make_ghost() -> Node2D:
	return _copy(picture)


func place_ghost(ghost: Node2D) -> void:
	_get_half(0).get_parent().add_child(ghost)


## The old one fades away above the new one.
func reveal(_index: int) -> void:
	if _before == null:
		return
	var old := _copy(_before)
	place_ghost(old)
	var fade := old.create_tween()
	fade.tween_property(old, "modulate:a", 0.0, CROSS_SECONDS)
	fade.tween_callback(old.queue_free)


func _get_half(index: int) -> DepthSlicedSprite2D:
	return get_node(halves[index]) as DepthSlicedSprite2D


## `origin` is where the far corner of the house is in `texture`. Other pictures than that of a whole roof
## have less around it.
func _copy(texture: Texture2D, origin := Vector2.INF) -> Node2D:
	var whole := Node2D.new()
	whole.y_sort_enabled = true
	for i in halves.size():
		var real := _get_half(i)
		var columns := real.columns
		if origin != Vector2.INF:
			var width := int(texture.get_size().x)
			var shift := int(origin.x - real.origin.x)
			columns = Vector2i(clampi(columns.x + shift, 0, width), clampi(columns.y + shift, 0, width))
			if columns.x == columns.y:
				continue
		var half := DepthSlicedSprite2D.new()
		half.texture = texture
		half.origin = real.origin if origin == Vector2.INF else origin
		half.columns = columns
		half.slope = real.slope
		half.span = real.span
		half.base_y = real.base_y + 0.5
		half.position = real.position
		half.light_mask = real.light_mask
		whole.add_child(half)
	return whole
