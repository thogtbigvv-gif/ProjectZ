class_name RaceTrack
extends Control
## The course of a HorseRace: two lanes on the floor, and a dyed bone in each.

const RACERS: Array[Texture2D] = [preload("res://assets/prototype/ui/together/racer_his.png"), preload("res://assets/prototype/ui/together/racer_hers.png")]
## Fields per second.
const SPEED := 5.0
const LANE_PC := 20.0
const LANE_TOUCH := 30.0
const RIM := 14.0
const GOAL := Color("d9a94f")

var _shown: Array[float] = [0.0, 0.0]
var _goal: Array[int] = [0, 0]


func _init() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func set_touch(enabled: bool) -> void:
	custom_minimum_size.y = (LANE_TOUCH if enabled else LANE_PC) * 2.0


## `at_once` puts the bones there, otherwise they move.
func show_steps(steps: Array[int], at_once := false) -> void:
	_goal = steps.duplicate()
	if at_once:
		for i in _shown.size():
			_shown[i] = _goal[i]
	queue_redraw()


func is_moving() -> bool:
	return range(_shown.size()).any(func(i: int) -> bool: return not is_equal_approx(_shown[i], _goal[i]))


func _process(delta: float) -> void:
	if not is_visible_in_tree() or not is_moving():
		return
	for i in _shown.size():
		_shown[i] = move_toward(_shown[i], _goal[i], SPEED * delta)
	queue_redraw()


func _draw() -> void:
	var lane := size.y / 2.0
	var field := (size.x - RIM * 2.0) / HorseRace.LENGTH
	draw_rect(Rect2(Vector2.ZERO, size), UiStyle.WELL)
	draw_rect(Rect2(0.0, floorf(lane), size.x, 1.0), UiStyle.LINE)
	for i in HorseRace.LENGTH + 1:
		var x := roundf(RIM + field * i)
		for side in 2:
			var y := roundf(lane * (side + 0.5))
			if i == HorseRace.LENGTH:
				draw_rect(Rect2(x, lane * side + 3.0, 1.0, lane - 6.0), GOAL)
			else:
				draw_rect(Rect2(x - 1.0, y - 1.0, 2.0, 2.0), UiStyle.FAINT)
	for side in 2:
		var texture := RACERS[side]
		var hop := absf(sin(_shown[side] * PI)) * 3.0
		draw_texture(texture, (Vector2(RIM + field * _shown[side], lane * (side + 0.5) - hop) - texture.get_size() * 0.5).round())
