class_name SisterHold
extends Node
## The two of them in each other's arms, or side by side on the floor. They were drawn as one
## (PAIRS in tools/art/characters.py), and each picture lacks what the other one covers. So
## they only fit if she is where she was then, to the pixel, and at the same frame as he is:
## that is what is looked after here. He goes down on one knee, she comes to him, and then
## both change over together.

## How he gets down before she is there, with his arms open.
const READY: StringName = &"kneel"
## How far from the walkable floor a place may be to sit on it.
const FREE_M := 0.25
## So much floor do their legs take.
const LEGS_M := 0.55

## "embrace" or "nestle", or empty.
var pose: StringName = &""

var _is_there := false
var _way: Tween
var _begun_at := Vector2.ZERO

@onready var _sister: Sister = get_parent()


func _ready() -> void:
	process_priority = 100                       # after him: she is at the frame he has now


func is_active() -> bool:
	return not pose.is_empty()


## True as soon as they hold each other.
func is_complete() -> bool:
	return _is_there and _sister.animator.action == pose


## She comes to him and stays until end(). False if he has no time for it.
func begin(new_pose: StringName) -> bool:
	var brother := _sister.get_brother()
	if brother == null or not brother.is_free() or _sister.needs.is_asleep:
		return false
	_sister.stand()
	_sister.show_pose(&"idle")
	pose = new_pose
	_is_there = false
	_begun_at = brother.global_position
	var his_facing := find_facing(new_pose)
	brother.face(Facing.to_ground(his_facing))
	brother.company = READY
	brother.interactor.is_idle = true
	brother.interactor.refresh()
	var goal := brother.global_position + _get_offset(his_facing)
	var way := Iso.distance(_sister.global_position, goal)
	_sister.facing = Facing.from_ground(Iso.direction(_sister.global_position, goal), _sister.facing) if way > 0.1 else _sister.facing
	_sister.animator.show_action(&"run" if way > 0.1 else &"idle", _sister.facing)
	_way = create_tween()
	_way.tween_property(_sister, "global_position", goal, way / Sister.RUN_SPEED)
	_way.tween_callback(func() -> void:
		_is_there = true
		_sister.facing = posmod(his_facing + _get_turn(), Facing.COUNT)
		_sister.animator.show_action(&"idle", _sister.facing))
	return true


## Lets go. He gets up, and she stands where she was.
func end() -> void:
	if not is_active():
		return
	pose = &""
	_way.kill()
	var brother := _sister.get_brother()
	if brother != null:
		brother.company = &""
		brother.interactor.is_idle = false


func _process(_delta: float) -> void:
	if not is_active():
		return
	var brother := _sister.get_brother()
	if brother == null or not brother.is_free() or not brother.get_wanted_move().is_zero_approx() or Iso.distance(brother.global_position, _begun_at) > 0.1:
		end()
		_sister.show_pose(&"idle")
		return
	if not _is_there:
		return
	if brother.animator.action == READY:         # he is down, and she is in front of him
		brother.company = pose
	if brother.animator.action == pose:
		_sister.animator.pose(pose, _sister.facing, brother.animator.frame)


## The way he turns for it: towards her if he takes her into his arms, otherwise where there
## is floor for both of them, and rather towards the one who watches.
func find_facing(for_pose: StringName) -> int:
	var brother := _sister.get_brother()
	var towards := Facing.from_ground(Iso.direction(brother.global_position, _sister.global_position), brother.facing)
	var best := towards
	var most := -INF
	for facing in Facing.COUNT:
		var place := brother.global_position + _get_offset(facing, for_pose)
		var score := 3.0 * float(_is_free(place))
		if for_pose == &"embrace":
			var turn := absi(posmod(facing - towards + 4, Facing.COUNT) - 4)
			score -= turn * 0.9
		else:
			var ahead := Iso.to_screen(Facing.to_ground(facing) * LEGS_M)
			score += float(_is_free(brother.global_position + ahead)) + float(_is_free(place + ahead)) + 0.6 * float(facing in [Facing.SE, Facing.S, Facing.SW])
		if score > most:
			most = score
			best = facing
	return best


func _is_free(place: Vector2) -> bool:
	return Iso.distance(PathFollower.nearest_walkable(_sister, place), place) < FREE_M


## Pixels from his feet to hers.
func _get_offset(his_facing: int, for_pose := pose) -> Vector2:
	return (_sister.animator.sprite_frames.get_meta(&"from_him")[for_pose] as Array)[his_facing]


## Eighths between the way he looks and the way she does.
func _get_turn() -> int:
	return _sister.animator.sprite_frames.get_meta(&"turns")[pose]
