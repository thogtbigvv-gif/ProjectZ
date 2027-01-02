class_name Door
extends Node2D
## A hinged door. Closed, it blocks movement and sight and muffles sound. Blows wear it
## down until it breaks for good.
##
## A locked door can be pried open with the right tool, beaten down, or unbolted by
## somebody on its inner side.

signal toggled(is_open: bool)
signal broken
## A few more blows and it is broken. `by` is whose blow it was.
signal failing(by: Node2D)
## Somebody knocked on a door that stays shut.
signal knocked(by: Node2D)
## Somebody has opened it a hand's breadth and reaches into the snow behind it.
signal snow_wanted(by: Node2D)

## Below this share of its health a closed door looks battered.
const DAMAGED_BELOW := 0.6
const FAILING_BELOW := 0.3
## From the threshold to the lintel, on the screen.
const HEIGHT := 56.0
## It is seen half open for this long. Nothing depends on that: whether one gets through is
## decided the moment a hand is on it.
const SWING_SECONDS := 0.12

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
## The item that opens it, or nothing if nobody has the key any more.
@export var key: StringName
## Picture of the planks.
@export var boards: PackedScene
## Picture of the iron on a reinforced door.
@export var braces: PackedScene
## And of the sheet iron that covers all of it.
@export var plates: PackedScene
## And of the door of steel that stands in its place one day.
@export var steel: PackedScene
## Whoever lives behind it keeps it shut, and it holds. One can only knock.
@export var is_sealed := false
## It lies on the ground from the beginning, until somebody repairs it.
@export var starts_broken := false

## The snow lies against it as high as it is. Nobody gets out, and nobody in: not even blows do. See LongNight.
var is_snowed := false:
	set(value):
		is_snowed = value
		if value and is_open:
			is_open = false
		if is_node_ready():
			_apply()

var _was_tried := false
## On its way from open to closed or back.
var _is_swinging := false
var _swing_tween: Tween
var _planks: Node2D
var _iron: Node2D
var _usual_health := 0.0

var is_broken: bool:
	get: return health.is_dead

@onready var health: HealthComponent = $Health
@onready var _leaf: StaticBody2D = $Leaf
@onready var _leaf_shape: CollisionPolygon2D = $Leaf/Shape
@onready var _interactable: DoorHandle = $Interactable


func _ready() -> void:
	add_to_group(&"doors")
	_interactable.interacted.connect(_on_interacted)
	_interactable.label_height = HEIGHT
	health.died.connect(_on_broken)
	_usual_health = health.maximum
	if starts_broken:
		health.restore(0.0)
	_apply()


func is_damaged() -> bool:
	return health.current < health.maximum


## As good as new, also one that lies in pieces.
func repair() -> void:
	if is_broken:
		is_open = is_blocked()                  # not into the back of somebody in the doorway
	health.restore(health.maximum)
	_apply()


## Iron bands and a bar, sheet iron all over, or steel, by `step`: it holds `factor` times as long.
## Wounds of the wood stay.
func reinforce(factor: float, step := 1) -> void:
	var share := health.current / health.maximum
	health.maximum = _usual_health * factor
	health.restore(health.maximum * share)
	var iron := get_iron(step)
	if iron != null and (_iron == null or _iron.scene_file_path != iron.resource_path):
		if _iron != null:
			_iron.free()
		_iron = iron.instantiate() as Node2D
		add_child(_iron)
	_apply()


func get_iron(step: int) -> PackedScene:
	return [braces, plates, steel][clampi(step, 1, 3) - 1]


func set_open(open: bool) -> bool:
	if is_broken or (open and (is_locked or is_sealed or is_snowed)):
		return false
	if open == is_open:
		return true
	if not open and is_blocked():
		return false
	is_open = open
	_swing()
	toggled.emit(is_open)
	return true


## Somebody shook it, or the planks across it say enough.
func is_known_to_be_locked() -> bool:
	return is_locked and (_was_tried or is_boarded)


## Everything that shows the leaf, for whoever wants to make it stand out.
func get_pictures() -> Array[CanvasItem]:
	return [$Closed, $Half, $Open, $Damaged]


func unlock() -> void:
	is_locked = false
	is_boarded = false
	_apply()


## Middle of the doorway, in global coordinates.
func get_centre() -> Vector2:
	return _interactable.global_position


## A blow from a weapon or a fist. Only a closed door is in the way of one.
func receive_hit(amount: float, source: Node2D) -> void:
	if is_open or is_broken or is_snowed:
		return
	var limit := health.maximum * FAILING_BELOW
	var has_held := health.current >= limit
	if not is_sealed:
		health.take_damage(amount * 0.5 if is_boarded else amount, source)
	if has_held and health.current < limit and not is_broken:
		failing.emit(source)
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


## True if somebody stands in the doorway, other than `ignored`.
func is_blocked(ignored: CollisionObject2D = null) -> bool:
	var shape := ConvexPolygonShape2D.new()
	shape.points = _leaf_shape.polygon
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = shape
	query.transform = _leaf_shape.global_transform
	query.collision_mask = CollisionLayers.PLAYER | CollisionLayers.ZOMBIE
	if ignored != null:
		query.exclude = [ignored.get_rid()]
	return not get_world_2d().direct_space_state.intersect_shape(query, 1).is_empty()


func _swing() -> void:
	if _swing_tween != null:
		_swing_tween.kill()
	_is_swinging = true
	_apply()
	_swing_tween = create_tween()
	_swing_tween.tween_interval(SWING_SECONDS)
	_swing_tween.tween_callback(func() -> void:
		_is_swinging = false
		_apply())


func _apply() -> void:
	var battered := health.current < health.maximum * DAMAGED_BELOW
	var is_halfway := _is_swinging and not is_broken
	$Half.visible = is_halfway
	$Closed.visible = not is_open and not battered and not is_halfway
	$Damaged.visible = not is_open and battered and not is_broken and not is_halfway
	$Open.visible = is_open and not is_broken and not is_halfway
	$Broken.visible = is_broken
	_interactable.enabled = not is_broken
	_leaf.collision_layer = 0 if is_open or is_broken else CollisionLayers.DOOR | CollisionLayers.SIGHT
	if is_boarded and _planks == null and boards != null:
		_planks = boards.instantiate() as Node2D
		add_child(_planks)
	if _planks != null:
		_planks.visible = is_boarded and not is_broken
	if _iron != null:
		_iron.visible = not is_open and not is_broken and not is_halfway


func _on_interacted(by: Node2D) -> void:
	if is_sealed:
		Sounds.play(&"door_knock", get_centre(), by)
		knocked.emit(by)
		return
	if is_snowed:
		snow_wanted.emit(by)
		return
	if is_locked:
		_try_lock(by)
		return
	if set_open(not is_open):
		Sounds.play(StringName("door_%s_%s" % [style, "open" if is_open else "close"]), get_centre(), by)
		if is_open and by is Player and (by as Player).is_crouching:
			(by as Player).deeds.add(&"open_door")
	elif by is Player:
		(by as Player).noticed.emit("NOTICE_DOORWAY")


func _try_lock(by: Node2D) -> void:
	if is_on_bolt_side(by.global_position):
		unlock()
		Sounds.play(&"door_bolt", get_centre(), by)
		return
	if by is Player and has_key(by as Player):
		unlock()
		Sounds.play(&"door_bolt", get_centre(), by)
		(by as Player).noticed.emit("NOTICE_KEY_FITS")
		set_open(true)
		return
	_was_tried = true
	_apply()
	Sounds.play(&"door_locked", get_centre(), by)
	if by is Player:
		(by as Player).pry(self)


func has_key(who: Player) -> bool:
	return not key.is_empty() and not is_boarded and who.inventory.grid.count_of(key) > 0


func is_on_bolt_side(point: Vector2) -> bool:
	var tile := Iso.screen_to_tile(point - global_position)
	return bolt_side != 0 and not is_boarded and signf(tile.y if axis == "n" else tile.x) == bolt_side


func _on_broken() -> void:
	is_locked = false
	is_boarded = false
	_apply()
	broken.emit()
