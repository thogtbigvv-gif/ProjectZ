class_name Door
extends Node2D
## A hinged door. Closed, it blocks movement and sight and muffles sound.

signal toggled(is_open: bool)

## Stable ID, written by the bakers. See EntityId.
@export var entity_id: StringName
@export var is_open := false
@export var noise_radius := 5.0

@onready var _leaf: StaticBody2D = $Leaf
@onready var _leaf_shape: CollisionPolygon2D = $Leaf/Shape
@onready var _interactable: Interactable = $Interactable


func _ready() -> void:
	_interactable.interacted.connect(_on_interacted)
	_apply()


func set_open(open: bool) -> bool:
	if open == is_open:
		return true
	if not open and is_blocked():
		return false
	is_open = open
	_apply()
	toggled.emit(is_open)
	return true


## True if somebody stands in the doorway.
func is_blocked() -> bool:
	var shape := ConvexPolygonShape2D.new()
	shape.points = _leaf_shape.polygon
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = shape
	query.transform = _leaf_shape.global_transform
	query.collision_mask = CollisionLayers.PLAYER | CollisionLayers.ZOMBIE
	return not get_world_2d().direct_space_state.intersect_shape(query, 1).is_empty()


func _apply() -> void:
	$Closed.visible = not is_open
	$Open.visible = is_open
	_leaf.collision_layer = 0 if is_open else CollisionLayers.DOOR | CollisionLayers.SIGHT
	_interactable.prompt_key = "ACTION_CLOSE_DOOR" if is_open else "ACTION_OPEN_DOOR"


func _on_interacted(by: Node2D) -> void:
	if set_open(not is_open):
		NoiseBus.emit_noise(global_position, noise_radius, by)
