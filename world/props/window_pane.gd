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
## Whole, broken, boarded, shuttered, armoured.
const STATES := 5
## What is in front of it is steel if it holds this many times as long as planks.
const STEEL_FROM := 3.0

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
## Row of the one with real shutters, for windows of the home.
@export var shuttered_row := -1
## And the one with leaves of steel.
@export var armoured_row := -1
## The same five, whole, broken, boarded, shuttered and armoured, for each thing that may become of the wall
## around it. Which upgrade of the home does that, and from which level on. May be empty.
@export var clad_rows := PackedInt32Array()
@export var clad_upgrade: StringName
@export var clad_from := 1

## The glass lies on the floor from the beginning.
@export var starts_broken := false

var is_broken := false
## Planks instead of glass. Lets no light out and no wind in, as long as they hold.
var is_boarded := false

## Whoever lies across the sill just now.
var climber: Zombie

## What is on the boards: 1 for planks, more for shutters with iron on them.
var strength := 1.0
## What the wall around it has become, 0 for what it was. See `clad_rows`.
var cladding := 0

var _boards_left := BOARDS_HEALTH
## What there was before anybody broke, boarded up or clad anything.
var _whole_row := -1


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
		var limit := get_boards_health() * FAILING_BELOW
		if _boards_left > 0.0 and _boards_left < limit and before >= limit:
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
	return boarded_row >= 0 and (not is_boarded or _boards_left < get_boards_health())


func get_boards_health() -> float:
	return BOARDS_HEALTH * strength


## Nails planks across it, whether there is glass left or not.
func board_up() -> void:
	is_boarded = true
	is_broken = false
	_boards_left = get_boards_health()
	collision_layer = CollisionLayers.BREAKABLE
	_paint()


## From now on there are shutters in front of it instead of planks, as soon as somebody closes it.
## Those that are closed are as worn as the planks were.
func reinforce(factor: float) -> void:
	_boards_left *= factor / strength
	strength = factor
	_paint()


## `upgrade` of the home has reached `level`.
func clad(upgrade: StringName, level: int) -> void:
	cladding = get_cladding(upgrade, level)
	_paint()


## What the wall around it becomes with that.
func get_cladding(upgrade: StringName, level: int) -> int:
	return clampi(level - clad_from + 1, 0, clad_rows.size() / STATES) if upgrade == clad_upgrade else cladding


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
	_paint()
	broken.emit()


func _paint() -> void:
	var layer := _get_layer()
	if layer == null:
		return
	if _whole_row < 0:
		_whole_row = Building.get_wall(layer, axis, cell)
	Building.put_wall(layer, axis, cell, get_row())


## The wall with planks or shutters in front of the glass, to see beforehand what it will be like.
## As strong as `new_strength`, in a wall that will have become something else if `new_cladding` is given.
func make_ghost(new_strength: float, new_cladding := 0) -> Node2D:
	var real := _get_layer()
	var ghost := TileMapLayer.new()
	ghost.tile_set = real.tile_set
	ghost.y_sort_enabled = true
	ghost.collision_enabled = false
	ghost.navigation_enabled = false
	ghost.z_index = real.z_index
	var other := ghost.duplicate() as TileMapLayer
	other.name = "West"
	other.position = (real.get_node(^"West") as TileMapLayer).position
	ghost.add_child(other)
	var state := 1 if is_broken and new_cladding > 0 else 0 if new_cladding > 0 and not is_boarded else _get_cover(new_strength)
	Building.put_wall(ghost, axis, cell, _get_row_of(state, maxi(new_cladding, cladding)))
	return ghost


func place_ghost(ghost: Node2D) -> void:
	ghost.transform = _get_layer().transform
	_get_layer().add_sibling(ghost)


## The picture of the wall that belongs to the state it is in.
func get_row() -> int:
	var state := 1 if is_broken else 0 if not is_boarded else _get_cover(strength)
	return _get_row_of(state, cladding)


## Which of its states planks, shutters and steel are.
func _get_cover(of_strength: float) -> int:
	if of_strength >= STEEL_FROM and armoured_row >= 0:
		return 4
	return 3 if of_strength > 1.0 and shuttered_row >= 0 else 2


func _get_row_of(state: int, in_cladding: int) -> int:
	return clad_rows[(in_cladding - 1) * STATES + state] if in_cladding > 0 else [_whole_row, broken_row, boarded_row, shuttered_row, armoured_row][state]


func _get_layer() -> TileMapLayer:
	var building := get_parent().get_parent() as Building
	return building.get_node(NodePath(layer_name)) as TileMapLayer if building != null else null


func _middle() -> Vector2:
	return Vector2(16, 8) if axis == "n" else Vector2(-16, 8)
