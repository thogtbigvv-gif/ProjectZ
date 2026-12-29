class_name NoteReader
extends PanelContainer
## The notes one has read so far, to be read again: one sheet at a time, the latest first.

signal closed

const WIDTH_PC := 340.0
const WIDTH_TOUCH := 400.0

var _keys: Array[String] = []
var _index := 0

@onready var _text: Label = $Box/Text
@onready var _page: Label = $Box/Row/Page
@onready var _older: Button = $Box/Row/Older
@onready var _newer: Button = $Box/Row/Newer
@onready var _done: Button = $Box/Row/Done


func _ready() -> void:
	_older.pressed.connect(_turn.bind(-1))
	_newer.pressed.connect(_turn.bind(1))
	_done.pressed.connect(closed.emit)


func set_touch(enabled: bool) -> void:
	_text.custom_minimum_size.x = WIDTH_TOUCH if enabled else WIDTH_PC


## `keys` in the order in which they were found.
func show_notes(keys: Array[String]) -> void:
	_keys = keys
	_index = keys.size() - 1
	_turn(0)
	show()


func get_first_button() -> Button:
	return _done if _older.disabled else _older


func _turn(by: int) -> void:
	_index = clampi(_index + by, 0, _keys.size() - 1)
	_text.text = tr(_keys[_index])
	_page.text = "%d / %d" % [_index + 1, _keys.size()]
	_older.disabled = _index == 0
	_newer.disabled = _index == _keys.size() - 1
	ScreenArea.shrink(self)
