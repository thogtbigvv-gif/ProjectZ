class_name HouseView
extends Control
## The house as it is at this moment, in a frame of its own: the same world seen by a second
## camera. It looks at the place it is told to, and slides over when that changes.

const PICTURES_PER_SECOND := 20.0
const SLIDE_SPEED := 9.0
## Around what it is to show, in pixels of the art, and no closer than this.
const MARGIN := Vector2(24, 40)
const CLOSEST := Vector2(150, 110)
## Things stand on the ground and rise from it.
const LIFT_PX := 26.0
## Below half the size single pixels would get lost. If whole pixels almost fit, they are worth more
## than the edges.
const SMALLEST := 0.5
const ALMOST := 0.75
const RIM := Color(1, 1, 1, 0.14)

var _view := SubViewport.new()
var _camera := Camera2D.new()
var _picture := TextureRect.new()
var _wanted := Vector2.INF
var _next := 0.0
## Art pixels that fit in, and how many of the screen each of them takes.
var _shown := Vector2i.ONE


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_view.disable_3d = true
	_view.snap_2d_transforms_to_pixel = true
	_view.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	_camera.process_callback = Camera2D.CAMERA2D_PROCESS_PHYSICS
	_view.add_child(_camera)
	add_child(_view)
	_picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_picture.stretch_mode = TextureRect.STRETCH_SCALE
	add_child(_picture)
	var rim := Panel.new()
	var box := StyleBoxFlat.new()
	box.draw_center = false
	box.border_color = RIM
	box.set_border_width_all(1)
	rim.add_theme_stylebox_override(&"panel", box)
	rim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(rim)


func _ready() -> void:
	_view.world_2d = get_viewport().world_2d
	_picture.texture = _view.get_texture()


## `area` is on the ground, in global coordinates.
func look_at_area(area: Rect2) -> void:
	var is_first := _wanted == Vector2.INF
	_wanted = area.get_center() - Vector2(0, LIFT_PX)
	_fit((area.size + MARGIN * 2.0).max(CLOSEST))
	if is_first:
		_camera.global_position = _wanted


## Forgets where it was: the next time it does not slide there.
func leave() -> void:
	_wanted = Vector2.INF


func _process(delta: float) -> void:
	if not is_visible_in_tree() or _wanted == Vector2.INF:
		return
	_camera.global_position = _camera.global_position.lerp(_wanted, 1.0 - exp(-SLIDE_SPEED * delta))
	_next -= delta
	if _next <= 0.0:
		_next = 1.0 / PICTURES_PER_SECOND
		_view.render_target_update_mode = SubViewport.UPDATE_ONCE


## Whole pixels of the screen for every pixel of the art if there is room for it, or else as small as
## it takes.
func _fit(wanted: Vector2) -> void:
	var stretch := maxf(get_viewport().get_stretch_transform().get_scale().x, 0.01)
	var pixels := size * stretch
	if pixels.x < 1.0 or pixels.y < 1.0:
		return
	var factor := minf(pixels.x / wanted.x, pixels.y / wanted.y)
	factor = floorf(maxf(factor, 1.0)) if factor >= ALMOST else maxf(factor, SMALLEST)
	var shown := Vector2i((pixels / factor).ceil())
	_picture.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST if factor >= 1.0 else CanvasItem.TEXTURE_FILTER_LINEAR
	_picture.size = Vector2(shown) * factor / stretch
	if shown != _shown:
		_shown = shown
		_view.size = shown
