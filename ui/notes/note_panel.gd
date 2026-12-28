class_name NotePanel
extends CanvasLayer
## Shows what is written on a note. The world does not wait for slow readers; walking away,
## being hit, the button, the interact key or "back" puts it down again.

const CLOSE_DISTANCE_M := 2.2
const TEXT_PC := 8
const TEXT_TOUCH := 16

var _player: Player
var _note: Note

@onready var _safe: Control = $Safe
@onready var _panel: PanelContainer = $Safe/Panel
@onready var _text: Label = $Safe/Panel/Box/Text
@onready var _button: Button = $Safe/Panel/Box/Close


func _ready() -> void:
	hide()
	_button.pressed.connect(close)
	get_viewport().size_changed.connect(_fit)
	_fit()


func bind(player: Player) -> void:
	close()
	_player = player
	player.note_opened.connect(show_note)
	player.health.damaged.connect(func(_amount: float, _source: Node2D) -> void: close())


func set_touch(enabled: bool) -> void:
	var size := TEXT_TOUCH if enabled else TEXT_PC
	_text.add_theme_font_size_override(&"font_size", size)
	_button.add_theme_font_size_override(&"font_size", size)
	_button.custom_minimum_size.y = 40.0 if enabled else 0.0
	_text.custom_minimum_size.x = 340.0 if enabled else 240.0


## The same note a second time closes it.
func show_note(note: Note) -> void:
	if visible and note == _note:
		close()
		return
	_note = note
	_text.text = tr(note.text_key)
	show()
	_panel.reset_size()


func close() -> void:
	hide()
	_note = null


func _process(_delta: float) -> void:
	if visible and (not is_instance_valid(_note) or not is_instance_valid(_player) or Iso.distance(_player.global_position, _note.global_position) > CLOSE_DISTANCE_M):
		close()


func _fit() -> void:
	ScreenArea.apply(_safe)
