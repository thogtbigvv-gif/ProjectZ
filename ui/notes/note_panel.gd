class_name NotePanel
extends CanvasLayer
## Shows what is written on a note. The world does not wait for slow readers; walking away,
## being hit, the button, the interact key or "back" puts it down again.

const CLOSE_DISTANCE_M := 2.2
const WIDTH_PC := 320.0
const WIDTH_TOUCH := 340.0

var _player: Player
var _note: Note

@onready var _safe: Control = $Safe
@onready var _panel: PanelContainer = $Safe/Panel
@onready var _text: Label = $Safe/Panel/Box/Text
@onready var _button: Button = $Safe/Panel/Box/Close


func _ready() -> void:
	hide()
	_button.pressed.connect(close)
	UiStyle.add_sounds(self)
	get_viewport().size_changed.connect(_fit)
	_fit()


func bind(player: Player) -> void:
	close()
	_player = player
	player.note_opened.connect(show_note)
	player.health.damaged.connect(func(_amount: float, _source: Node2D) -> void: close())


func set_touch(enabled: bool) -> void:
	_text.custom_minimum_size.x = WIDTH_TOUCH if enabled else WIDTH_PC


## The same note a second time closes it.
func show_note(note: Note) -> void:
	if visible and note == _note:
		close()
		return
	_note = note
	_text.text = tr(note.text_key)
	show()
	ScreenArea.shrink(_panel)
	UiStyle.rise(self, _safe)


func close() -> void:
	hide()
	_note = null


func _process(_delta: float) -> void:
	if visible and (not is_instance_valid(_note) or not is_instance_valid(_player) or Iso.distance(_player.global_position, _note.global_position) > CLOSE_DISTANCE_M):
		close()


func _fit() -> void:
	ScreenArea.apply(_safe)
