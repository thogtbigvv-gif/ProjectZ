class_name WindowPane
extends StaticBody2D
## The glass of one ground-floor window. The wall around it is part of the building's
## tiles; when the glass breaks, those tiles are swapped for their broken version.
##
## Only blows meet this body (layer BREAKABLE). Walking into the wall is up to the tiles.

signal broken
## The same, but only when it happens and not when a game is loaded.
signal smashed(by: Node2D)
## The boards will not hold much longer.
signal failing(by: Node2D)
## Somebody climbs in.
signal entered(who: Zombie)

const GLINT := Color("8199a3")
const STAND_M := 0.62
const STAND_LEEWAY_M := 0.4
## What the planks across a boarded window can take, on the scale of doors.
const BOARDS_HEALTH := 90.0
## They are nailed to the frame all around: less than half of a blow gets through. One of them out there
## loses patience before they do, two do not.
const THROUGH_BOARDS := 0.4
const FAILING_BELOW := 0.35

## Stable ID, written by the bakers. See EntityId.
@export var entity_id: StringName
## Where it is drawn: wall layer of the building, tile, and which edge of it ("n" or "w").
@export var layer_name: StringName
@export var cell := Vector2i.ZERO
@export var axis := "n"
## Row of the broken version in the wall atlas.
@export var broken_row := 0
## Row of the version with planks nailed across it, or -1 if there is none.
@export var boarded_row := -1

## The glass lies on the floor from the beginning.
@export var starts_broken := false

var is_broken := false
## Planks instead of glass. Lets no light out and no wind in, as long as they hold.
var is_boarded := false

## Whoever lies across the sill just now.
var climber: Zombie

var _boards_left := BOARDS_HEALTH


func _init() -> void:
	collision_layer = CollisionLayers.BREAKABLE
	collision_mask = 0


func _ready() -> void:
	add_to_group(&"windows")
	var building := get_parent().get_parent() as Building
	if building != null:
		var view := WindowView.create(self, building)
		view.position = _middle()
		add_child(view)
	if starts_broken:
		_break()


## Any blow is enough for glass. `source` is who made the noise.
func receive_hit(amount: float, source: Node2D) -> void:
	if is_broken:
		return
	if is_boarded:
		var before := _boards_left
		_boards_left -= amount * THROUGH_BOARDS
		if _boards_left > 0.0 and _boards_left < BOARDS_HEALTH * FAILING_BELOW and before >= BOARDS_HEALTH * FAILING_BELOW:
			failing.emit(source)
		Sounds.play(&"door_hit_wood" if _boards_left > 0.0 else &"door_break_wood", get_centre(), source)
		if _boards_left <= 0.0:
			_break()
			smashed.emit(source)
		return
	_break()
	smashed.emit(source)
	var towards := Iso.to_screen(Iso.direction(source.global_position, get_centre())).normalized() if source != null else Vector2.UP
	Burst.spawn(get_parent(), position + _middle(), towards, GLINT, 22)
	Sounds.play(&"glass_break", get_centre(), source)


## A blow the glass still stands.
func rattle(source: Node2D) -> void:
	Sounds.play(&"window_hit", get_centre(), source)


func can_be_boarded() -> bool:
	return boarded_row >= 0 and (not is_boarded or _boards_left < BOARDS_HEALTH)


## Nails planks across it, whether there is glass left or not.
func board_up() -> void:
	is_boarded = true
	is_broken = false
	_boards_left = BOARDS_HEALTH
	collision_layer = CollisionLayers.BREAKABLE
	_paint(boarded_row)


func get_centre() -> Vector2:
	return global_position + _middle()


## Unit ground direction from the glass to the side `from` is on.
func get_side(from: Vector2) -> Vector2:
	var normal := (Vector2(-1.0, 1.0) if axis == "n" else Vector2(1.0, 1.0)).normalized()       # towards the front of the tile
	return normal if Iso.to_ground(from - get_centre()).dot(normal) >= 0.0 else -normal


## Where one stands on one side or the other. INF where there is no room, as behind a cupboard.
func get_stand(side: Vector2) -> Vector2:
	var wanted := get_centre() + Iso.to_screen(side * STAND_M)
	var point := PathFollower.nearest_walkable(self, wanted)
	return point if Iso.distance(point, wanted) < STAND_LEEWAY_M and get_side(point).is_equal_approx(side) else Vector2.INF


func save_state() -> Dictionary:
	return {broken = is_broken, boards = _boards_left if is_boarded else 0.0}


func load_state(state: Dictionary) -> void:
	if state.get("boards", 0.0) > 0.0 and boarded_row >= 0:
		board_up()
		_boards_left = state.boards
	if state.get("broken", false) and not is_broken:
		_break()


func _break() -> void:
	is_broken = true
	is_boarded = false
	collision_layer = 0
	_paint(broken_row)
	broken.emit()


func _paint(row: int) -> void:
	var building := get_parent().get_parent() as Building
	if building != null:
		Building.put_wall(building.get_node(NodePath(layer_name)) as TileMapLayer, axis, cell, row)


func _middle() -> Vector2:
	return Vector2(16, 8) if axis == "n" else Vector2(-16, 8)
