class_name Ornament
extends Control
## One row of the alkhan khee, the hammer pattern of chests, felt and gers, as a fine line. Closes
## the head of a panel, and fades out towards its end.

const QUIET := Color("8a8473")
## One figure, in units of the interface: a line that goes up, turns inwards, and comes back.
const STEP := 1.4
const WIDTH := 0.5
const FIGURE: Array[Vector2i] = [Vector2i(0, 4), Vector2i(0, 0), Vector2i(4, 0), Vector2i(4, 3), Vector2i(2, 3), Vector2i(2, 2), Vector2i(3, 2),
	Vector2i(3, 1), Vector2i(1, 1), Vector2i(1, 4), Vector2i(5, 4)]
const FIGURE_WIDTH := 6
const FIGURE_HEIGHT := 4
## The pattern takes so much of the width, the rest is a hairline.
const SHARE := 0.34

@export var color := QUIET:
	set(value):
		color = value
		queue_redraw()


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size.y = FIGURE_HEIGHT * STEP + 1.0


func _draw() -> void:
	var number := maxi(floori(size.x * SHARE / (FIGURE_WIDTH * STEP)), 1)
	var bottom := FIGURE_HEIGHT * STEP + 0.5
	for i in number:
		var faded := Color(color, color.a * (1.0 - 0.75 * i / number))
		var at := Vector2(i * FIGURE_WIDTH * STEP + 0.5, 0.5)
		var points := PackedVector2Array()
		for point in FIGURE:
			points.append(at + Vector2(point) * STEP)
		points.append(at + Vector2(FIGURE_WIDTH, FIGURE_HEIGHT) * STEP)
		draw_polyline(points, faded, WIDTH)
	var from := number * FIGURE_WIDTH * STEP + 0.5
	draw_polyline_colors(PackedVector2Array([Vector2(from, bottom), Vector2(size.x, bottom)]), PackedColorArray([Color(color, color.a * 0.3), Color(color, color.a * 0.08)]), WIDTH)
