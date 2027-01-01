@tool
class_name SoftBox
extends StyleBox
## The plate everything in the interface lies on: round corners, a colour that gets a little darker
## towards the bottom, a hairline around it, and a shadow. Panels, strips, buttons and fields in
## ui/theme.tres are all made of it, so that they belong together.

@export var top := Color("1c1f28"):
	set(value):
		top = value
		emit_changed()
@export var bottom := Color("14161d"):
	set(value):
		bottom = value
		emit_changed()
@export var radius := 4.0
## The hairline, in units of the interface. The light falls from above.
@export var line := Color(1, 1, 1, 0.1)
@export var line_bottom := Color(1, 1, 1, 0.04)
@export var line_width := 0.6
## A mark at the left side, in the colour of what it says.
@export var edge := Color(0, 0, 0, 0):
	set(value):
		edge = value
		emit_changed()
@export var edge_width := 2.0
@export var shadow := Color(0, 0, 0, 0)
@export var shadow_width := 0.0
## So much is missing above and below, because what stood there is not shown at the moment.
@export var cut := Vector2.ZERO:
	set(value):
		if value != cut:
			cut = value
			emit_changed()
## The shape is larger than the control by so much, for what has to be seen around something.
@export var grows := 0.0


func _draw(canvas: RID, rect: Rect2) -> void:
	rect = rect.grow(grows).grow_individual(0.0, -cut.x, 0.0, -cut.y)
	if rect.size.x <= 0.0 or rect.size.y <= 0.0:
		return
	var shape := Smooth.round_rect(rect, radius)
	Smooth.halo(canvas, shape, shadow_width, shadow)
	Smooth.fill(canvas, shape, top, bottom)
	if edge.a > 0.0:
		Smooth.fill(canvas, Smooth.round_rect(rect, radius, 0.0, minf(edge_width / rect.size.x, 1.0)), edge, edge)
	Smooth.outline(canvas, shape, line_width, line, line_bottom)


func _get_draw_rect(rect: Rect2) -> Rect2:
	return rect.grow(grows + shadow_width + 1.0)


func _get_minimum_size() -> Vector2:
	return Vector2.ZERO
