class_name IsoCamera
extends Camera2D
## Smooth follow camera with pixel-perfect zoom steps and tile-space bounds.

## Fired after the zoom step changes; the argument is the logical zoom.
signal zoom_changed(value: float)

@export var target: Node2D
## Higher is snappier. Framerate independent.
@export var follow_speed := 6.0
## How far the view leans towards where the target is heading, in metres.
@export var look_ahead_m := 0.9
@export var default_zoom := 1.0
@export var min_zoom := 0.6
@export var max_zoom := 2.5
## The camera centre stays inside this rectangle, given in tiles.
@export var bounds_tiles := Rect2(0, 0, 0, 0)

var logical_zoom := 1.0
## Seen from high up: one step further away than usual, as far as the pixels of the screen allow.
var is_far := false:
	set(value):
		is_far = value
		_apply_zoom()
## Where somebody looks who stands still, in metres on the ground from where they are.
var glance := Vector2.ZERO

const JOLT_SECONDS := 0.16

var _lead := Vector2.ZERO
var _jolt := Vector2.ZERO
var _jolt_left := 0.0


func _ready() -> void:
	logical_zoom = default_zoom
	get_viewport().size_changed.connect(_apply_zoom)
	_apply_zoom()
	snap_to_target()


func _process(delta: float) -> void:
	if _jolt_left > 0.0:
		_jolt_left = maxf(_jolt_left - delta, 0.0)
		offset = (_jolt * _jolt_left / JOLT_SECONDS).round()


func _physics_process(delta: float) -> void:
	if target == null:
		return
	var heading := Vector2.ZERO
	if target is IsoBody:
		heading = (target as IsoBody).ground_velocity.limit_length(1.0)
	_lead = _lead.lerp(Iso.to_screen(heading * look_ahead_m), 1.0 - exp(-2.5 * delta))
	var goal := clamp_to_bounds(target.global_position + _lead + Iso.to_screen(glance))
	global_position = global_position.lerp(goal, 1.0 - exp(-follow_speed * delta))


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"zoom_in"):
		step_zoom(1)
	elif event.is_action_pressed(&"zoom_out"):
		step_zoom(-1)


## A short knock of the picture towards `direction` (ground space), by whole art pixels.
func jolt(direction: Vector2, pixels: float) -> void:
	_jolt = Iso.to_screen(direction).normalized() * pixels
	_jolt_left = JOLT_SECONDS


func snap_to_target() -> void:
	if target != null:
		_lead = Vector2.ZERO
		glance = Vector2.ZERO
		global_position = clamp_to_bounds(target.global_position)
		reset_physics_interpolation()


func clamp_to_bounds(point: Vector2) -> Vector2:
	if not bounds_tiles.has_area():
		return point
	return Iso.tile_to_screen(Iso.screen_to_tile(point).clamp(bounds_tiles.position, bounds_tiles.end))


## One step is one more (or less) device pixel per art pixel, so sprites are always
## scaled by a whole number, whatever the screen resolution.
func step_zoom(direction: int) -> void:
	var stretch := _stretch()
	var pixels := roundi(logical_zoom * stretch) + direction
	var value := pixels / stretch
	if value < min_zoom - 0.01 or value > max_zoom + 0.01 or pixels < 1:
		return
	logical_zoom = value
	_apply_zoom()
	zoom_changed.emit(logical_zoom)


## Device pixels per art pixel.
func get_pixel_scale() -> int:
	return roundi(zoom.x * _stretch())


func _apply_zoom() -> void:
	var stretch := _stretch()
	zoom = Vector2.ONE * maxf(roundf(logical_zoom * stretch) - float(is_far), 1.0) / stretch


func _stretch() -> float:
	return maxf(get_viewport().get_stretch_transform().get_scale().x, 0.01)
