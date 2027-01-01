@tool
class_name Smooth
extends RefCounted
## Shapes with soft edges for the interface: rounded plates, bars and rings that are sharp on any
## screen. The world is made of pixels, the interface is not. Everything is drawn as one triangle
## list with a rim one real pixel wide that fades out, so no texture and no MSAA is needed.

## Corners and arcs get a point every so many real pixels.
const STEP_PX := 2.5


## How large one real pixel is in units of the interface.
static func get_pixel() -> float:
	var tree := Engine.get_main_loop() as SceneTree
	var factor := tree.root.get_stretch_transform().get_scale().x if tree != null else 1.0
	return 1.0 / maxf(factor, 0.01)


## The outline of a rounded rectangle, clockwise. Between `from` and `to` only, as shares of its
## width: a bar that is half full is still round on the left.
static func round_rect(rect: Rect2, radius: float, from := 0.0, to := 1.0) -> PackedVector2Array:
	radius = clampf(radius, 0.0, minf(rect.size.x, rect.size.y) * 0.5)
	var steps := clampi(ceili(radius * PI * 0.5 / (get_pixel() * STEP_PX)), 1, 12)
	var left := rect.position.x + rect.size.x * from
	var right := rect.position.x + rect.size.x * to
	var points := PackedVector2Array()
	for corner in 4:
		var centre := Vector2(rect.end.x - radius if corner in [0, 1] else rect.position.x + radius, rect.end.y - radius if corner in [1, 2] else rect.position.y + radius)
		for i in steps + 1:
			var point := centre + Vector2.from_angle((corner - 1 + float(i) / steps) * PI * 0.5) * radius
			point.x = clampf(point.x, left, right)
			if points.is_empty() or not point.is_equal_approx(points[-1]):
				points.append(point)
	if points.size() > 1 and points[0].is_equal_approx(points[-1]):
		points.remove_at(points.size() - 1)
	return points


static func circle(centre: Vector2, radius: float) -> PackedVector2Array:
	return round_rect(Rect2(centre - Vector2(radius, radius), Vector2(radius, radius) * 2.0), radius)


## A convex shape, from `top` to `bottom` in colour.
static func fill(canvas: RID, points: PackedVector2Array, top: Color, bottom: Color) -> void:
	if points.size() < 3 or top.a + bottom.a <= 0.0:
		return
	var number := points.size()
	var rim := _push_out(points, get_pixel() * 0.5)
	var inside := _push_out(points, -get_pixel() * 0.5)
	var high := INF
	var low := -INF
	for point in points:
		high = minf(high, point.y)
		low = maxf(low, point.y)
	var colors := PackedColorArray()
	for point in points:
		colors.append(top.lerp(bottom, (point.y - high) / maxf(low - high, 0.001)))
	for i in number:
		colors.append(Color(colors[i], 0.0))
	var indices := PackedInt32Array()
	for i in range(1, number - 1):
		indices.append_array([0, i, i + 1])
	_add_band(indices, number, true)
	inside.append_array(rim)
	RenderingServer.canvas_item_add_triangle_array(canvas, indices, inside, colors)


## Fades out from the outline of a shape: a shadow below it, or a glow around it.
static func halo(canvas: RID, points: PackedVector2Array, width: float, color: Color) -> void:
	if points.size() < 3 or color.a <= 0.0 or width <= 0.0:
		return
	var number := points.size()
	var all := points.duplicate()
	var colors := PackedColorArray()
	colors.resize(number * 3)
	for i in number:
		colors[i] = color
		colors[number + i] = Color(color, color.a * 0.35)      # first quickly, then slowly
		colors[number * 2 + i] = Color(color, 0.0)
	all.append_array(_push_out(points, width * 0.4))
	all.append_array(_push_out(points, width))
	var indices := PackedInt32Array()
	_add_band(indices, number, true)
	_add_band(indices, number, true, number)
	RenderingServer.canvas_item_add_triangle_array(canvas, indices, all, colors)


## A line of `width` along the inside of a closed shape.
static func outline(canvas: RID, points: PackedVector2Array, width: float, top: Color, bottom: Color) -> void:
	if points.size() < 3 or top.a + bottom.a <= 0.0 or width <= 0.0:
		return
	var high := INF
	var low := -INF
	for point in points:
		high = minf(high, point.y)
		low = maxf(low, point.y)
	var colors := PackedColorArray()
	for point in points:
		colors.append(top.lerp(bottom, (point.y - high) / maxf(low - high, 0.001)))
	_band(canvas, points, _push_out(points, -width), colors, true)


## A part of a ring. Angles in turns, 0 at the top, clockwise.
static func ring(canvas: RID, centre: Vector2, radius: float, width: float, color: Color, from := 0.0, to := 1.0) -> void:
	if to <= from or color.a <= 0.0:
		return
	var is_closed := to - from >= 1.0
	var steps := clampi(ceili((to - from) * TAU * radius / (get_pixel() * STEP_PX)), 2, 72)
	var outer := PackedVector2Array()
	var inner := PackedVector2Array()
	var colors := PackedColorArray()
	for i in steps if is_closed else steps + 1:
		var way := Vector2.from_angle((from + (to - from) * i / steps - 0.25) * TAU)
		outer.append(centre + way * radius)
		inner.append(centre + way * (radius - width))
		colors.append(color)
	_band(canvas, outer, inner, colors, is_closed)


## Between two rows of points, with a soft edge on either side.
static func _band(canvas: RID, outer: PackedVector2Array, inner: PackedVector2Array, colors: PackedColorArray, is_closed: bool) -> void:
	var number := outer.size()
	var half := get_pixel() * 0.5
	var points := PackedVector2Array()
	points.resize(number * 4)
	var shades := PackedColorArray()
	shades.resize(number * 4)
	for i in number:
		var across := outer[i] - inner[i]
		var soft := across.normalized() * minf(half, across.length() * 0.5)
		points[i] = outer[i] + soft
		points[number + i] = outer[i] - soft
		points[number * 2 + i] = inner[i] + soft
		points[number * 3 + i] = inner[i] - soft
		shades[i] = Color(colors[i], 0.0)
		shades[number + i] = colors[i]
		shades[number * 2 + i] = colors[i]
		shades[number * 3 + i] = Color(colors[i], 0.0)
	var indices := PackedInt32Array()
	for row in 3:
		_add_band(indices, number, is_closed, number * row)
	RenderingServer.canvas_item_add_triangle_array(canvas, indices, points, shades)


## Two triangles between every pair of neighbours in two rows of `number` points.
static func _add_band(indices: PackedInt32Array, number: int, is_closed: bool, offset := 0) -> void:
	for i in number if is_closed else number - 1:
		var next := (i + 1) % number
		indices.append_array([offset + i, offset + next, offset + number + next, offset + i, offset + number + next, offset + number + i])


## Every point of a clockwise shape, moved outwards by `distance`.
static func _push_out(points: PackedVector2Array, distance: float) -> PackedVector2Array:
	var number := points.size()
	var moved := PackedVector2Array()
	moved.resize(number)
	for i in number:
		var before := (points[i] - points[i - 1]).normalized()
		var after := (points[(i + 1) % number] - points[i]).normalized()
		var way := Vector2(before.y + after.y, -before.x - after.x)
		# In a sharp corner the edge has to move as far as anywhere else.
		moved[i] = points[i] + (way / maxf(way.length_squared() * 0.5, 0.5)) * distance
	return moved
