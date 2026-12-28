class_name Notices
extends CanvasLayer
## Short messages, above every other layer, and the progress of whatever the player is
## doing with their hands (while the inventory is open, that shows it instead).

const SHOW_SECONDS := 2.4

var show_progress := true

var _player: Player
var _tween: Tween
var _satiety_level := 2
var _hydration_level := 2
var _rest_stage := RestComponent.Stage.RESTED
var _was_limping := false
var _cold_stage := BodyTemperatureComponent.Stage.WARM

@onready var _safe: Control = $Safe
@onready var _toast: PanelContainer = $Safe/Toast
@onready var _toast_label: Label = $Safe/Toast/Label
@onready var _progress: PanelContainer = $Safe/Progress
@onready var _progress_label: Label = $Safe/Progress/Box/Label
@onready var _progress_bar: StatBar = $Safe/Progress/Box/Bar


func _ready() -> void:
	_toast.hide()
	_progress.hide()
	get_viewport().size_changed.connect(_fit)
	_fit()


func bind(player: Player) -> void:
	_player = player
	_progress.hide()
	player.item_use.started.connect(func(stack: ItemStack) -> void:
		_progress_label.text = tr(stack.item.name_key)
		_progress_bar.reset(0.0))
	player.task.started.connect(func(name_key: String) -> void:
		_progress_label.text = tr(name_key)
		_progress_bar.reset(0.0))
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


func set_touch(enabled: bool) -> void:
	for label: Label in [_toast_label, _progress_label]:
		label.add_theme_font_size_override(&"font_size", 16 if enabled else 8)


func show_toast(text: String) -> void:
	_toast_label.text = text
	_toast.reset_size()
	_toast.modulate.a = 1.0
	_toast.show()
	if _tween != null:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_interval(SHOW_SECONDS)
	_tween.tween_property(_toast, "modulate:a", 0.0, 0.4)
	_tween.tween_callback(_toast.hide)


func get_toast() -> String:
	return _toast_label.text if _toast.visible else ""


## Speaks up once each time food or water gets low or runs out.
func _on_needs_changed(satiety: float, hydration: float) -> void:
	var old := Vector2i(_satiety_level, _hydration_level)
	_satiety_level = _level(satiety)
	_hydration_level = _level(hydration)
	if _hydration_level < old.y:
		show_toast(tr("NOTICE_PARCHED" if _hydration_level == 0 else "NOTICE_THIRSTY"))
	elif _satiety_level < old.x:
		show_toast(tr("NOTICE_STARVING" if _satiety_level == 0 else "NOTICE_HUNGRY"))


## Only on the way down; feeling better needs no words.
func _on_cold_stage_changed(stage: BodyTemperatureComponent.Stage) -> void:
	if stage > _cold_stage:
		show_toast(tr("NOTICE_" + BodyTemperatureComponent.Stage.find_key(stage)))
	_cold_stage = stage


func _on_rest_stage_changed(stage: RestComponent.Stage) -> void:
	if stage > _rest_stage:
		show_toast(tr("NOTICE_" + RestComponent.Stage.find_key(stage)))
	_rest_stage = stage


func _on_health_changed() -> void:
	if _player.is_limping() and not _was_limping and _player.is_alive():
		show_toast(tr("NOTICE_LIMPING"))
	_was_limping = _player.is_limping()


## 0 = empty, 1 = low, 2 = fine.
func _level(value: float) -> int:
	return 0 if value <= 0.0 else 1 if value < _player.needs.weak_below else 2


func _process(_delta: float) -> void:
	_progress.visible = show_progress and is_instance_valid(_player) and _player.get_work_progress() >= 0.0
	if _progress.visible:
		_progress_bar.reset(_player.get_work_progress())


func _fit() -> void:
	ScreenArea.apply(_safe)
