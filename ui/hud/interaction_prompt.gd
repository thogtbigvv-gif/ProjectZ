class_name InteractionPrompt
extends PanelContainer
## Hangs above whatever would be used now, and says what would happen. What is meant is a little
## brighter than the rest; what cannot be used now is pale, and says why.

const GAP := 5.0
const APPEAR_SECONDS := 0.12
const REFUSE_SECONDS := 0.35
const PALE_KEY := 0.35

## Set while nothing can be used: asleep, or with a panel open.
var is_held_back := false
## Set while somebody is at the survivor's throat. A way out is still worth a word then, but
## a sign over a corpse would only hide the fight.
var is_fighting := false

var _target: Interactable
var _shown: Interactable
var _interaction: PlayerInteraction
var _shows_key := true
var _appear: Tween
var _refused_left := 0.0

@onready var _key: Control = $Row/Key
@onready var _action: Label = $Row/Action
@onready var _subject: Label = $Row/Subject


func bind(interaction: PlayerInteraction) -> void:
	_interaction = interaction
	interaction.refused.connect(func(_what: Interactable) -> void: _refused_left = REFUSE_SECONDS)
	set_target(null)


func set_target(target: Interactable) -> void:
	_target = target
	refresh()


func set_touch(enabled: bool) -> void:
	($Row/Key/Label as Label).text = InputNames.of(&"interact")
	_shows_key = not enabled


## What it says changes while it is on show: doors open, fires burn down.
func refresh() -> void:
	var target := _get_target()
	visible = target != null and not is_held_back and not (is_fighting and target is LootContainer)
	_show_up(target if visible else null)
	if not visible:
		return
	var can_stop := _interaction != null and is_instance_valid(_interaction) and _interaction.can_stop()
	var is_possible := can_stop or target.is_possible()
	_action.text = tr("ACTION_STOP") if can_stop else target.get_action()
	_subject.text = target.get_subject()
	_action.visible = not _action.text.is_empty()
	_subject.visible = not _subject.text.is_empty()
	_key.visible = _action.visible and _shows_key
	_key.modulate.a = 1.0 if is_possible else PALE_KEY
	var is_refused := _refused_left > 0.0
	_action.modulate = UiStyle.WARN if is_refused else Color.WHITE if is_possible else UiStyle.DIM
	_subject.modulate = UiStyle.WARN if is_refused else UiStyle.FAINT if target.is_spent() else UiStyle.DIM
	reset_size()
	_place(target)


func _process(delta: float) -> void:
	_refused_left -= delta


## What he is busy with goes before what he could turn to.
func _get_target() -> Interactable:
	if _interaction != null and is_instance_valid(_interaction) and is_instance_valid(_interaction.target):
		return _interaction.target
	return _target if is_instance_valid(_target) else null


func _show_up(target: Interactable) -> void:
	if target == _shown:
		return
	if is_instance_valid(_shown):
		_shown.set_highlighted(false)
	_shown = target
	if target == null:
		return
	target.set_highlighted(true)
	if _appear != null:
		_appear.kill()
	modulate.a = 0.0
	_appear = create_tween()
	_appear.tween_property(self, "modulate:a", 1.0, APPEAR_SECONDS)


func _place(target: Interactable) -> void:
	var area := get_parent_control()
	var at := area.get_global_transform_with_canvas().affine_inverse() * (target.get_canvas_transform() * target.get_label_point())
	position = Vector2(at.x - size.x * 0.5, at.y - size.y - GAP).clamp(Vector2.ZERO, area.size - size).round()


func _draw() -> void:
	UiStyle.draw_arrow(self, Vector2(roundf(size.x * 0.5) - 2.0, size.y), 1.0, Color("0d0e14b8"), true)
