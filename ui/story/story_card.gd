class_name StoryCard
extends CanvasLayer
## A few pages of the story, white on black, while the world stands still. Any key, click or
## tap goes on; "back" leaves out the rest.

signal closed

const WIDTH_PC := 300.0
const WIDTH_TOUCH := 500.0
const FADE_SECONDS := 0.7
## Whoever is still pressing something does not skip the first page.
const GRACE_SECONDS := 0.5

var _pages: Array[String] = []
var _index := 0
var _grace_left := 0.0
var _tween: Tween

@onready var _safe: Control = $Safe
@onready var _heading: Label = %Heading
@onready var _text: Label = %Text
@onready var _hint: Label = %Hint
@onready var _skip: Button = %Skip


func _ready() -> void:
	hide()
	_skip.pressed.connect(close)
	UiStyle.add_sounds(self)
	get_viewport().size_changed.connect(_fit)
	_fit()


func set_touch(enabled: bool) -> void:
	_text.custom_minimum_size.x = WIDTH_TOUCH if enabled else WIDTH_PC
	_hint.text = "CARD_ON_TOUCH" if enabled else "CARD_ON_KEYS"


func open(title: String, pages: Array[String]) -> void:
	_heading.text = tr(title)
	_pages = pages
	_index = 0
	_grace_left = GRACE_SECONDS
	show()
	_show_page()


func go_on() -> void:
	if _index < _pages.size() - 1:
		_index += 1
		_show_page()
	else:
		close()


func close() -> void:
	if visible:
		hide()
		closed.emit()


func _process(delta: float) -> void:
	_grace_left -= delta


func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed(&"pause"):
		get_viewport().set_input_as_handled()
		close()
		return
	var is_press := event.is_pressed() and not event.is_echo() and (event is InputEventKey or event is InputEventMouseButton or event is InputEventScreenTouch or event is InputEventJoypadButton)
	if is_press and event is InputEventMouse and _skip.is_visible_in_tree() and _skip.get_global_rect().has_point((_skip.make_input_local(event) as InputEventMouse).position + _skip.global_position):
		return
	if is_press:
		get_viewport().set_input_as_handled()
		if _grace_left <= 0.0:
			go_on()


func _show_page() -> void:
	_text.text = tr(_pages[_index])
	_skip.visible = _pages.size() - _index > 1
	if _tween != null:
		_tween.kill()
	_text.modulate.a = 0.0
	_tween = create_tween()
	_tween.tween_property(_text, "modulate:a", 1.0, FADE_SECONDS)


func _fit() -> void:
	ScreenArea.apply(_safe)
