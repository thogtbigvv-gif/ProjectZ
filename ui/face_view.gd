class_name FaceView
extends TextureRect
## A face from close up. It blinks, and moves its mouth while it speaks. The pictures are drawn
## by tools/art/portraits.py: a row for every expression, a column for every state. Whose face
## it is: SisterFace, HeroFace.

const CELL := 48
const BLINK_SECONDS := 0.13
const BLINK_EVERY := Vector2(1.8, 5.0)
## So fast does the mouth open and close, and so long does a letter take.
const MOUTH_SECONDS := 0.11
const SECONDS_PER_LETTER := 0.035
const LONGEST_SPEECH := 2.6

enum State { OPEN, BLINK, SPEAK }

var expression: StringName = &"calm":
	set(value):
		if expression != value:
			expression = value
			_show(State.OPEN)

var _picture := AtlasTexture.new()
var _state := State.OPEN
var _until_blink := 2.0
var _speaks_for := 0.0
var _mouth_left := 0.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_picture.atlas = _get_sheet()
	texture = _picture
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST        # every pixel as it was drawn
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stretch_mode = TextureRect.STRETCH_SCALE
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	set_size_factor(1)
	_show(State.OPEN)


func _get_sheet() -> Texture2D:
	return null


## In the order of the rows.
func _get_expressions() -> Array[StringName]:
	return []


## 1 or 2: every pixel stays a square.
func set_size_factor(factor: int) -> void:
	custom_minimum_size = Vector2(CELL, CELL) * factor


## Moves the mouth for as long as it takes to say `text`.
func speak(text: String) -> void:
	_speaks_for = minf(text.length() * SECONDS_PER_LETTER, LONGEST_SPEECH) if expression != &"asleep" else 0.0
	_mouth_left = 0.0


func is_speaking() -> bool:
	return _speaks_for > 0.0


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	if _speaks_for > 0.0:
		_speaks_for -= delta
		_mouth_left -= delta
		if _speaks_for <= 0.0:
			_show(State.OPEN)
		elif _mouth_left <= 0.0:
			_mouth_left = MOUTH_SECONDS * randf_range(0.8, 1.5)
			_show(State.OPEN if _state == State.SPEAK else State.SPEAK)
		return
	_until_blink -= delta
	if _until_blink <= 0.0:
		_until_blink = randf_range(BLINK_EVERY.x, BLINK_EVERY.y) if _state == State.BLINK else BLINK_SECONDS
		_show(State.OPEN if _state == State.BLINK else State.BLINK)


func _show(state: State) -> void:
	_state = state
	_picture.region = Rect2(int(state) * CELL, maxi(_get_expressions().find(expression), 0) * CELL, CELL, CELL)
