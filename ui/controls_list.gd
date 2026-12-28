class_name ControlsList
extends GridContainer
## Which key does what. Reads the input map, so it is right whatever that says.


func _ready() -> void:
	refresh()


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and is_node_ready():
		refresh.call_deferred()              # children cannot be replaced while they are being told


func refresh() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	for control: Array in InputNames.CONTROLS:
		var pair := HBoxContainer.new()
		pair.add_theme_constant_override(&"separation", 4)
		pair.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var cap := PanelContainer.new()
		cap.theme_type_variation = &"Key"
		cap.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var key := Label.new()
		key.text = InputNames.of_all(control[1])
		cap.add_child(key)
		var text := Label.new()
		text.text = tr(control[0])
		text.theme_type_variation = &"Dim"
		pair.add_child(cap)
		pair.add_child(text)
		add_child(pair)
