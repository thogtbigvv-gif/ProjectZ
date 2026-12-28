class_name InteractionPrompt
extends PanelContainer
## Hangs above whatever would be used now, and says what would happen.

const GAP := 5.0

## Set while nothing can be used: asleep, or with a panel open.
var is_held_back := false
## Set while somebody is at the survivor's throat. A way out is still worth a word then, but
## a sign over a corpse would only hide the fight.
var is_fighting := false

var _target: Interactable
var _shows_key := true

@onready var _key: Control = $Row/Key
@onready var _action: Label = $Row/Action
@onready var _subject: Label = $Row/Subject


func set_target(target: Interactable) -> void:
	_target = target
	refresh()


func set_touch(enabled: bool) -> void:
	($Row/Key/Label as Label).text = InputNames.of(&"interact")
	_shows_key = not enabled


## What it says changes while it is on show: doors open, fires burn down.
func refresh() -> void:
	visible = is_instance_valid(_target) and not is_held_back and not (is_fighting and _target is LootContainer)
	if not visible:
		return
	_action.text = _target.get_action()
	_subject.text = _target.get_subject()
	_action.visible = not _action.text.is_empty()
	_subject.visible = not _subject.text.is_empty()
	_key.visible = _action.visible and _shows_key
	_subject.modulate = UiStyle.FAINT if _target.is_spent() else UiStyle.DIM
	reset_size()
	_place()


func _place() -> void:
	var area := get_parent_control()
	var at := area.get_global_transform_with_canvas().affine_inverse() * (_target.get_canvas_transform() * _target.get_label_point())
	position = Vector2(at.x - size.x * 0.5, at.y - size.y - GAP).clamp(Vector2.ZERO, area.size - size).round()


func _draw() -> void:
	UiStyle.draw_arrow(self, Vector2(roundf(size.x * 0.5) - 2.0, size.y), 1.0, Color("0d0e14b8"), true)
