class_name TalkPanel
extends WorldPanel
## Somebody speaks, or he looks at something and thinks. One text after the other, and
## sometimes a choice of answers at the end.

## The last text has been read.
signal finished(line: DialogueLine)
## He has chosen one of the answers.
signal answered(line: DialogueLine)

const WIDTH_PC := 400.0
const WIDTH_TOUCH := 520.0

var line: DialogueLine

var _texts: Array[String] = []
var _index := 0
var _has_answered := false
var _heading := ""
## What he has answered.
var _answer: DialogueLine.Choice
var _from := Vector2.ZERO
var _story: Story

@onready var _speaker: Section = %Speaker
@onready var _text: Label = %Text
@onready var _face: SisterFace = %Face
## On the other side of the text.
@onready var _his_face: HeroFace = %HisFace
@onready var _next: Button = %Next
@onready var _choices: VBoxContainer = %Choices


func _ready() -> void:
	super()
	_next.pressed.connect(go_on)
	_panel.gui_input.connect(func(event: InputEvent) -> void:        # the whole panel is the button
		var click := event as InputEventMouseButton
		if click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT and _next.visible:
			_panel.accept_event()
			Sounds.play_interface(&"ui_click")
			go_on())


func bind_story(story: Story) -> void:
	_story = story
	story.told.connect(show_line)


func set_touch(enabled: bool) -> void:
	_touch = enabled
	_face.set_size_factor(2 if enabled else 1)
	_his_face.set_size_factor(2 if enabled else 1)
	_fit_text()
	super(enabled)


## `title` is said above texts in which nobody speaks, as a translation key.
func show_line(new_line: DialogueLine, title: String) -> void:
	line = new_line
	_texts = line.texts.duplicate()
	_index = 0
	_has_answered = line.choices.is_empty()
	_heading = title
	_answer = null
	_from = _player.global_position
	_thing = null
	_open_at(_player)
	_show_text()


## The next text, or the end.
func go_on() -> void:
	if not is_open():
		return
	if _index < _texts.size() - 1:
		_index += 1
		_show_text()
	elif _has_answered:
		var done := line
		close()
		finished.emit(done)


func answer(number: int) -> void:
	var choice := line.choices[number]
	if not can_answer(choice):
		Sounds.play_interface(&"ui_refuse")
		return
	if not choice.costs.is_empty():
		Stores.around(_player).pay(choice.costs)
	_has_answered = true
	answered.emit(line)
	_answer = choice
	_texts = [choice.text] as Array[String] + choice.then
	_index = 0
	_story.run(choice.does)
	if is_open():
		_show_text()


## Whether he has what it takes, and whether it is a way out at all just now.
func can_answer(choice: DialogueLine.Choice) -> bool:
	return Conditions.are_met(choice.when, Facts.of(self)) and (choice.costs.is_empty() or Stores.around(_player).can_pay(choice.costs))


func _process(delta: float) -> void:
	super(delta)
	if is_open() and Iso.distance(_player.global_position, _from) > CLOSE_DISTANCE_M:
		close()


func _show_text() -> void:
	var key := _texts[_index]
	var speaker := DialogueLine.get_speaker(key)
	_speaker.text = tr(speaker if not speaker.is_empty() and not _heading.begins_with("MEMENTO_") or speaker == "SPEAKER_RADIO" else _heading)
	_speaker.visible = not _speaker.text.is_empty()
	_text.text = tr(key)
	_show_face(speaker)
	var is_question := _index == _texts.size() - 1 and not _has_answered
	_next.visible = not is_question
	_next.text = tr("TALK_NEXT" if _index < _texts.size() - 1 else "TALK_END")
	_choices.visible = is_question
	if is_question:
		_show_choices()
	_shrink()


## She is there as long as they talk: also while he speaks, and while he tells her a story.
## And so is he. When he thinks aloud there is only him.
func _show_face(speaker: String) -> void:
	var sister := Sister.find(self)
	_face.visible = sister != null and (speaker == "SPEAKER_HER" or _heading in ["SPEAKER_HER", "TALE_TITLE"])
	_his_face.visible = _face.visible or speaker == "SPEAKER_HIM"
	_fit_text()
	if _his_face.visible:
		_his_face.expression = HeroReport.get_expression(_player)
		if speaker == "SPEAKER_HIM" or speaker.is_empty():
			_his_face.speak(_text.text)
	if not _face.visible:
		return
	if _answer != null:
		if speaker == "SPEAKER_HER":             # she has heard it
			_face.expression = _answer.get_face()
	else:
		_face.expression = line.face if not line.face.is_empty() else SisterReport.get_expression(sister)
	if speaker == "SPEAKER_HER":
		_face.speak(_text.text)


## The panel is as wide with faces as without.
func _fit_text() -> void:
	var width := WIDTH_TOUCH if _touch else WIDTH_PC
	for face: FaceView in [_face, _his_face]:
		if face.visible:
			width -= face.custom_minimum_size.x + 10.0
	_text.custom_minimum_size.x = width


func _show_choices() -> void:
	for button in _choices.get_children():
		_choices.remove_child(button)
		button.queue_free()
	var facts := Facts.of(self)
	for i in line.choices.size():
		if not Conditions.are_met(line.choices[i].when, facts):
			continue
		var button := Button.new()
		button.theme_type_variation = &"ListButton"
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		button.focus_mode = Control.FOCUS_NONE
		button.text = "%d.  %s" % [i + 1, tr(line.choices[i].text)] if not _touch else tr(line.choices[i].text)
		if not line.choices[i].costs.is_empty():
			button.text += "  (%s)" % _write_costs(line.choices[i].costs)
			button.disabled = not can_answer(line.choices[i])
		button.pressed.connect(answer.bind(i))
		button.pressed.connect(Sounds.play_interface.bind(&"ui_click"))
		_choices.add_child(button)


## "2 x Plank, 1 x Nails", and how many there are of what is missing.
func _write_costs(costs: Dictionary[StringName, int]) -> String:
	var stores := Stores.around(_player)
	var parts := PackedStringArray()
	for id in costs:
		var there := stores.count(id)
		parts.append("%s %d/%d" % [tr(ItemDatabase.get_item(id).name_key), there, costs[id]])
	return ", ".join(parts)


## Before the survivor gets it: "E" is the next text as long as somebody speaks.
func _unhandled_input(event: InputEvent) -> void:
	if not is_open() or not event.is_pressed() or event.is_echo():
		return
	if event.is_action_pressed(&"interact"):
		get_viewport().set_input_as_handled()
		go_on()
	elif event is InputEventKey and _choices.visible:
		var number := (event as InputEventKey).keycode - KEY_1
		if number >= 0 and number < line.choices.size():
			get_viewport().set_input_as_handled()
			answer(number)
