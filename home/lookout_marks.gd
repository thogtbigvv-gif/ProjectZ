class_name LookoutMarks
extends CanvasLayer
## A small arrow above everybody he sees from the lookout, also in the dark.

const SIZE := 5.0
const ABOVE := 46.0

var zombies: Array[Zombie] = []

var _canvas := Node2D.new()


func _init() -> void:
	layer = 1
	follow_viewport_enabled = true
	add_child(_canvas)
	_canvas.draw.connect(_draw_marks)


func _process(_delta: float) -> void:
	_canvas.queue_redraw()


func _draw_marks() -> void:
	for zombie in zombies:
		if not is_instance_valid(zombie):
			continue
		var tip := zombie.global_position - Vector2(0, ABOVE)
		var color := UiStyle.color_of(Condition.Level.DANGER if not zombie.is_unaware() else Condition.Level.WARN)
		_canvas.draw_colored_polygon(PackedVector2Array([tip + Vector2(-SIZE - 1.5, -SIZE * 1.4 - 1.0), tip + Vector2(SIZE + 1.5, -SIZE * 1.4 - 1.0), tip + Vector2(0, 2.0)]), Color(0, 0, 0, 0.6))
		_canvas.draw_colored_polygon(PackedVector2Array([tip + Vector2(-SIZE, -SIZE * 1.4), tip + Vector2(SIZE, -SIZE * 1.4), tip]), color)
