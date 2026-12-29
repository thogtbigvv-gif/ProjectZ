class_name Ornament
extends Control
## One row of the alkhan khee, the hammer pattern of chests, felt and gers. Closes the head of a
## panel. The line goes on where no whole figure fits any more.

const FIGURE := preload("res://assets/prototype/ui/ornament.png")
const QUIET := Color("3a3c46")

@export var color := QUIET:
	set(value):
		color = value
		queue_redraw()


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size.y = FIGURE.get_height()


func _draw() -> void:
	var figure := FIGURE.get_size()
	var number := floori(size.x / figure.x)
	draw_texture_rect(FIGURE, Rect2(0, 0, number * figure.x, figure.y), true, color)
	draw_rect(Rect2(number * figure.x, figure.y - 1.0, size.x - number * figure.x, 1.0), color)
