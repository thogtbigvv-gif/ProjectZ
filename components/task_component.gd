class_name TaskComponent
extends Node
## Work with both hands that takes a moment: searching a cupboard, prying open a door.
## Whoever starts it says what happens at the end. Walking away interrupts it.

signal started(name_key: String)
signal ended(completed: bool)

## Further than this from where it began counts as walking away.
const LEAVE_M := 0.45

## 0..1 while something is being done.
var progress := 0.0
## What the body looks like meanwhile, see PlayerAnimation.
var posture: StringName = &""

var _is_busy := false
var _seconds := 0.0
var _work: Callable
var _begun_at := Vector2.ZERO
var _sound: StringName
var _sound_gap := 0.0
var _sound_left := 0.0

@onready var _body: Node2D = get_parent()


func is_busy() -> bool:
	return _is_busy


## Calls `work` after `seconds`. `sound` is heard at once and then every `sound_gap` seconds.
func start(name_key: String, seconds: float, work: Callable, sound := &"", sound_gap := INF, new_posture := &"work") -> bool:
	if _is_busy:
		return false
	_is_busy = true
	posture = new_posture
	_seconds = seconds
	_work = work
	_begun_at = _body.global_position
	_sound = sound
	_sound_gap = sound_gap
	_sound_left = 0.0
	progress = 0.0
	started.emit(name_key)
	return true


func cancel() -> void:
	if _is_busy:
		_is_busy = false
		ended.emit(false)


func _physics_process(delta: float) -> void:
	if not _is_busy:
		return
	if not _work.is_valid() or Iso.distance(_begun_at, _body.global_position) > LEAVE_M:
		cancel()
		return
	_sound_left -= delta
	if _sound_left <= 0.0 and not _sound.is_empty():
		_sound_left = _sound_gap
		Sounds.play(_sound, _body.global_position, _body)
	progress += delta / _seconds
	if progress >= 1.0:
		_is_busy = false
		_work.call()
		ended.emit(true)
