class_name ControlsList
extends GridContainer
## What does what: the keys, read from the input map, so that it is right whatever that says, or
## the buttons on the glass, with the pictures that are on them.

const ICON := "res://assets/prototype/ui/icon_%s.png"
const APART_PC := 4
const APART_TOUCH := 10

## The buttons of a phone instead of the keys.
@export var shows_touch := false


func _ready() -> void:
	refresh()


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and is_node_ready():
		refresh.call_deferred()              # children cannot be replaced while they are being told


func refresh() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	for control: Array in InputNames.TOUCH_CONTROLS if shows_touch else InputNames.CONTROLS:
		var pair := HBoxContainer.new()
		pair.add_theme_constant_override(&"separation", APART_TOUCH if shows_touch else APART_PC)
		pair.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pair.add_child(_make_picture(control[1]) if shows_touch else _make_cap(control[1]))
		var text := Label.new()
		text.text = tr(control[0])
		text.theme_type_variation = &"Dim"
		text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pair.add_child(text)
		add_child(pair)


func _make_cap(actions: Array) -> Control:
	var cap := PanelContainer.new()
	cap.theme_type_variation = &"Key"
	cap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var key := Label.new()
	key.text = InputNames.of_all(actions)
	cap.add_child(key)
	return cap


func _make_picture(icon: String) -> Control:
	var picture := TextureRect.new()
	picture.texture = load(ICON % icon) as Texture2D
	picture.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	picture.custom_minimum_size = Vector2(32, 26)
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return picture
