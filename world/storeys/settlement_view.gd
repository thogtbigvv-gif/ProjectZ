class_name SettlementView
extends CanvasLayer
## The settlement as one sees it from an upper floor. It is the real one: a second viewport
## looks at the same world where the block stands, and is shown behind the floor.
##
## It is drawn with one pixel per art pixel and scaled up like everything else, so it costs the
## same on every screen. Exists only while the player is upstairs.

const LAYER := -1
## Rows and columns more than fit on the screen, for what is left over when it moves by less than a pixel.
const SPARE := 2

## What has to be added to a point of the floor to get the point of the street drawn there.
var shift := Vector2.ZERO

var _view := SubViewport.new()
var _picture := TextureRect.new()


func _init() -> void:
	layer = LAYER
	process_priority = 100                       # after the camera
	_view.disable_3d = true
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_view)
	_picture.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_picture.modulate = District.SEEN_FROM_INSIDE
	add_child(_picture)


func _ready() -> void:
	var screen := get_viewport()
	_view.world_2d = screen.world_2d
	_view.canvas_item_default_texture_filter = screen.canvas_item_default_texture_filter
	_view.snap_2d_transforms_to_pixel = screen.snap_2d_transforms_to_pixel
	_view.snap_2d_vertices_to_pixel = screen.snap_2d_vertices_to_pixel
	_picture.texture = _view.get_texture()
	_process(0.0)


func _process(_delta: float) -> void:
	var screen := get_viewport()
	var canvas := screen.get_canvas_transform()
	var zoom := canvas.get_scale()
	var pixels := Vector2i((screen.get_visible_rect().size / zoom).ceil()) + Vector2i.ONE * SPARE
	if _view.size != pixels:
		_view.size = pixels
	var corner := canvas.affine_inverse() * Vector2.ZERO + shift
	var from := corner.floor()
	_view.canvas_transform = Transform2D(0.0, -from)
	_picture.size = pixels
	_picture.scale = zoom
	_picture.position = (from - corner) * zoom


## The part of the street that is on the screen, in global coordinates.
func get_visible_rect() -> Rect2:
	return Rect2(-_view.canvas_transform.origin, _view.size)
