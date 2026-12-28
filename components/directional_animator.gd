class_name DirectionalAnimator
extends AnimatedSprite2D
## Plays "<action>_<direction>" animations from a SpriteFrames resource.
##
## Turning keeps the current frame, so a walk cycle does not restart when the
## character changes heading. Any SpriteFrames with the same animation names can
## replace the prototype art without touching code.

signal action_finished(action: StringName)

var action: StringName = &"idle"
var facing: int = Facing.S


func _ready() -> void:
	animation_finished.connect(func() -> void: action_finished.emit(action))
	show_action(action, facing)


func show_action(new_action: StringName, new_facing: int, speed := 1.0) -> void:
	speed_scale = speed
	var animation_name := StringName("%s_%s" % [new_action, Facing.SUFFIXES[new_facing]])
	if animation == animation_name and is_playing():
		return
	var same_action := new_action == action and animation != &"default"
	var was_playing := is_playing()
	var old_frame := frame
	var old_progress := frame_progress
	action = new_action
	facing = new_facing
	if same_action and not was_playing and not sprite_frames.get_animation_loop(animation_name):
		animation = animation_name      # finished one-shot: hold the last frame
		frame = old_frame
		return
	play(animation_name)
	if same_action:
		set_frame_and_progress(old_frame, old_progress)


## Restart a one-shot action even if it is already showing.
func trigger(new_action: StringName, new_facing: int, speed := 1.0) -> void:
	stop()
	action = &""
	show_action(new_action, new_facing, speed)


## The same from the last frame to the first, e.g. to get up again.
func trigger_backwards(new_action: StringName, new_facing: int) -> void:
	trigger(new_action, new_facing)
	play_backwards(animation)


func has_action(name_to_check: StringName) -> bool:
	return sprite_frames.has_animation(StringName("%s_s" % name_to_check))
