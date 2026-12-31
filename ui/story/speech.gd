class_name Speech
extends CanvasLayer
## Things said and thought in passing, as subtitles: always in the same place at the lower edge,
## one voice at a time, never more than two rows. What comes meanwhile waits its turn, but nobody
## says anything that has long been over.

const WIDTH := 430.0
## The hands of the player are there on a phone: the stick on one side, the buttons on the other.
const SIDE_TOUCH := 140.0
const MOST_ROWS := 2
const SECONDS := 1.5
const SECONDS_PER_LETTER := 0.055
## Whoever would have to wait longer than this for his turn says nothing.
const MOST_DELAY := 7.0
## So long he remembers what he wanted to say while something else needs the place.
const PATIENCE := 8.0
const GAP := 3.0
const APPEAR_SECONDS := 0.12


class Line:
	var who: Node2D
	var text: String
	## Longer texts come one part after the other.
	var parts: Array[String] = []
	## What is said in the same breath belongs together: the radio, and what they answer.
	var breath: int


## Functions that tell which part of the screen something else needs just now. See Hud.covers.
var covers: Array[Callable] = []
## Stands at the lower edge as well, for a while.
var hint: Control

var _now: Line
var _waiting: Array[Line] = []
var _part := 0
var _left := 0.0
var _blocked := 0.0
var _from_below := 0.0
var _breath := -1
var _was_heard := false

@onready var _safe: Control = $Safe
@onready var _box: PanelContainer = $Safe/Box
@onready var _name: Label = $Safe/Box/Row/Name
@onready var _text: Label = $Safe/Box/Row/Text


func _ready() -> void:
	_box.hide()
	get_viewport().size_changed.connect(_fit)
	_fit()


## `is_urgent`: nobody finishes a sentence now.
func say(who: Node2D, text: String, is_urgent := false) -> void:
	var breath := Engine.get_process_frames()
	if is_urgent and breath != _breath:
		clear()
	elif _is_said_already(who, text):
		return
	if breath != _breath:
		_breath = breath
		_was_heard = _get_delay() <= MOST_DELAY
	if not _was_heard:
		return
	var line := Line.new()
	line.who = who
	line.text = text
	line.breath = breath
	if not who.tree_exiting.is_connected(_forget):
		who.tree_exiting.connect(_forget.bind(who))
	_waiting.append(line)
	if _now == null:
		_go_on()


## What somebody is saying at the moment, all of it.
func get_text_of(who: Node2D) -> String:
	return _now.text if _now != null and _now.who == who else ""


## The part of it that one reads now.
func get_shown() -> String:
	return _text.text if _box.visible else ""


## Where it stands; nowhere if nobody says anything.
func get_area() -> Rect2:
	return _box.get_global_rect() if _box.visible and is_visible() else Rect2()


func set_touch() -> void:
	_fit()


func clear() -> void:
	_waiting.clear()
	_now = null
	_breath = -1
	_box.hide()


static func get_seconds(part: String) -> float:
	return SECONDS + part.length() * SECONDS_PER_LETTER


func _is_said_already(who: Node2D, text: String) -> bool:
	return get_text_of(who) == text or _waiting.any(func(line: Line) -> bool: return line.who == who and line.text == text)


## Until everything is said that is already waiting.
func _get_delay() -> float:
	if _now == null:
		return 0.0
	var result := _left
	for i in range(_part + 1, _now.parts.size()):
		result += get_seconds(_now.parts[i])
	for line in _waiting:
		result += get_seconds(line.text)
	return result


func _process(delta: float) -> void:
	if _now == null:
		return
	if _is_blocked():
		_box.hide()
		_blocked += delta
		if _blocked > PATIENCE:
			clear()
		return
	_blocked = 0.0
	if not _box.visible:
		_show_part()                 # from the beginning, nobody has read it to the end
	_place()
	_left -= delta
	if _left <= 0.0:
		_part += 1
		if _part < _now.parts.size():
			_show_part()
		else:
			_go_on()


## The next one, if there is one.
func _go_on() -> void:
	_now = _waiting.pop_front() as Line if not _waiting.is_empty() else null
	if _now == null:
		_box.hide()
		return
	_part = 0
	_blocked = 0.0
	_name.text = tr(_get_speaker(_now.who)) + ":"
	_name.modulate = _get_colour(_now.who)
	_now.parts = _divide(_now.text)
	_show_part()


func _show_part() -> void:
	_left = get_seconds(_now.parts[_part])
	var width := _balance(_now.parts[_part])
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if width > 0.0 else TextServer.AUTOWRAP_OFF
	_text.custom_minimum_size.x = width
	_text.size = Vector2(width, 0.0)            # before the words, so that their height is right in this very frame
	_text.text = _now.parts[_part]
	_from_below = 0.0
	if not _box.visible:
		_box.modulate.a = 0.0
		create_tween().tween_property(_box, "modulate:a", 1.0, APPEAR_SECONDS)
	_place()
	_box.visible = not _is_blocked()


## It gives way to the hint at once, and comes down again with the next words only.
func _place() -> void:
	if hint != null and hint.is_visible_in_tree() and hint.modulate.a > 0.0:
		_from_below = maxf(_from_below, _safe.get_global_rect().end.y - hint.get_global_rect().position.y + GAP)
	var size := _box.get_combined_minimum_size()
	_box.size = size
	_box.position = Vector2((_safe.size.x - size.x) * 0.5, _safe.size.y - size.y - _from_below).round()


func _is_blocked() -> bool:
	var place := _box.get_global_rect()
	return covers.any(func(get_cover: Callable) -> bool: return (get_cover.call() as Rect2).intersects(place))


## In parts of two rows at most, if possible from one sentence to the next.
func _divide(text: String) -> Array[String]:
	const ENDS := ".!?…"
	var parts: Array[String] = []
	var rest := text.strip_edges()
	var width := _get_text_width()
	while true:
		var rows := _measure(rest, width)
		if rows.get_line_count() <= MOST_ROWS:
			break
		var most := rows.get_line_range(MOST_ROWS - 1).y
		var cut := most
		for i in range(most - 1, most / 3, -1):
			if rest[i - 1] in ENDS and rest[i] == " ":
				cut = i
				break
		parts.append(rest.left(cut).strip_edges())
		rest = rest.substr(cut).strip_edges()
	parts.append(rest)
	return parts


## The width at which two rows are about equally long, so that no word stands alone. 0 = one row.
func _balance(text: String) -> float:
	const STEP := 8.0
	var width := _get_text_width()
	var number := _measure(text, width).get_line_count()
	if number < 2:
		return 0.0
	while width > STEP * 4.0 and _measure(text, width - STEP).get_line_count() == number:
		width -= STEP
	return width


func _measure(text: String, width: float) -> TextParagraph:
	var paragraph := TextParagraph.new()
	paragraph.width = width
	paragraph.break_flags = TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE
	paragraph.add_string(text, _text.get_theme_font(&"font"), _text.get_theme_font_size(&"font_size"))
	return paragraph


## What is left for the words beside the name.
func _get_text_width() -> float:
	var width := minf(WIDTH, _safe.size.x - SIDE_TOUCH * 2.0) if UiStyle.is_touch else WIDTH
	var row := _name.get_parent() as HBoxContainer
	return floorf(width - _box.get_theme_stylebox(&"panel").get_minimum_size().x - _name.get_minimum_size().x - row.get_theme_constant(&"separation"))


func _get_speaker(who: Node2D) -> String:
	return "SPEAKER_HIM" if who is Player else "SPEAKER_HER" if who is Sister else "SPEAKER_RADIO"


func _get_colour(who: Node2D) -> Color:
	return UiStyle.HIS_VOICE if who is Player else UiStyle.HER_VOICE if who is Sister else UiStyle.DIM


## Whoever is gone, like the radio of a floor that he has left, says no more, and nobody answers.
func _forget(who: Node2D) -> void:
	var breaths := _waiting.filter(func(line: Line) -> bool: return line.who == who).map(func(line: Line) -> int: return line.breath)
	var is_over := _now != null and _now.who == who
	if is_over:
		breaths.append(_now.breath)
	_waiting = _waiting.filter(func(line: Line) -> bool: return line.who != who and line.breath not in breaths)
	if is_over:
		_go_on()


func _fit() -> void:
	ScreenArea.apply(_safe)
	if _now != null:
		_now.parts = _divide(_now.text)
		_part = mini(_part, _now.parts.size() - 1)
		_show_part()
