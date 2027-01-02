class_name RestPanel
extends WorldPanel
## Asks what to do in a bed or on a bench, says what speaks against it, and darkens the
## picture while time flies. Any key, click or tap ends that.

const FADE_SECONDS := 0.5
const DARK_ASLEEP := 0.88
const DARK_WAITING := 0.35
const DARK_READING := 0.22
## Risk per hour from which the neighbourhood counts as restless, and as crowded.
const SOME_RISK := 0.03
const HIGH_RISK := 0.1
## While nobody can go out there is not always something to do. Whatever happens ends it.
const LONG_MINUTES := 240.0

var _spot: RestSpot
var _tween: Tween

@onready var _text: ConditionReport = $Safe/Panel/Box/Text
@onready var _sleep: Button = $Safe/Panel/Box/Sleep
## A book lies in reach: goes on reading it.
@onready var _read: Button = $Safe/Panel/Box/Read
@onready var _wait_hour: Button = $Safe/Panel/Box/WaitHour
@onready var _wait_long: Button = $Safe/Panel/Box/WaitLong
@onready var _wait_morning: Button = $Safe/Panel/Box/WaitMorning
@onready var _hint: Label = $Safe/Hint
@onready var _dark: ColorRect = $Dark/Colour


func _ready() -> void:
	super()
	_hint.hide()
	_dark.modulate.a = 0.0
	_sleep.pressed.connect(func() -> void: _player.sleep.fall_asleep(_spot))
	_read.pressed.connect(func() -> void: _player.sleep.read(_player.sleep.find_book(), _spot))
	_wait_hour.pressed.connect(func() -> void: _player.sleep.wait(_spot, 60.0))
	_wait_long.pressed.connect(func() -> void: _player.sleep.wait(_spot, LONG_MINUTES))
	_wait_morning.pressed.connect(func() -> void: _player.sleep.wait(_spot, _player.sleep.get_minutes_until_morning()))


func bind(player: Player) -> void:
	super(player)
	_on_ended("")
	player.rest_requested.connect(open)
	player.sleep.started.connect(_on_started)
	player.sleep.ended.connect(_on_ended)


func set_touch(enabled: bool) -> void:
	_text.custom_minimum_size.x = 330.0 if enabled else 220.0
	# On a phone it is almost as high as the screen: at the lower edge it leaves the clock free.
	_panel.anchor_top = 1.0 if enabled else 0.53
	_panel.anchor_bottom = _panel.anchor_top
	_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN if enabled else Control.GROW_DIRECTION_BOTH
	super(enabled)


## The same place a second time closes it.
func open(spot: RestSpot) -> void:
	_spot = spot
	_open_at(spot)


func _process(delta: float) -> void:
	super(delta)
	if is_open() and not _spot.enabled:      # somebody smashed the bed
		close()
	if _hint.visible and is_instance_valid(_player) and _player.sleep.mode == SleepComponent.Mode.READ:
		_hint.text = _get_reading_hint()


## Before the pause menu and the hands get to see it.
func _input(event: InputEvent) -> void:
	if not is_instance_valid(_player) or not _player.sleep.is_active() or not event.is_pressed() or event.is_echo():
		return
	if event is InputEventKey or event is InputEventMouseButton or event is InputEventScreenTouch or event is InputEventJoypadButton:
		get_viewport().set_input_as_handled()
		_player.sleep.wake()


func _refresh() -> void:
	var sleep := _player.sleep
	var shelter := Shelter.around(_player)
	_player.body_temperature.feel()
	_head.title = tr(_spot.name_key)
	var hours := sleep.get_hours(_spot)
	var problem := sleep.get_problem(shelter)
	var sleep_problem := sleep.get_sleep_problem(shelter) if _spot.quality > 0.0 else problem
	var lines: Array[Condition.Line] = [Condition.Line.new(tr("REST_STATE_" + RestComponent.Stage.find_key(_player.rest.stage)), Condition.of_rest(_player))]
	if not sleep_problem.is_empty():
		lines.append(Condition.Line.new(tr(sleep_problem), Condition.Level.DANGER if not problem.is_empty() else Condition.Level.WARN))
	if problem.is_empty():
		lines.append(_get_risk_line(shelter.get_risk()))
		for warning in sleep.get_warnings(_spot, shelter, hours if sleep_problem.is_empty() and _spot.quality > 0.0 else 1.0):
			lines.append(Condition.Line.new(tr(warning), Condition.Level.WARN))
		var fire := Condition.get_fire_line(_player)
		if fire != null:
			lines.append(fire)
	_text.show_lines(lines)
	_sleep.visible = _spot.quality > 0.0
	_sleep.disabled = not sleep_problem.is_empty()
	_sleep.text = tr("REST_SLEEP") % [maxi(roundi(hours), 1), _get_time_after(hours * 60.0)] if sleep_problem.is_empty() else tr("REST_SLEEP_NOT")
	var book := sleep.find_book()
	_read.visible = problem.is_empty() and book != null
	if _read.visible:
		var reading_problem := sleep.get_reading_problem(book)
		_read.disabled = not reading_problem.is_empty()
		_read.text = tr(reading_problem) if _read.disabled else tr("REST_READ") % [tr(book.name_key), _player.deeds.get_chapters(book) + 1, _get_time_after(sleep.get_minutes_to_read(book))]
	_wait_hour.visible = problem.is_empty()
	_wait_hour.text = tr("REST_WAIT_HOUR") % _get_time_after(60.0)
	var season := Season.find(self)
	_wait_long.visible = problem.is_empty() and season != null and season.is_shut_in() and not sleep.is_night()
	_wait_long.text = tr("REST_WAIT_LONG") % _get_time_after(LONG_MINUTES)
	_wait_morning.visible = problem.is_empty() and sleep.is_night()
	_wait_morning.text = tr("REST_WAIT_MORNING") % _get_time_after(sleep.get_minutes_until_morning())
	_shrink()


func _get_risk_line(risk: float) -> Condition.Line:
	if risk >= HIGH_RISK:
		return Condition.Line.new(tr("REST_RISK_HIGH"), Condition.Level.DANGER)
	if risk >= SOME_RISK:
		return Condition.Line.new(tr("REST_RISK_SOME"), Condition.Level.WARN)
	return Condition.Line.new(tr("REST_RISK_LOW"))


## The time of day in so many game minutes, to the next ten.
func _get_time_after(minutes: float) -> String:
	return GameClock.find(self).write_after(minutes)


func _on_started(is_asleep: bool) -> void:
	close()
	var is_reading := _player.sleep.mode == SleepComponent.Mode.READ
	_hint.text = _get_reading_hint() if is_reading else tr("REST_WAKE_TOUCH" if _touch else "REST_WAKE_KEYS")
	_hint.show()
	_fade_to(DARK_ASLEEP if is_asleep else DARK_READING if is_reading else DARK_WAITING)


## What he reads, how far he is, and how he stops.
func _get_reading_hint() -> String:
	var book := _player.sleep.book
	var lesson := book.find(LessonProperties) as LessonProperties
	var share := 1.0 - _player.deeds.get_minutes_left(book) / lesson.chapter_minutes
	var title := LessonProperties.get_title(book, mini(_player.deeds.get_chapters(book) + 1, lesson.chapters))
	return "%s: %s   %d %%\n%s" % [tr(book.name_key), title, floori(share * 100.0), tr("REST_WAKE_TOUCH" if _touch else "REST_WAKE_KEYS")]


func _on_ended(_reason: String) -> void:
	_hint.hide()
	_fade_to(0.0)


func _fade_to(alpha: float) -> void:
	if _tween != null:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(_dark, "modulate:a", alpha, FADE_SECONDS)
