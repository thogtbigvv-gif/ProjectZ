class_name ZombieVoice
extends RefCounted
## Groans, growls and dragging feet, so that the player can hear them coming. None of it
## goes to NoiseBus: only the growl at the sight of prey means something to the others, see
## Zombie.call_others().

const STEP_RANGE_M := 10.0
## Seconds between two groans at the sight of something it cannot make out.
const WONDER_GAP := 8.0

var _zombie: Zombie
var _next_groan := 0.0
var _walked := 0.0
var _until_wonder := 0.0


func _init(zombie: Zombie) -> void:
	_zombie = zombie
	_next_groan = zombie.rng.randf_range(1.0, zombie.config.groan_gap_max)


func say(sound: StringName) -> void:
	Sounds.play(sound, _zombie.global_position, _zombie, 0.0)


func think(elapsed: float) -> void:
	_next_groan -= elapsed
	_until_wonder -= elapsed
	if _next_groan <= 0.0:
		var hunting := _zombie.state_id in Zombie.HUNTING
		_next_groan = _zombie.rng.randf_range(_zombie.config.groan_gap_min, _zombie.config.groan_gap_max) * (0.33 if hunting else 1.0)
		say(_zombie.config.growl_sound if hunting else _zombie.config.groan_sound)


## A groan the moment somebody catches its eye, before it is sure.
func wonder() -> void:
	if _until_wonder <= 0.0:
		_until_wonder = WONDER_GAP
		say(_zombie.config.groan_sound)


func on_state_changed(from: StringName, to: StringName) -> void:
	if to == &"attack":
		say(_zombie.config.attack_sound)
	elif to == &"chase" and from not in Zombie.HUNTING:
		say(_zombie.config.growl_sound)


## Call every physics frame with the distance covered. True if that was a step.
func walk(metres: float) -> bool:
	_walked += metres
	if _walked < _zombie.config.step_length:
		return false
	_walked = 0.0
	if Sounds.is_audible(_zombie.global_position, STEP_RANGE_M):
		Sounds.play(District.floor_at(_zombie).step_sound, _zombie.global_position, _zombie, 0.0, _zombie.config.step_loudness_db)
	return true
