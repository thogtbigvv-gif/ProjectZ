class_name Section
extends HBoxContainer
## A small heading with a hairline that runs on to the edge: what follows belongs together.

@export var text: String:
	set(value):
		text = value
		_label.text = value

var _label := Label.new()


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override(&"separation", 6)
	_label.theme_type_variation = &"Dim"
	add_child(_label)
	var line := ColorRect.new()
	line.color = UiStyle.LINE
	line.custom_minimum_size.y = 1.0
	line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(line)
