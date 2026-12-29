class_name Mark
extends Control
## One of the small white icons (assets/prototype/ui/stat_*.png), tinted. Twice as large under
## a finger, like the text beside it.

const FOLDER := "res://assets/prototype/ui/stat_%s.png"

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


static func create(new_icon: StringName, new_color := UiStyle.DIM) -> Mark:
	var mark := Mark.new()
	mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mark.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mark.icon = new_icon
	mark.color = new_color
	return mark


static func get_texture(id: StringName) -> Texture2D:
	return load(FOLDER % id) as Texture2D if not id.is_empty() else null


func _ready() -> void:
	_measure()


func _notification(what: int) -> void:
	if what == NOTIFICATION_THEME_CHANGED:
		_measure()


func _get_size() -> Vector2:
	return _texture.get_size() * (2.0 if UiStyle.is_touch else 1.0) if _texture != null else Vector2.ZERO


func _measure() -> void:
	custom_minimum_size = _get_size().max(Vector2(0, row_height))
	queue_redraw()


func _draw() -> void:
	if _texture != null:
		draw_texture_rect(_texture, Rect2(((size - _get_size()) * 0.5).floor(), _get_size()), false, color)
