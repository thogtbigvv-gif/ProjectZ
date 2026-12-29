class_name Speech
extends CanvasLayer
## Things said in passing, above the head of whoever says them. One at a time for everybody;
## what comes meanwhile waits its turn, but not for long.

const WIDTH_PC := 150.0
const WIDTH_TOUCH := 250.0
const SECONDS := 1.8
const SECONDS_PER_LETTER := 0.055
const ABOVE_M := 1.45
const ABOVE_GROWN_UP_M := 1.95
const MOST_WAITING := 2
## Beyond this nobody hears a child talk.
const HEARD_M := 14.0

## Something else that hangs in the world. What is said is written above it.
var prompt: Control
## Never above these: parts of the HUD.
var keep_free: Array[Control] = []

var _bubbles: Dictionary[Node2D, PanelContainer] = {}
var _waiting: Dictionary[Node2D, Array] = {}
var _left: Dictionary[Node2D, float] = {}
## Whom somebody lets finish -> [[who, text], ...]
var _answers: Dictionary[Node2D, Array] = {}

@onready var _safe: Control = $Safe


func _ready() -> void:
	get_viewport().size_changed.connect(_fit)
	_fit()


## An answer to what `after` is saying, if anything, comes when that is over.
func say(who: Node2D, text: String, after: Node2D = null) -> void:
	if after != null and _bubbles.has(after):
		(_answers.get_or_add(after, []) as Array).append([who, text])
		return
	if _bubbles.has(who):
		var waiting := _waiting.get_or_add(who, []) as Array
		if waiting.size() < MOST_WAITING and text not in waiting and _get_text(who) != text:
			waiting.append(text)
		return
	var bubble := PanelContainer.new()
	bubble.theme_type_variation = &"Strip"
	bubble.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var width := WIDTH_TOUCH if UiStyle.is_touch else WIDTH_PC
	var font := _safe.get_theme_font(&"font", &"Label")
	if font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, UiStyle.get_text_size()).x > width:
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.custom_minimum_size.x = width
	bubble.add_child(label)
	_safe.add_child(bubble)
	if not who.tree_exiting.is_connected(_forget):
		who.tree_exiting.connect(_forget.bind(who))
	_bubbles[who] = bubble
	_left[who] = SECONDS + text.length() * SECONDS_PER_LETTER
	_place(who)


## What somebody is saying at the moment.
func _get_text(who: Node2D) -> String:
	return (_bubbles[who].get_child(0) as Label).text if _bubbles.has(who) else ""


func get_text_of(who: Node2D) -> String:
	return _get_text(who)


func clear() -> void:
	for bubble: PanelContainer in _bubbles.values():
		bubble.queue_free()
	_bubbles.clear()
	_waiting.clear()
	_left.clear()
	_answers.clear()


func _process(delta: float) -> void:
	for who: Node2D in _bubbles.keys():
		_left[who] -= delta
		if _left[who] <= 0.0:
			_bubbles[who].queue_free()
			_bubbles.erase(who)
			var waiting := _waiting.get(who, []) as Array
			if not waiting.is_empty():
				say(who, waiting.pop_front())
			else:
				_answer(who)
		else:
			_place(who)


func _answer(whom: Node2D) -> void:
	var answers := _answers.get(whom, []) as Array
	_answers.erase(whom)
	for answer: Array in answers:
		if is_instance_valid(answer[0]):
			say(answer[0], answer[1])


## Whoever is gone, like the radio of a floor that he has left, says no more.
func _forget(who: Node2D) -> void:
	if _bubbles.has(who):
		_bubbles[who].queue_free()
	_bubbles.erase(who)
	_waiting.erase(who)
	_left.erase(who)
	_answers.erase(who)


func _place(who: Node2D) -> void:
	var bubble := _bubbles[who]
	var at := who.get_global_transform_with_canvas().origin
	var scale_px := who.get_global_transform_with_canvas().get_scale().y
	at.y -= (ABOVE_GROWN_UP_M if who is Player else ABOVE_M) * Iso.PX_PER_M_UP * scale_px
	var size := bubble.get_combined_minimum_size()
	bubble.size = size
	bubble.visible = _safe.get_global_rect().has_point(at)       # from somewhere else nobody hears it
	var corner := at - _safe.global_position - Vector2(size.x * 0.5, size.y)
	if prompt != null and prompt.is_visible_in_tree():
		var other := prompt.get_global_rect()
		if other.grow(2.0).intersects(Rect2(corner + _safe.global_position, size)):
			corner.y = other.position.y - _safe.global_position.y - size.y - 2.0
	bubble.position = corner.clamp(Vector2.ZERO, (_safe.size - size).max(Vector2.ZERO)).round()
	var place := Rect2(bubble.position + _safe.global_position, size)
	if keep_free.any(func(other: Control) -> bool: return other.is_visible_in_tree() and other.get_global_rect().intersects(place)):
		bubble.hide()


func _fit() -> void:
	ScreenArea.apply(_safe)
