class_name Mark
extends Control
## One of the white icons in assets/ui/icons, tinted. They are drawn as shapes, not as pixels, and
## are as large as the text beside them needs, under a mouse and under a finger.

const FOLDER := "res://assets/ui/icons/"

@export var icon: StringName:
	set(value):
		if value != icon:
			icon = value
			_texture = get_texture(value)
			_measure()
@export var color := UiStyle.DIM:
	set(value):
		if value != color:
			color = value
			queue_redraw()
## At least so high, with the icon in the middle: as high as the row of text beside it.
var row_height := 0.0:
	set(value):
		if value != row_height:
			row_height = value
			_measure()

## Held on to: what is only drawn does not keep it loaded.
var _texture: Texture2D
## Larger or smaller than the icons in a line of text.
var factor := 1.0:
	set(value):
		if value != factor:
			factor = value
			_measure()


static func create(new_icon: StringName, new_color := UiStyle.DIM) -> Mark:
	var mark := Mark.new()
	mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mark.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mark.icon = new_icon
	mark.color = new_color
	return mark


static func get_texture(id: StringName) -> Texture2D:
	return load(FOLDER + id + ".svg") as Texture2D if not id.is_empty() else null


## Whether it is one of these, and not a picture of something in the world.
static func is_symbol(texture: Texture2D) -> bool:
	return texture != null and texture.resource_path.begins_with(FOLDER)


func _ready() -> void:
	_measure()


func _notification(what: int) -> void:
	if what == NOTIFICATION_THEME_CHANGED:
		_measure()


func _get_size() -> Vector2:
	return Vector2.ONE * UiStyle.get_icon_size() * factor if _texture != null else Vector2.ZERO


func _init() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


func _measure() -> void:
	custom_minimum_size = _get_size().max(Vector2(0, row_height))
	queue_redraw()


func _draw() -> void:
	if _texture != null:
		draw_texture_rect(_texture, Rect2((size - _get_size()) * 0.5, _get_size()), false, color)
