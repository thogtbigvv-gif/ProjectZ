class_name PlayerAnimation
extends Node
## Chooses what the survivor's body shows, every frame, from what it is doing.
##
## Nothing here runs on a clock of its own if it can be helped. Steps follow the ground
## covered, so feet do not slide; blows follow their own timing, so the frame that hits is
## shown when it hits. Between two gaits, and between standing, crouching and a raised guard,
## the sheet has poses mixed from both sides, and the step goes on where it was: that is the
## blending. Numbers about the drawings (metres per cycle, the frame that lands) come with
## the sheet.

## A foot comes down.
signal stepped

## Metres per second below which somebody stands.
const MOVING := 0.15
## Gaits and the speed up to which each is right.
const GAITS: Array[StringName] = [&"stroll", &"walk", &"jog", &"run"]
const GAIT_UP_TO: Array[float] = [1.25, 2.3, 3.2, INF]
## Speed that has to be exceeded by this much before the gait changes.
const GAIT_SLACK := 0.12
const START_SECONDS := 0.1
const STOP_SECONDS := 0.22
const BRAKE_SECONDS := 0.34
## Slower than this a stop is not worth a movement of its own; faster, the heels go in.
const STOP_ABOVE := 0.9
const BRAKE_ABOVE := 2.4
const CROUCH_SECONDS := 0.2
const GUARD_SECONDS := 0.18
## The same for somebody who has done it a hundred times, and how he breathes with his hands up:
## fast while it is new to him, slowly later.
const PRACTISED_GUARD_SECONDS := 0.1
const NERVOUS := 1.6
const SETTLED := 0.9
## A larger turn than this on the spot takes steps.
const PIVOT_ANGLE := deg_to_rad(50.0)
const PIVOT_FPS := 14.0
## How much faster the chest goes when out of breath.
const PANTING := 2.4
## What one can stay in, and the pictures that lead there, and backwards out of it.
const LEADS: Dictionary[StringName, StringName] = {
	&"search": &"to_search", &"search_low": &"to_kneel", &"kneel": &"to_kneel", &"embrace": &"to_kneel", &"nestle": &"to_kneel", &"look": &"to_look", &"peer": &"to_peer",
	&"pry": &"to_pry", &"work": &"to_work", &"sit": &"to_sit", &"lie": &"to_lie",
	&"eat": &"to_eat", &"drink": &"to_drink", &"treat": &"to_treat", &"use_low": &"to_kneel",
	&"winded": &"to_winded", &"nurse": &"to_nurse", &"weary": &"to_weary", &"shiver": &"to_shiver"}
## How he stands when he is not well: out of breath, badly hurt, cold, short of sleep.
const BEARINGS: Array[StringName] = [&"winded", &"nurse", &"shiver", &"weary"]
## After so many seconds at his ease he has a look around.
const GLANCE_EVERY := Vector2(9.0, 18.0)
## Somebody who walks off is on their feet so much sooner.
const HURRY := 3.0
## The part of a movement that somebody needs who is down already: from this picture to that.
const LOW_PARTS: Dictionary[StringName, Vector2i] = {&"take": Vector2i(1, 4)}
const SETTLE_SPEED := 3.5
## Where in the cycle the feet pass each other: the first step begins there.
const FIRST_STEP := 0.30

@export var animator: DirectionalAnimator

## Right foot down at 0, left foot down at 0.5.
var phase := FIRST_STEP

var _strides: Dictionary = {}
var _hits: Dictionary = {}
## 0 upright, 1 crouching.
var _low := 0.0
## 0 at ease, 1 with the hands up.
var _guard := 0.0
var _breath := 0.0
## So long he has stood at his ease, and so long he does until he looks around.
var _ease := 0.0
var _until_glance := GLANCE_EVERY.y
var _gait := 0
var _pivot_time := 0.0
var _was_walking := false
## A short movement between two others, and how far it is.
var _clip: StringName = &""
var _clip_time := 0.0
var _clip_seconds := 0.0
## A hand put to something: the movement, how far it is, and where it ends.
var _gesture: StringName = &""
var _gesture_frame := 0.0
var _gesture_end := 0.0
## What the body stays in, and how far it has got into it, 0 to 1.
var _posture: StringName = &""
var _into := 0.0
var _posture_time := 0.0
## Where on the furniture the body is drawn, from where it stands.
var _seat := Vector2.ZERO
var _perch := Vector2.ZERO
## What is shown while being hit or dodging, set when it begins.
var _reaction: StringName = &"hurt"

@onready var _player: Player = get_parent()


func _ready() -> void:
	_strides = animator.sprite_frames.get_meta(&"strides", {})
	_hits = animator.sprite_frames.get_meta(&"hits", {})


func update(delta: float) -> void:
	_ease = _ease + delta if animator.action in [&"idle", &"glance"] else 0.0
	var calm := _player.practice.get_calm()
	_breath += delta * lerpf(PANTING, 1.0, _player.stamina.current / _player.stamina.maximum) * lerpf(1.0, lerpf(NERVOUS, SETTLED, calm), _guard)
	_low = move_toward(_low, float(_player.is_crouching and not _is_upright(_posture)), delta / CROUCH_SECONDS)
	_guard = move_toward(_guard, float(_player.is_on_guard()), delta / lerpf(GUARD_SECONDS, PRACTISED_GUARD_SECONDS, calm))
	var is_walking := _player.interaction.is_walking() if _player.state == Player.State.INTERACT else _player.state == Player.State.MOVE and not _player.get_wanted_move().is_zero_approx()
	_advance_posture(is_walking, delta)
	_advance_gesture(is_walking, delta)
	match _player.state:
		Player.State.MOVE, Player.State.INTERACT:
			if not _gesture.is_empty():
				_show(_gesture, int(_gesture_frame))
			elif not _posture.is_empty():
				_show_posture()
			else:
				_show_moving(is_walking, delta)
		Player.State.ATTACK, Player.State.SHOVE:
			var action := _player.strikes.action
			_guard = 1.0
			_show(action, _player.strikes.get_frame(_hits.get(action, 1), _count(action)))
		Player.State.HURT:
			_guard = 1.0
			_show_share(_reaction, _player.get_state_time() / _player.get_hurt_seconds())
		Player.State.DODGE:
			_show_share(_reaction, _player.get_state_time() / _player.config.dodge_time)
		Player.State.REST:
			_show_posture()
	_was_walking = is_walking


## A movement of the hand. Returns the seconds until it is there.
func gesture(action: StringName) -> float:
	var part: Vector2i = LOW_PARTS.get(action, Vector2i(0, _count(action))) if _player.is_crouching else Vector2i(0, _count(action))
	_gesture = action
	_gesture_frame = part.x
	_gesture_end = part.y
	_clip = &""
	return (float(_hits.get(action, 1)) - part.x) / animator.get_fps(action)


func is_gesturing() -> bool:
	return not _gesture.is_empty()


func get_lead_seconds(posture: StringName) -> float:
	var lead := LEADS[posture]
	return _count(lead) / animator.get_fps(lead)


## Sits down `offset` pixels from where the feet are, or lies there `lift_px` above the floor.
func settle(offset: Vector2, lift_px: float) -> void:
	_seat = offset - Vector2(0, lift_px)


## High above the place where the feet are for the world, at once. 0 = back on the ground.
func perch(lift_px: float) -> void:
	_perch = Vector2(0, -lift_px)
	animator.position = _perch
	(_player.get_node(^"Shadow") as CanvasItem).visible = lift_px <= 0.0


## Thrown back, or forward by somebody from behind. `angle` is that of the attacker, seen
## from where the survivor looks.
func react(angle: float) -> void:
	_reaction = &"hurt" if absf(angle) < PI * 0.6 else &"hurt_back"
	_clip = &""


## `angle` is the way it goes, seen from where the survivor looks.
func dodge(angle: float) -> void:
	_reaction = &"dodge" if absf(angle) <= PI * 0.3 else &"backstep" if absf(angle) >= PI * 0.7 else &"sidestep_r" if angle > 0.0 else &"sidestep_l"
	_clip = &""


func die() -> void:
	_clip = &""
	animator.trigger(&"death", _player.facing)


func _advance_gesture(is_walking: bool, delta: float) -> void:
	if _gesture.is_empty():
		return
	_gesture_frame += delta * animator.get_fps(_gesture)
	if is_walking or not _player.is_free() or _player.is_on_guard() or _gesture_frame >= _gesture_end:
		_gesture = &""


func _advance_posture(is_walking: bool, delta: float) -> void:
	var wanted := _player.get_posture() if not is_walking else &""
	if wanted.is_empty() and not is_walking:
		wanted = _get_bearing()
	if _posture in BEARINGS and wanted != _posture and (_posture == &"winded" or wanted in BEARINGS):
		wanted = &""                            # straightens up first
	if not wanted.is_empty() and wanted != _posture:
		var is_down := _player.is_crouching or _posture in [&"search_low", &"kneel", &"use_low"]
		_into = 1.0 if _posture == &"kneel" and wanted in [&"embrace", &"nestle"] else 0.5 if is_down and LEADS[wanted] == &"to_kneel" else 0.0
		_posture = wanted
		_posture_time = 0.0
	_posture_time += delta
	if not _posture.is_empty() and not (_low > 0.0 and _is_upright(_posture)):
		_into = move_toward(_into, float(wanted == _posture), delta / get_lead_seconds(_posture) * (HURRY if is_walking else 1.0))
		var is_done := wanted != _posture and _into <= (0.5 if _player.is_crouching and not _is_upright(_posture) else 0.0)      # stays down
		if is_done or not (_player.is_free() or _player.state == Player.State.REST):
			_into = 0.0
			_posture = &""
	var is_resting := _player.state == Player.State.REST
	animator.position = animator.position.move_toward(_seat if is_resting else _perch, delta * SETTLE_SPEED * Iso.PX_PER_M)
	animator.z_index = 1 if is_resting and _posture == &"lie" else 0         # on the blanket, whichever side it was from


func _show_posture() -> void:
	if _posture.is_empty():
		_show_standing()
	elif _low > 0.0 and _is_upright(_posture):
		_show_share(&"crouch", _low)
	elif _into < 1.0:
		_show_share(LEADS[_posture], _into)
	else:
		_loop(_posture, _breath if _posture in BEARINGS else _posture_time)


## What standing still looks like for somebody who is not well. Only when he is at ease.
func _get_bearing() -> StringName:
	if _player.state != Player.State.MOVE or _player.is_crouching or _low > 0.0 or _guard > 0.0 or not _clip.is_empty() \
			or _player.ground_velocity.length() >= MOVING or _player.motion.get_turn_left() > PIVOT_ANGLE:
		return &""
	if _player.stamina.is_exhausted:
		return &"winded"
	if _player.is_limping():
		return &"nurse"
	if _player.body_temperature.stage != BodyTemperatureComponent.Stage.WARM:
		return &"shiver"
	return &"weary" if _player.rest.stage != RestComponent.Stage.RESTED else &""


## One has to get up for it.
func _is_upright(posture: StringName) -> bool:
	return not posture.is_empty() and LEADS[posture] != &"to_kneel"


func _show_moving(is_walking: bool, delta: float) -> void:
	var speed := _player.ground_velocity.length()
	var is_turning := speed < 0.5 and _low <= 0.0 and _guard <= 0.0 and _player.motion.get_turn_left() > PIVOT_ANGLE
	_pivot_time = _pivot_time + delta if is_turning else 0.0
	_choose_clip(is_walking, speed)
	if is_turning:
		_show(&"pivot", int(_pivot_time * PIVOT_FPS) % _count(&"pivot"))
	elif _clip != &"":
		_clip_time += delta
		_show_share(_clip, _clip_time / _clip_seconds)
		if _clip_time >= _clip_seconds:
			_clip = &""
	elif speed < MOVING:
		_show_standing()
	else:
		_show_gait(speed, delta)


## Begins or drops the short movements between standing and going.
func _choose_clip(is_walking: bool, speed: float) -> void:
	if _low > 0.0 or _guard > 0.0:
		_clip = &""
	elif _player.motion.is_planting:
		if _clip != &"brake":
			_begin(&"brake", BRAKE_SECONDS)
	elif is_walking and not _was_walking and speed < 0.5:
		phase = FIRST_STEP if phase < 0.5 else FIRST_STEP + 0.5          # not always the same foot
		_begin(&"start", START_SECONDS)
	elif is_walking and (_clip != &"start" or speed > STOP_ABOVE):
		_clip = &""
	elif not is_walking and _was_walking and speed > STOP_ABOVE:
		_begin(&"brake" if speed > BRAKE_ABOVE else &"stop_r" if phase < 0.5 else &"stop_l", BRAKE_SECONDS if speed > BRAKE_ABOVE else STOP_SECONDS)
	elif not is_walking and _clip == &"start":
		_clip = &""


func _begin(clip: StringName, duration: float) -> void:
	_clip = clip
	_clip_time = 0.0
	_clip_seconds = duration


func _show_standing() -> void:
	var stance := _get_stance()
	if _low >= 1.0:
		_loop(&"crouch_idle", _breath)
	elif _low > 0.0:
		_show_share(&"crouch", _low)
	elif _guard >= 1.0:
		_loop(stance, _breath)
	elif _guard > 0.0:
		_show_share(StringName("lower_" + stance), 1.0 - _guard)
	else:
		_show_ease()


func _show_gait(speed: float, delta: float) -> void:
	var gait := _get_gait(speed)
	var before := floori(phase * 2.0)
	phase = fposmod(phase + speed * delta / float(_strides.get(gait, 1.0)), 1.0)
	_show(gait, int(phase * _count(gait)))
	if floori(phase * 2.0) != before:
		stepped.emit()


func _get_gait(speed: float) -> StringName:
	while speed > GAIT_UP_TO[_gait] + GAIT_SLACK:
		_gait += 1
	while _gait > 0 and speed < GAIT_UP_TO[_gait - 1] - GAIT_SLACK:
		_gait -= 1
	if _low > 0.67:
		return &"crouch_walk"
	if _low > 0.33:
		return &"stoop_walk"
	if _guard > 0.5 and _gait <= 1:
		return StringName(_get_stance() + "_walk")
	return &"limp" if _player.is_limping() and _gait <= 1 else GAITS[_gait]


func _get_stance() -> String:
	var weapon := _player.melee.get_weapon()
	return weapon.stance if weapon != null else PlayerStrikes.JAB.stance


func _loop(action: StringName, time: float) -> void:
	_show(action, int(time * animator.get_fps(action)) % _count(action))


func _show_ease() -> void:
	var share := (_ease - _until_glance) * animator.get_fps(&"glance") / _count(&"glance")
	if share >= 1.0:
		_ease = 0.0
		_until_glance = randf_range(GLANCE_EVERY.x, GLANCE_EVERY.y)
	if share > 0.0 and share < 1.0:
		_show_share(&"glance", share)
	else:
		_loop(&"idle", _breath)


func _show_share(action: StringName, share: float) -> void:
	_show(action, clampi(floori(share * _count(action)), 0, _count(action) - 1))


func _show(action: StringName, frame: int) -> void:
	animator.pose(action, _player.facing, frame)


func _count(action: StringName) -> int:
	return animator.get_length(action)
