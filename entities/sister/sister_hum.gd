class_name SisterHum
extends Node
## She hums to herself while she draws or sweeps, if she is well. Nobody has to look for it:
## whoever does not hear it any more knows that something is wrong.

const SOUND := &"hum"
const JOY_ABOVE := 58.0
const FEAR_BELOW := 30.0
## Things that one does with half a mind.
const WHILE: Array[StringName] = [&"draw", &"play", &"sweep", &"help", &"warm_up", &"look_at_photos"]
## Seconds between two tunes.
const PAUSE := Vector2(35.0, 95.0)

var _left := 20.0

@onready var _sister: Sister = get_parent()


func _ready() -> void:
	await _sister.ready
	_sister.senses.startled.connect(func(_reason: StringName) -> void: stop())
	_sister.mind.finished.connect(func(_activity: SisterActivity) -> void: stop())


func _process(delta: float) -> void:
	_left -= delta
	if _left > 0.0:
		return
	_left = randf_range(PAUSE.x, PAUSE.y)
	if is_in_the_mood():
		Sounds.play(SOUND, _sister.global_position, _sister, 0.0)


func is_in_the_mood() -> bool:
	var mind := _sister.mind
	var needs := _sister.needs
	return mind.phase == SisterMind.Phase.DO and mind.activity.id in WHILE and needs.joy > JOY_ABOVE and needs.fear < FEAR_BELOW and _sister.bearing.is_empty() and not _sister.senses.has_intruder


func stop() -> void:
	Sounds.hush(SOUND)
	_left = maxf(_left, PAUSE.x)
