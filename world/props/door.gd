class_name Door
extends Node2D
## A hinged door. Closed, it blocks movement and sight and muffles sound. Blows wear it
## down until it breaks for good.
##
## A locked door can be pried open with the right tool, beaten down, or unbolted by
## somebody on its inner side.

signal toggled(is_open: bool)
signal broken

## Below this share of its health a closed door looks battered.
const DAMAGED_BELOW := 0.6
## From the threshold to the lintel, on the screen.
const HEIGHT := 56.0

## Stable ID, written by the bakers. See EntityId.
@export var entity_id: StringName
@export var is_open := false
## "wood" or "steel"; chooses its sounds.
@export var style := "wood"
## Which edge of its tile it stands on: "n" = up-right, "w" = up-left.
@export var axis := "n"
@export var is_locked := false
## Somebody nailed planks across it: locked, and blows do half as much.
@export var is_boarded := false
## The side from which a hand is enough to unlock it: -1 beyond the edge, 1 on this side of
## it, 0 neither.
@export_range(-1, 1) var bolt_side := 0
## Picture of the planks.
@export var boards: PackedScene

var _was_tried := false
var _planks: Node2D

var is_broken: bool:
	get: return health.is_dead

@onready var health: HealthComponent = $Health
@onready var _leaf: StaticBody2D = $Leaf
@onready var _leaf_shape: CollisionPolygon2D = $Leaf/Shape
@onready var _interactable: Interactable = $Interactable


func _ready() -> void:
	add_to_group(&"doors")
	_interactable.interacted.connect(_on_interacted)
	_interactable.label_height = HEIGHT
	health.died.connect(_on_broken)
	_apply()


func set_open(open: bool) -> bool:
	if is_broken or (open and is_locked):
		return false
	if open == is_open:
		return true
	if not open and is_blocked():
		return false
	is_open = open
	_apply()
	toggled.emit(is_open)
	return true


func unlock() -> void:
	is_locked = false
	is_boarded = false
	_apply()


## Middle of the doorway, in global coordinates.
func get_centre() -> Vector2:
	return _interactable.global_position


## A blow from a weapon or a fist. Only a closed door is in the way of one.
func receive_hit(amount: float, source: Node2D) -> void:
	if is_open or is_broken:
		return
	health.take_damage(amount * 0.5 if is_boarded else amount, source)
	_apply()
	Sounds.play(StringName("door_%s_%s" % ["break" if is_broken else "hit", style]), get_centre(), source)
	if not is_broken:
		var shake := create_tween()
		for x: float in [1.5, -1.0, 0.0]:
			shake.tween_property($Damaged if $Damaged.visible else $Closed, "position:x", x, 0.04)


func save_state() -> Dictionary:
	return {open = is_open, health = health.current, locked = is_locked}


func load_state(state: Dictionary) -> void:
	is_open = state.get("open", false)
	# Doors could not be locked before save format 3, and nobody may find themselves locked in.
	if not state.get("locked", false):
		is_locked = false
		is_boarded = false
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
	_interactable.prompt_key = "ACTION_CLOSE_DOOR" if is_open else "ACTION_LOCKED_DOOR" if is_locked and _was_tried else "ACTION_OPEN_DOOR"
	if is_boarded and _planks == null and boards != null:
		_planks = boards.instantiate() as Node2D
		add_child(_planks)
	if _planks != null:
		_planks.visible = is_boarded and not is_broken


func _on_interacted(by: Node2D) -> void:
	if is_locked:
		_try_lock(by)
		return
	if set_open(not is_open):
		Sounds.play(StringName("door_%s_%s" % [style, "open" if is_open else "close"]), get_centre(), by)


func _try_lock(by: Node2D) -> void:
	if is_on_bolt_side(by.global_position):
		unlock()
		Sounds.play(&"door_bolt", get_centre(), by)
		return
	_was_tried = true
	_apply()
	Sounds.play(&"door_locked", get_centre(), by)
	if by is Player:
		(by as Player).pry(self)


func is_on_bolt_side(point: Vector2) -> bool:
	var tile := Iso.screen_to_tile(point - global_position)
	return bolt_side != 0 and not is_boarded and signf(tile.y if axis == "n" else tile.x) == bolt_side


func _on_broken() -> void:
	is_locked = false
	is_boarded = false
	_apply()
	broken.emit()
