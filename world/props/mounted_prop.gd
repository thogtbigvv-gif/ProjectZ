@tool
class_name MountedProp
extends Node2D
## Facade fixture (balcony, sign, canopy). `lift_px` raises the picture to an upper
## storey while the node itself, and so its depth, stays at street level.

@export var lift_px := 0:
	set(value):
		lift_px = value
		_apply()
## Texture offset at street level.
@export var base_offset := Vector2.ZERO:
	set(value):
		base_offset = value
		_apply()


func _ready() -> void:
	_apply()


func _apply() -> void:
	if is_node_ready():
		($Visual as Sprite2D).offset = base_offset - Vector2(0, lift_px)
