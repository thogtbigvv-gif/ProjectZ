class_name SwingArc
extends Node2D
## The way of a blow, for a moment: how far it reached and whether it met anything.
## Drawn in whole pixels like everything else.

const SECONDS := 0.16
## Height of the hands above the ground.
const HEIGHT_PX := 20.0
## Share of the arc that is visible at once.
const TAIL := 0.6
const ALPHA_HIT := 0.8
const ALPHA_MISS := 0.38
const LIGHT := Color("e2e0d6")
const SHADOW := Color("0d0e14")

@export var melee: MeleeComponent

var _time := INF
var _direction := Vector2.ZERO
var _reach := 0.0
var _half_angle := 0.0
var _has_hit := false
## 1 from left to right, -1 back again.
var _side := 1.0


func _ready() -> void:
	z_index = 1
	var unlit := CanvasItemMaterial.new()
	unlit.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	material = unlit
	melee.swept.connect(show_blow)
	set_process(false)


func show_blow(direction: Vector2, reach_m: float, half_angle_deg: float, has_hit: bool, is_back := false) -> void:
	_direction = direction
	_reach = reach_m
	_half_angle = deg_to_rad(half_angle_deg)
	_side = -1.0 if is_back else 1.0
	_has_hit = has_hit
	_time = 0.0
	set_process(true)
	queue_redraw()


func is_showing() -> bool:
	return _time < SECONDS


func _process(delta: float) -> void:
	_time += delta
	set_process(is_showing())
	queue_redraw()


func _draw() -> void:
	if not is_showing():
		return
	var head := _time / SECONDS * (1.0 + TAIL)
	var alpha := (ALPHA_HIT if _has_hit else ALPHA_MISS) * lerpf(0.55, 1.0, Daylight.brightness_at(self))
	var steps := ceili(_half_angle * 2.0 * Iso.to_screen(Vector2(_reach, 0.0)).length())
	var last := Vector2.INF
	for i in steps + 1:
		var share := i / float(steps)
		var strength := 1.0 - (head - share) / TAIL
		if strength <= 0.0 or strength > 1.0:
			continue
		var at := (Iso.to_screen(_direction.rotated(lerpf(-_half_angle, _half_angle, share) * _side) * _reach) - Vector2(0, HEIGHT_PX)).round()
		if at == last:
			continue
		last = at
		var width := 2.0 if strength > 0.5 else 1.0
		draw_rect(Rect2(at + Vector2(0, width), Vector2(width, 1)), Color(SHADOW, alpha * strength * 0.7))     # shows on snow
		draw_rect(Rect2(at, Vector2(width, width)), Color(LIGHT, alpha * strength))
