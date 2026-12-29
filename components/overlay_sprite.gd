class_name OverlaySprite
extends AnimatedSprite2D
## Something drawn over the survivor's body, frame by frame in step with it: what he holds,
## what he wears, a bandage. Its sheet contains only the pixels that the body does not cover,
## in every movement and direction, so drawing it on top is enough. See tools/art/survivor_outfit.py.

const FRAMES := "res://assets/prototype/characters/%s_frames.tres"

@export var body: DirectionalAnimator


func _ready() -> void:
	body.animation_changed.connect(follow)
	body.frame_changed.connect(follow)
	follow()


## `look` is the path of a sheet below assets/prototype/characters, e.g. "held/axe". Empty for nothing.
func set_look(look: String) -> void:
	sprite_frames = load(FRAMES % look) as SpriteFrames if not look.is_empty() else null
	follow()


## Movements in which it cannot be seen are not in its sheet.
func follow() -> void:
	visible = sprite_frames != null and sprite_frames.has_animation(body.animation)
	if visible:
		animation = body.animation
		frame = body.frame
