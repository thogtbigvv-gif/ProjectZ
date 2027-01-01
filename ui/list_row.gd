class_name ListRow
extends Button
## One entry of a ListPanel: a picture, what it is called, what stands in its way, and a number
## at the right.

## Around what is in it, left and right, above and below.
const PADDING := Vector2(9, 4)
## Above and below a picture, which has a rim of its own.
const PADDING_PICTURE := 2.0
## No lower than this, for a finger.
const LEAST_TOUCH := 40.0
const LEAST_PC := 20.0
## How much is left of the picture of something that cannot be made.
const DIM_PICTURE := 0.45
## The reason in the list is quieter than the one beside it: what can be done comes first.
const NOTE_ALPHA := 0.75
const BAR_HEIGHT := 3.0

var _box := HBoxContainer.new()
var _picture := TextureRect.new()
var _title := Label.new()
var _note := Label.new()
var _aside := Label.new()
var _bar := StatBar.new()
var _gain := HBoxContainer.new()
var _gain_text := Label.new()
var _up := Mark.create(&"better", Color.WHITE)


func _init() -> void:
	theme_type_variation = &"ListButton"
	focus_mode = Control.FOCUS_NONE
	toggle_mode = true
	mouse_filter = Control.MOUSE_FILTER_PASS           # a finger may scroll the list from here
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_box.offset_left = PADDING.x
	_box.offset_right = -PADDING.x
	_box.add_theme_constant_override(&"separation", 6)
	_picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var texts := VBoxContainer.new()
	texts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	texts.alignment = BoxContainer.ALIGNMENT_CENTER
	texts.add_theme_constant_override(&"separation", 2)
	for label: Label in [_title, _note]:
		label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	var first := HBoxContainer.new()
	first.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	first.add_child(_title)
	_gain.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_gain.add_theme_constant_override(&"separation", 2)
	_gain.modulate = UiStyle.GROWTH
	_up.factor = 0.7
	_gain.add_child(_up)
	_gain_text.theme_type_variation = &"Small"
	_gain_text.add_theme_color_override(&"font_color", Color.WHITE)
	_gain.add_child(_gain_text)
	first.add_child(_gain)
	texts.add_child(first)
	texts.add_child(_note)
	_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bar.custom_minimum_size.y = BAR_HEIGHT
	texts.add_child(_bar)
	add_child(_box)
	for part: Control in [_picture, texts, _aside]:
		_box.add_child(part)
	_box.minimum_size_changed.connect(_measure)


func show_entry(entry: ListPanel.Entry) -> void:
	_picture.visible = entry.icon != null
	UiStyle.show_picture(_picture, entry.icon)
	_picture.modulate.a = DIM_PICTURE if entry.is_dim else 1.0
	_title.text = entry.text
	_title.modulate = UiStyle.DIM if entry.is_dim else Color.WHITE
	_note.visible = not entry.note.is_empty()
	_note.text = entry.note
	_note.modulate = UiStyle.DIM if entry.note_level == Condition.Level.FINE else Color(UiStyle.color_of(entry.note_level), NOTE_ALPHA)
	_bar.visible = entry.progress >= 0.0
	_bar.calm_color = entry.bar_color
	_bar.reset(maxf(entry.progress, 0.0))
	_gain.visible = not entry.gain.is_empty()
	_gain_text.text = entry.gain
	_up.visible = entry.gain.begins_with("+")
	_aside.visible = not entry.aside.is_empty()
	_aside.text = entry.aside
	_aside.modulate = UiStyle.DIM
	_measure()


func _measure() -> void:
	custom_minimum_size.y = maxf(_box.get_combined_minimum_size().y + (PADDING_PICTURE if _picture.visible else PADDING.y) * 2.0, LEAST_TOUCH if UiStyle.is_touch else LEAST_PC)
