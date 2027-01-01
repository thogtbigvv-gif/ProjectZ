class_name Notices
extends CanvasLayer
## Short messages, above every other layer, and the progress of whatever the player is
## doing with their hands (while the inventory is open, that shows it instead).

const SHOW_SECONDS := 3.2
const MOST_TOASTS := 3
## While somebody speaks as well. What lasts is on the HUD anyway.
const MOST_BESIDE_WORDS := 2
## Distance from the lower edge, where the hands and the controls are, and what is said.
const FROM_BELOW := -46.0
const GAP := 3.0
const LOOK_SECONDS := 0.3
## Longer texts are broken into lines.
const TOAST_WIDTH := 300.0
const TOAST_WIDTH_TOUCH := 380.0
const RAISED_WIDTH := 0.9
## A full bag leaves so little room that the message above it stands closer to the edge.
const RAISED := 5.0

var show_progress := true
## What may need the place where messages usually stand.
var panels: Array[WorldPanel] = []
## Where the subtitles are, see Speech.get_area(). Messages stand above them.
var subtitles: Callable
## What the keys do, at the lower edge. Messages stand above that as well.
var hint: Control

var _player: Player
var _satiety_level := 2
var _hydration_level := 2
var _rest_stage := RestComponent.Stage.RESTED
var _was_limping := false
var _is_raised := false
var _is_at_top := false
var _threat := Shelter.Threat.NONE
var _look_left := 0.0
var _cold_stage := BodyTemperatureComponent.Stage.WARM

@onready var _safe: Control = $Safe
@onready var _stack: Control = $Safe/Stack
@onready var _toasts: Control = %Toasts
@onready var _progress: PanelContainer = %Progress
@onready var _progress_label: Label = %Progress/Box/Label
@onready var _progress_bar: StatBar = %Progress/Box/Bar


func _ready() -> void:
	_progress.hide()
	get_viewport().size_changed.connect(_fit)
	_fit()


func bind(player: Player) -> void:
	_player = player
	_progress.hide()
	player.item_use.started.connect(func(stack: ItemStack) -> void: _begin(stack.item.name_key))
	player.task.started.connect(_begin)
	player.noticed.connect(func(key: String) -> void: show_toast(tr(key)))
	_satiety_level = _level(player.needs.satiety)
	_hydration_level = _level(player.needs.hydration)
	player.needs.changed.connect(_on_needs_changed)
	_cold_stage = player.body_temperature.stage
	player.body_temperature.stage_changed.connect(_on_cold_stage_changed)
	_rest_stage = player.rest.stage
	player.rest.stage_changed.connect(_on_rest_stage_changed)
	player.sleep.ended.connect(func(reason: String) -> void:
		if not reason.is_empty():
			show_toast(tr(reason)))
	_was_limping = player.is_limping()
	player.health.changed.connect(func(_current: float, _maximum: float) -> void: _on_health_changed())


## The newest is at the bottom. What is already there is not said twice.
func show_toast(text: String, level := Condition.Level.FINE) -> void:
	for toast: Control in _toasts.get_children():
		if toast.get_meta(&"text") == text:
			_toasts.remove_child(toast)
			toast.queue_free()
	_find_place()
	_keep((1 if _is_at_top else MOST_BESIDE_WORDS if _get_subtitles().has_area() else MOST_TOASTS) - 1)
	var toast := _make_toast(text, level)
	_toasts.add_child(toast)
	var tween := toast.create_tween()
	tween.tween_interval(SHOW_SECONDS)
	tween.tween_property(toast, "modulate:a", 0.0, 0.4)
	tween.tween_callback(toast.queue_free)


## The newest message, if it is still on show.
func get_toast() -> String:
	return _toasts.get_child(-1).get_meta(&"text") if _toasts.get_child_count() > 0 else ""


## While the bag fills the screen, messages use the strip above it, one at a time.
## Danger is then told as well, because the HUD is covered.
func set_raised(is_raised: bool) -> void:
	_is_raised = is_raised
	if is_raised:
		clear()                              # the bag itself says how things stand
	_find_place()
	_threat = Shelter.Threat.HUNTED if is_raised else Shelter.Threat.NONE     # what one saw before is no news
	_look_left = LOOK_SECONDS


func clear() -> void:
	_keep(0)


## Where messages stand; nowhere if there are none.
func get_area() -> Rect2:
	return _toasts.get_global_rect() if _toasts.get_child_count() > 0 else Rect2()


## Only the newest `number` of them.
func _keep(number: int) -> void:
	while _toasts.get_child_count() > number:
		var oldest := _toasts.get_child(0)
		_toasts.remove_child(oldest)
		oldest.queue_free()


## Usually near the hands. While something else needs that place, at the top, one at a time:
## a message must never lie over a button.
func _find_place() -> void:
	var usual := Rect2(_safe.global_position + Vector2(_safe.size.x / 2.0, _safe.size.y + FROM_BELOW), Vector2.ZERO).grow_individual(TOAST_WIDTH / 2.0, 24.0, TOAST_WIDTH / 2.0, 0.0)
	var is_at_top := _is_raised or panels.any(func(panel: WorldPanel) -> bool: return panel.get_area().intersects(usual))
	if is_at_top == _is_at_top:
		if not is_at_top:
			_stack.offset_top = _get_from_below()
			_stack.offset_bottom = _stack.offset_top
		return
	_is_at_top = is_at_top
	if is_at_top:
		_keep(1)
	_stack.anchor_top = 0.0 if is_at_top else 1.0
	_stack.anchor_bottom = _stack.anchor_top
	_stack.offset_top = (-RAISED if _is_raised else 0.0) if is_at_top else _get_from_below()
	_stack.offset_bottom = _stack.offset_top
	_stack.grow_vertical = Control.GROW_DIRECTION_END if is_at_top else Control.GROW_DIRECTION_BEGIN


func _get_subtitles() -> Rect2:
	return subtitles.call() as Rect2 if subtitles.is_valid() else Rect2()


func _get_from_below() -> float:
	var from_below := FROM_BELOW
	for below: Rect2 in [_get_subtitles(), _get_hint()]:
		if below.has_area():
			from_below = minf(from_below, below.position.y - GAP - _safe.get_global_rect().end.y)
	return from_below


func _get_hint() -> Rect2:
	return hint.get_global_rect() if hint != null and hint.is_visible_in_tree() and hint.modulate.a > 0.0 else Rect2()


func _make_toast(text: String, level: Condition.Level) -> Control:
	var toast := PanelContainer.new()
	toast.add_theme_stylebox_override(&"panel", UiStyle.get_message_box(level))
	toast.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	toast.set_meta(&"text", text)
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.modulate = UiStyle.color_of(level)
	var width := TOAST_WIDTH_TOUCH if UiStyle.is_touch else TOAST_WIDTH
	if _is_raised:
		width = maxf(width, _safe.size.x * RAISED_WIDTH)     # there is room for one line only
	var font := _safe.get_theme_font(&"font", &"Label")
	if font.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, UiStyle.get_text_size()).x > width:
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.custom_minimum_size.x = width
	toast.add_child(label)
	return toast


func _begin(name_key: String) -> void:
	_progress_label.text = tr(name_key)
	_progress_bar.reset(0.0)


## Speaks up once each time food or water gets low or runs out.
func _on_needs_changed(satiety: float, hydration: float) -> void:
	var old := Vector2i(_satiety_level, _hydration_level)
	_satiety_level = _level(satiety)
	_hydration_level = _level(hydration)
	if _satiety_level < old.x:
		_warn("STARVING" if _satiety_level == 0 else "HUNGRY", _satiety_level == 0)
	if _hydration_level < old.y:
		_warn("PARCHED" if _hydration_level == 0 else "THIRSTY", _hydration_level == 0)


## Only on the way down; feeling better needs no words. Says what the warmth is lost to.
func _on_cold_stage_changed(stage: BodyTemperatureComponent.Stage) -> void:
	if stage > _cold_stage:
		var text := tr("NOTICE_" + BodyTemperatureComponent.Stage.find_key(stage))
		if _player.body_temperature.deficit > 0.0 and not _is_raised:
			text += "\n" + Condition.get_warmth_line(_player).text
		show_toast(text, Condition.of_warmth(_player))
	_cold_stage = stage


func _on_rest_stage_changed(stage: RestComponent.Stage) -> void:
	if stage > _rest_stage:
		_warn(RestComponent.Stage.find_key(stage), stage == RestComponent.Stage.WORN_OUT)
	_rest_stage = stage


func _on_health_changed() -> void:
	if _player.is_limping() and not _was_limping and _player.is_alive():
		_warn("LIMPING", true)
	_was_limping = _player.is_limping()


func _warn(what: String, is_serious: bool) -> void:
	show_toast(tr("NOTICE_" + what), Condition.Level.DANGER if is_serious else Condition.Level.WARN)


## 0 = empty, 1 = low, 2 = fine.
func _level(value: float) -> int:
	return 0 if value <= 0.0 else 1 if value < _player.needs.weak_below else 2


func _look_for_danger(delta: float) -> void:
	_look_left -= delta
	if _look_left > 0.0:
		return
	_look_left = LOOK_SECONDS
	var threat := Condition.get_threat(_player)
	if threat == Shelter.Threat.HUNTED and _threat != threat:
		show_toast(tr("NOTICE_HUNTED"), Condition.Level.DANGER)
	_threat = threat


func _process(delta: float) -> void:
	_find_place()
	if _is_raised and is_instance_valid(_player):
		_look_for_danger(delta)
	_progress.visible = show_progress and not get_tree().paused and is_instance_valid(_player) and _player.get_work_progress() >= 0.0
	if _progress.visible:
		_progress_bar.reset(_player.get_work_progress())


func _fit() -> void:
	ScreenArea.apply(_safe)
