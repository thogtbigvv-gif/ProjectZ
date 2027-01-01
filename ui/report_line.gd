class_name ReportLine
extends HBoxContainer
## One statement of a Condition.Line: its icon, its words and, at the right, a number.

const APART_PC := 4
const APART_TOUCH := 7
## Instead of a width: as wide as the words are.
const ONE_ROW := -1.0

var text: String:
	get:
		return _label.text

var _mark := Mark.create(&"")
var _label := Label.new()
var _aside := Label.new()


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mark.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART        # or a long text stretches the panel for a moment
	_aside.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	add_child(_mark)
	add_child(_label)
	add_child(_aside)


## `width` is what there is for all of it, or ONE_ROW.
## `most_rows` is 0 for as many as it takes. Returns how many rows it has become.
func show_line(line: Condition.Line, width: float, most_rows := 0) -> int:
	var color := UiStyle.DIM if line.level == Condition.Level.FINE else UiStyle.color_of(line.level)
	var apart := APART_TOUCH if UiStyle.is_touch else APART_PC
	add_theme_constant_override(&"separation", apart)
	_mark.visible = not line.icon.is_empty()
	_mark.icon = line.icon
	_mark.color = color
	_mark.row_height = _label.get_line_height()
	_aside.visible = not line.aside.is_empty()
	_aside.text = line.aside
	_aside.modulate = UiStyle.GROWTH if line.is_gain else color
	_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if width != ONE_ROW else TextServer.AUTOWRAP_OFF
	_label.text = line.text
	_label.modulate = color
	if width == ONE_ROW:
		return 1
	for part: Control in [_mark, _aside]:
		width -= part.get_combined_minimum_size().x + apart if part.visible else 0.0
	_label.size.x = width                    # or it breaks after every letter at first
	_label.max_lines_visible = -1
	_label.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	_label.custom_minimum_size.y = 0.0
	var rows := _label.get_line_count()
	if most_rows > 0:
		rows = clampi(rows, 1, most_rows)
		_label.max_lines_visible = rows
		_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_WORD_ELLIPSIS
		_label.custom_minimum_size.y = rows * _label.get_line_height() + (rows - 1) * _label.get_theme_constant(&"line_spacing")
	return rows
