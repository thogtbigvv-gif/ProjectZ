class_name Interactable
extends Area2D
## Marks something the player can use. The owner reacts to `interacted`; the
## player never needs to know what kind of object it is.
##
## interact() is the moment the hand is there. What leads up to it, turning, the last step and
## the reaching out, is up to PlayerInteraction; how to go about it is asked for here.

signal interacted(by: Node2D)

## Translation key shown in the prompt, e.g. "ACTION_OPEN_DOOR".
## What ends it, if it goes on for a while.
@export var stop_key := "ACTION_STOP"
@export var prompt_key := "ACTION_USE"
@export var enabled := true
## How tall it is on the screen, unless it is part of a Prop, which knows that itself.
@export var label_height := 18.0
@export_group("Hands")
## What the body does: a movement or a posture, see PlayerInteraction. Empty for things that
## need no hand, such as a person one talks to.
@export var gesture: StringName = &"push"
## From the feet to what is touched. Nobody takes a step who is this near already.
@export var arm_m := 0.72
## Counts as being so much further away, so that something else in the same place comes first.
@export var reluctance := 0.0

var _glow: Tween


func _init() -> void:
	collision_layer = CollisionLayers.INTERACTABLE
	collision_mask = 0
	monitoring = false


## What using it does right now, translated. Empty if it does nothing.
func get_action() -> String:
	return tr(prompt_key)


## What it is, and what there is to know about it.
func get_subject() -> String:
	return ""


## Both in one line.
func get_prompt() -> String:
	return "  ".join(PackedStringArray([get_action(), get_subject()])).strip_edges()


## True if it is not worth another look.
func is_spent() -> bool:
	return false


## Whether anything can be done with it now. If not, `get_subject()` tells what is missing.
func is_possible() -> bool:
	return not get_action().is_empty()


## Said, as a translation key, if somebody tries although there is nothing to be done.
func get_refusal() -> String:
	return ""


## Where a label above it belongs, in global coordinates.
func get_label_point() -> Vector2:
	var prop := get_parent() as Prop
	if prop != null and prop.cover_rect.has_area():
		return prop.to_global(Vector2(prop.cover_rect.get_center().x, prop.cover_rect.position.y))
	return global_position - Vector2(0, label_height)


func interact(by: Node2D) -> void:
	if enabled:
		interacted.emit(by)


# --- how one goes about it --------------------------------------------------------------------

## Whether somebody at `from` who looks in the ground direction `look` is offered it at all.
func is_offered(_from: Vector2, _look: Vector2) -> bool:
	return true


func get_reluctance() -> float:
	return reluctance


## What has to be in sight for somebody at `from`.
func get_view_point(_from: Vector2) -> Vector2:
	return global_position


## What the hand goes to.
func get_handle(_from: Vector2) -> Vector2:
	return global_position


## Where the eyes go meanwhile.
func get_look_point(from: Vector2) -> Vector2:
	var prop := get_parent() as Prop
	return prop.global_position if prop != null else get_handle(from)


func get_gesture(_from: Vector2) -> StringName:
	return gesture


## No step needed.
func is_within_arm(from: Vector2) -> bool:
	return Iso.distance(from, get_handle(from)) <= arm_m


## A good place to use it from, if where one is now is not. Something may be standing there.
func get_stand(from: Vector2) -> Vector2:
	var handle := get_handle(from)
	return handle + Iso.to_screen(Iso.direction(handle, from) * arm_m * 0.75)


## The hand is there. What takes a while begins now, the rest happens in the same moment.
func begin(_by: Node2D) -> void:
	pass


## Seconds of work with both hands before anything comes of it. See TaskComponent.
func get_work_seconds() -> float:
	return 0.0


## Which of his skills makes it quicker, see SkillsComponent.EFFECTS.
func get_work_effect() -> StringName:
	return &"work_time"


func get_work_key() -> String:
	return ""


func get_work_sound() -> StringName:
	return &""


## True as long as somebody who has begun with it is not done yet.
func holds(_by: Node2D) -> bool:
	return false


## They have turned to something else.
func let_go(_by: Node2D) -> void:
	pass


# --- being the one that is meant ------------------------------------------------------------------

## A little brighter than the rest, so that one sees what the prompt is about.
func set_highlighted(is_on: bool) -> void:
	const BRIGHT := {"modulate:r": 1.28, "modulate:g": 1.26, "modulate:b": 1.18}      # how solid it looks is up to Prop
	const SECONDS := 0.12
	if _glow != null:
		_glow.kill()
	var pictures := get_pictures()
	if pictures.is_empty() or not is_inside_tree():
		return
	_glow = create_tween().set_parallel()
	for picture in pictures:
		for channel: String in BRIGHT:
			_glow.tween_property(picture, channel, BRIGHT[channel] if is_on else 1.0, SECONDS)


## Everything that shows it.
func get_pictures() -> Array[CanvasItem]:
	var pictures: Array[CanvasItem] = []
	for path: NodePath in [^"../Visual", ^"../Animator"]:
		if has_node(path):
			pictures.append(get_node(path) as CanvasItem)
	return pictures
