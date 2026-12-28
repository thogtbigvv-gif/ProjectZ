class_name Door
extends Node2D
## A hinged door. Closed, it blocks movement and sight and muffles sound. Blows wear it
## down until it breaks for good.

signal toggled(is_open: bool)
signal broken

## Below this share of its health a closed door looks battered.
const DAMAGED_BELOW := 0.6

## Stable ID, written by the bakers. See EntityId.
@export var entity_id: StringName
@export var is_open := false
## "wood" or "steel"; chooses its sounds.
@export var style := "wood"

var is_broken: bool:
	get: return health.is_dead

@onready var health: HealthComponent = $Health
@onready var _leaf: StaticBody2D = $Leaf
@onready var _leaf_shape: CollisionPolygon2D = $Leaf/Shape
@onready var _interactable: Interactable = $Interactable


func _ready() -> void:
	add_to_group(&"doors")
	_interactable.interacted.connect(_on_interacted)
	health.died.connect(_on_broken)
	_apply()


func set_open(open: bool) -> bool:
	if is_broken:
		return false
	if open == is_open:
		return true
	if not open and is_blocked():
		return false
	is_open = open
	_apply()
	toggled.emit(is_open)
	return true


## Middle of the doorway, in global coordinates.
func get_centre() -> Vector2:
	return _interactable.global_position


## A blow from a weapon or a fist. Only a closed door is in the way of one.
func receive_hit(amount: float, source: Node2D) -> void:
	if is_open or is_broken:
		return
	health.take_damage(amount, source)
	_apply()
	Sounds.play(StringName("door_%s_%s" % ["break" if is_broken else "hit", style]), get_centre(), source)
	if not is_broken:
		var shake := create_tween()
		for x: float in [1.5, -1.0, 0.0]:
			shake.tween_property($Damaged if $Damaged.visible else $Closed, "position:x", x, 0.04)


func save_state() -> Dictionary:
	return {open = is_open, health = health.current}


func load_state(state: Dictionary) -> void:
	is_open = state.get("open", false)
	health.restore(state.get("health", health.maximum))
	_apply()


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
	var battered := health.current < health.maximum * DAMAGED_BELOW
	$Closed.visible = not is_open and not battered
	$Damaged.visible = not is_open and battered and not is_broken
	$Open.visible = is_open and not is_broken
	$Broken.visible = is_broken
	_interactable.enabled = not is_broken
	_leaf.collision_layer = 0 if is_open or is_broken else CollisionLayers.DOOR | CollisionLayers.SIGHT
	_interactable.prompt_key = "ACTION_CLOSE_DOOR" if is_open else "ACTION_OPEN_DOOR"


func _on_interacted(by: Node2D) -> void:
	if set_open(not is_open):
		Sounds.play(StringName("door_%s_%s" % [style, "open" if is_open else "close"]), get_centre(), by)


func _on_broken() -> void:
	_apply()
	broken.emit()
