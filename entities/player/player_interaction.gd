class_name PlayerInteraction
extends Node
## Everything between pressing the button and something happening. The survivor turns to the
## thing, takes the last step if it is out of arm's reach, puts a hand to it, and in that
## moment Interactable.interact() is called.
##
## It never has the last word: whoever walks on, strikes or dodges is free at once, and what
## was not finished did not happen. Things that take longer are left to TaskComponent, things
## that can be read or sorted to their panels; as long as those last the body stays with it.

## The hand is there.
signal touched(target: Interactable)
## Nothing to be done with it, or no way to get there.
signal refused(target: Interactable)

## GO: turning and stepping closer. REACH: the hand is on its way. STAY: busy with it.
enum Phase { NONE, GO, REACH, STAY }

## What somebody who sneaks does instead, so as not to stand up.
const WHILE_LOW: Dictionary[StringName, StringName] = {&"push": &"low_reach", &"pull": &"low_reach", &"search": &"search_low"}
## Leaning over something, one still gets at it from here.
const STRETCH_M := 1.25
## No way around things that is longer than this: then it is out of reach.
const LONGEST_WAY_M := 3.6
const WAYPOINT_M := 0.14
## Somebody or something is in the way.
const STALL_SPEED := 0.15
const STALL_SECONDS := 0.22
const GIVE_UP_SECONDS := 2.6
## Turned so far towards it that the hand may go out.
const FACING_ANGLE := deg_to_rad(38.0)
## Below this speed one can put a hand to something.
const STEADY_SPEED := 1.3
## How long he goes on looking at something that opens no panel.
const LOOK_SECONDS := 1.6
## The keys that were down when he turned to something mean something new only after having
## been let go of, or changed by more than this.
const SAME_WAY := deg_to_rad(40.0)
const RUSTLE_SECONDS := 0.55

var phase := Phase.NONE
var target: Interactable
## What the body stays in, see PlayerAnimation. Empty if nothing.
var posture: StringName = &""
## Says whether a panel is open that belongs to what he is doing. Set by Main.
var is_reading: Callable

var _points := PackedVector2Array()
var _index := 0
var _is_there := false
var _seconds := 0.0
var _slow_seconds := 0.0
var _touch_in := 0.0
var _stay_left := 0.0
var _rustle_left := 0.0
var _held_move := Vector2.ZERO

@onready var _player: Player = get_parent()


## The button. Once to begin, once more to stop something that takes a while.
func press() -> bool:
	if phase == Phase.GO or phase == Phase.REACH:
		return false                             # on his way already
	if _player.state != Player.State.MOVE:
		return false
	if _player.task.is_busy():
		_player.task.cancel()
		drop()
		return true
	_player.interactor.refresh()
	var wanted := _player.interactor.focus
	if wanted == null:
		return false
	if phase == Phase.STAY and wanted == target:
		if target.holds(_player):
			drop()
		else:
			_use()                               # the hand is there already
		return true
	if not wanted.is_possible():
		_refuse(wanted, wanted.get_refusal())
		return true
	_begin(wanted)
	return true


func is_active() -> bool:
	return phase != Phase.NONE


## On the last steps towards it.
func is_walking() -> bool:
	return phase == Phase.GO and not _is_there


## Something that takes a while, and that the button would put an end to.
func can_stop() -> bool:
	return _player.task.is_busy() or (phase == Phase.STAY and is_instance_valid(target) and target.holds(_player))


## Because he wants to go somewhere, or the thing is gone.
func stop() -> void:
	if phase == Phase.STAY:
		_player.task.cancel()
	drop()


## Lets go of it. Nothing that was not finished has happened.
func drop() -> void:
	if phase == Phase.NONE:
		return
	var before := target
	phase = Phase.NONE
	target = null
	posture = &""
	_held_move = Vector2.ZERO
	if _player.state == Player.State.INTERACT:
		_player.end_interaction()
	if is_instance_valid(before):
		before.let_go(_player)


## What the keys and the stick want, without those that were only not let go of yet.
func filter_move(move: Vector2) -> Vector2:
	if _is_committed():
		_held_move = move                        # a moment later, with the door open
		return Vector2.ZERO
	if _held_move.is_zero_approx():
		return move
	if phase != Phase.NONE and not move.is_zero_approx() and absf(move.angle_to(_held_move)) < SAME_WAY:
		return Vector2.ZERO
	_held_move = Vector2.ZERO
	return move


## A quick movement of the hand is finished before he walks on, however early the key comes.
func _is_committed() -> bool:
	if not is_instance_valid(target) or not posture.is_empty():
		return false
	return phase == Phase.REACH or (phase == Phase.GO and _is_there and not PlayerAnimation.LEADS.has(target.get_gesture(_player.global_position)))


## Called by Player once per physics frame while there is something to do, before it moves.
func advance(delta: float) -> void:
	if not is_instance_valid(target) or not target.enabled:
		stop()                                   # somebody smashed it, or took the last thing
		return
	_seconds += delta
	match phase:
		Phase.GO:
			_go(delta)
		Phase.REACH:
			_player.stand_towards(_get_look(), delta)
			_touch_in -= delta
			if _touch_in <= 0.0:
				_touch()
		Phase.STAY:
			_stay(delta)


func _begin(wanted: Interactable) -> void:
	drop()
	target = wanted
	phase = Phase.GO
	_seconds = 0.0
	_slow_seconds = 0.0
	_held_move = _player.input.get_move()
	_points = PackedVector2Array()
	_index = 0
	_is_there = target.is_within_arm(_player.global_position)
	if not _is_there:
		_find_way()
	_player.begin_interaction()


## Over the walkable map, so that nobody rubs along the furniture.
func _find_way() -> void:
	var from := _player.global_position
	var stand := PathFollower.nearest_walkable(_player, target.get_stand(from))
	var map := _player.get_world_2d().navigation_map
	if PathFollower.is_map_ready(map):
		_points = NavigationServer2D.map_get_path(map, from, stand, true)
	if _points.is_empty():
		_points = PackedVector2Array([stand])
	var length := 0.0
	var before := from
	for point in _points:
		length += Iso.distance(before, point)
		before = point
	_is_there = length > LONGEST_WAY_M           # then from here, or not at all


func _go(delta: float) -> void:
	var at := _player.global_position
	_is_there = _is_there or target.is_within_arm(at)
	while not _is_there and Iso.distance(at, _points[_index]) < WAYPOINT_M:
		_index += 1
		_is_there = _index >= _points.size()
	if not _is_there:
		var is_last := _index == _points.size() - 1
		_player.step_towards(Iso.direction(at, _points[_index]), Iso.distance(at, _points[_index]) if is_last else INF, delta)
		_slow_seconds = _slow_seconds + delta if _player.ground_velocity.length() < STALL_SPEED else 0.0
		_is_there = _slow_seconds > STALL_SECONDS or _seconds > GIVE_UP_SECONDS
		return
	if not _is_near_enough():
		_refuse(target, "NOTICE_OUT_OF_REACH")
		drop()
		return
	var look := _get_look()
	_player.stand_towards(look, delta)
	if absf(_player.motion.heading.angle_to(look)) < FACING_ANGLE and _player.motion.velocity.length() < STEADY_SPEED:
		_reach()


func _is_near_enough() -> bool:
	var at := _player.global_position
	return target.is_within_arm(at) or Iso.distance(at, target.get_handle(at)) <= maxf(STRETCH_M, target.arm_m)


func _get_look() -> Vector2:
	var look := Iso.direction(_player.global_position, target.get_look_point(_player.global_position))
	return look if not look.is_zero_approx() else _player.motion.heading


func _reach() -> void:
	phase = Phase.REACH
	var gesture := target.get_gesture(_player.global_position)
	if _player.is_crouching:
		gesture = WHILE_LOW.get(gesture, gesture)
	if gesture.is_empty():
		_touch()
	elif PlayerAnimation.LEADS.has(gesture):
		posture = gesture
		_touch_in = _player.animation.get_lead_seconds(gesture)
	else:
		_touch_in = _player.animation.gesture(gesture)


func _touch() -> void:
	phase = Phase.STAY
	_stay_left = LOOK_SECONDS if posture == &"look" else 0.0
	_player.end_interaction()
	touched.emit(target)
	target.begin(_player)
	var seconds := target.get_work_seconds() * _player.skills.get_factor(target.get_work_effect())
	if seconds <= 0.0:
		_use()
		if posture.is_empty() and not _player.task.is_busy():
			drop()                               # and through the door without letting go of the key
	elif _player.begin_task(target.get_work_key(), seconds, _use, target.get_work_sound(), INF, posture):
		_rustle_left = RUSTLE_SECONDS


func _use() -> void:
	if is_instance_valid(target):
		target.interact(_player)


func _stay(delta: float) -> void:
	if _player.task.is_busy():
		_rustle_left -= delta
		if _rustle_left <= 0.0 and target.get_work_seconds() > 0.0:
			_rustle_left = RUSTLE_SECONDS
			Sounds.play(&"rustle", _player.global_position, _player, 0.0)
		return
	_stay_left -= delta
	if posture.is_empty() or (_stay_left <= 0.0 and not target.holds(_player) and not (is_reading.is_valid() and is_reading.call())):
		drop()


func _refuse(what: Interactable, why: String) -> void:
	refused.emit(what)
	if not why.is_empty():
		_player.noticed.emit(why)
