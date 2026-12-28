class_name HeldItemSprite
extends AnimatedSprite2D
## Draws what the survivor holds, frame by frame in step with the body. The overlays
## only contain pixels in front of the body, so drawing them on top is enough.

const FRAMES := "res://assets/prototype/characters/held/%s_frames.tres"

@export var body: DirectionalAnimator
@export var inventory: InventoryComponent


func _ready() -> void:
	body.animation_changed.connect(_follow)
	body.frame_changed.connect(_follow)
	inventory.equipment_changed.connect(func(slot: ItemDefinition.Slot) -> void:
		if slot == ItemDefinition.Slot.HAND:
			_update_look())
	_update_look()


func _update_look() -> void:
	var stack := inventory.get_equipped(ItemDefinition.Slot.HAND)
	var weapon := stack.item.find(WeaponProperties) as WeaponProperties if stack != null else null
	sprite_frames = load(FRAMES % weapon.look) as SpriteFrames if weapon != null else null
	_follow()


func _follow() -> void:
	visible = sprite_frames != null and sprite_frames.has_animation(body.animation)
	if visible:
		animation = body.animation
		frame = body.frame
