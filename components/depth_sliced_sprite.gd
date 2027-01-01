@tool
class_name DepthSlicedSprite2D
extends Node2D
## Draws one long sprite as vertical strips that each y-sort on their own.
##
## A single sort point cannot be right for a 4 m car lying diagonally on screen:
## a character near the far bumper would pop in front of it. Each strip here uses
## the ground depth of the object's centre line at that column instead.

@export var texture: Texture2D:
	set(value):
		texture = value
		_rebuild()
## Pixel inside the texture that sits on this node's position.
@export var origin := Vector2.ZERO:
	set(value):
		origin = value
		_rebuild()
## Screen y change per x pixel along the object: 0.5 for tile x, -0.5 for tile y.
@export var slope := 0.5:
	set(value):
		slope = value
		_rebuild()
## Left and right end of the centre line, in pixels from the origin.
@export var span := Vector2(-32, 32):
	set(value):
		span = value
		_rebuild()
## Depth of the centre line at x = 0.
@export var base_y := 0.0:
	set(value):
		base_y = value
		_rebuild()
## Only these columns of the texture are drawn, from x to y. Zero = all of them. For things with
## a bend in their front edge, which need one of these on either side of it.
@export var columns := Vector2i.ZERO:
	set(value):
		columns = value
		_rebuild()
@export var strip_width := 16:
	set(value):
		strip_width = maxi(value, 4)
		_rebuild()


func _init() -> void:
	y_sort_enabled = true


func _ready() -> void:
	_rebuild()


func _rebuild() -> void:
	if not is_node_ready():
		return
	for child in get_children(true):
		child.free()
	if texture == null:
		return
	var size := texture.get_size()
	var first := floori((span.x + origin.x) / strip_width) * strip_width
	var x := mini(first, 0)
	var limits := columns if columns != Vector2i.ZERO else Vector2i(0, int(size.x))
	while x < size.x:
		var left := maxi(x, limits.x)
		var right := mini(x + strip_width, limits.y)
		if right > left:
			_add_strip(left, right - left, size.y)
		x += strip_width


func _add_strip(left: int, width: int, height: float) -> void:
	var centre := left + width * 0.5 - origin.x
	var depth := base_y + clampf(centre, span.x, span.y) * slope
	var strip := Sprite2D.new()
	strip.texture = texture
	strip.light_mask = light_mask
	strip.centered = false
	strip.region_enabled = true
	strip.region_rect = Rect2(left, 0, width, height)
	strip.position = Vector2(0, depth)
	strip.offset = Vector2(left - origin.x, -origin.y - depth)
	add_child(strip, false, Node.INTERNAL_MODE_BACK)
