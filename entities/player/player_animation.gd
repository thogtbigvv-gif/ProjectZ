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
## A larger turn than this on the spot takes steps.
const PIVOT_ANGLE := deg_to_rad(50.0)
const PIVOT_FPS := 14.0
## How much faster the chest goes when out of breath.
const PANTING := 2.4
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
var _gait := 0
var _pivot_time := 0.0
var _was_walking := false
## A short movement between two others, and how far it is.
var _clip: StringName = &""
var _clip_time := 0.0
var _clip_seconds := 0.0
## What is shown while being hit or dodging, set when it begins.
var _reaction: StringName = &"hurt"

@onready var _player: Player = get_parent()


func _ready() -> void:
	_strides = animator.sprite_frames.get_meta(&"strides", {})
	_hits = animator.sprite_frames.get_meta(&"hits", {})


func update(delta: float) -> void:
	_breath += delta * lerpf(PANTING, 1.0, _player.stamina.current / _player.stamina.maximum)
	_low = move_toward(_low, float(_player.is_crouching), delta / CROUCH_SECONDS)
	_guard = move_toward(_guard, float(_player.is_on_guard()), delta / GUARD_SECONDS)
	var is_walking := _player.state == Player.State.MOVE and not _player.input.get_move().is_zero_approx()
	match _player.state:
		Player.State.MOVE:
			_show_moving(is_walking, delta)
		Player.State.ATTACK, Player.State.SHOVE:
			var action := _player.strikes.action
			_guard = 1.0
			_show(action, _player.strikes.get_frame(_hits.get(action, 1), _count(action)))
		Player.State.HURT:
			_guard = 1.0
			_show_share(_reaction, _player.get_state_time() / _player.config.hurt_time)
		Player.State.DODGE:
			_show_share(_reaction, _player.get_state_time() / _player.config.dodge_time)
		Player.State.REST:
			_loop(&"idle", _breath)
	_was_walking = is_walking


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
		_loop(&"idle", _breath)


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
	return GAITS[_gait]


func _get_stance() -> String:
	var weapon := _player.melee.get_weapon()
	return weapon.stance if weapon != null else PlayerStrikes.JAB.stance


func _loop(action: StringName, time: float) -> void:
	_show(action, int(time * animator.get_fps(action)) % _count(action))


func _show_share(action: StringName, share: float) -> void:
	_show(action, clampi(floori(share * _count(action)), 0, _count(action) - 1))


func _show(action: StringName, frame: int) -> void:
	animator.pose(action, _player.facing, frame)


func _count(action: StringName) -> int:
	return animator.get_length(action)
