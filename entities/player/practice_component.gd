class_name PracticeComponent
extends Node
## How much of what he has learned about fighting his body has at hand just now. SkillsComponent
## knows what he can do; this knows that he is cold, out of breath, hurt, or surrounded, and that
## nothing of it comes out the same then. It also keeps an eye on whoever is closest, and
## notices when a fight is over, because every one he gets out of teaches him something.
##
## A beginner loses nothing by it: what is not there cannot fail him.

## From these levels of fighting on ...
const LINKS_AT := 1                ## ... a second blow comes straight out of the first,
const WATCHES_AT := 1              ## he does not take his eyes off them,
const RAISES_AT := 2               ## his hands are up before it begins,
const LINKS_MORE_AT := 3           ## and a third blow follows the second.
## However bad things are, so much of it is left.
const LEAST_FORM := 0.3
## Below this form he manages one blow less in a row.
const CLUMSY_BELOW := 0.6
const WATCH_M := 4.0
const RAISE_M := 3.5
## The hands stay up so long after the last look.
const RAISE_SECONDS := 0.6
## So many within `CROWD_M` are no trouble for a beginner, one more for every two levels.
const CROWD_M := 5.0
const CALM_WITH := 1
const NERVES := 0.12
const WORST_NERVES := 0.5
const LOOK_SECONDS := 0.15
## Somebody who was this close and after him, and then nobody for so long: he got out of it.
const CLOSE_M := 4.0
const AWAY_M := 9.0
const OVER_SECONDS := 8.0
## The next one counts after so many real seconds: one hour of the game.
const FACED_EVERY := 150.0
## A blow that hits the air because he has just stepped aside leaves an opening for so long.
const EVADE_SECONDS := 0.7
const OPENING_SECONDS := 1.5

## Why it does not go as it should, as translation keys.
const REASONS: Dictionary[StringName, String] = {&"breath": "FORM_BREATH", &"cold": "FORM_COLD", &"tired": "FORM_TIRED", &"hurt": "FORM_HURT", &"crowd": "FORM_CROWD"}

## Whom he keeps his eyes on, or null.
var watched: Zombie = null

var _hunters := 0
var _look_in := 0.0
var _is_faced := false
var _quiet := 0.0
var _faced_in := 0.0
var _since_dodge := INF
var _opening_left := 0.0

@onready var _player: Player = get_parent()


func _physics_process(delta: float) -> void:
	_since_dodge += delta
	_opening_left = maxf(_opening_left - delta, 0.0)
	_faced_in = maxf(_faced_in - delta, 0.0)
	_quiet += delta
	_look_in -= delta
	if _look_in > 0.0 or not _player.is_alive():
		return
	_look_in = LOOK_SECONDS
	_look_around()
	if _can_raise():
		_player.raise_guard(RAISE_SECONDS)


## What `effect` is worth in the state he is in.
func get_bonus(effect: StringName) -> float:
	return _player.skills.get_bonus(effect) * get_form()


## The same, to multiply with.
func get_factor(effect: StringName) -> float:
	return maxf(1.0 + get_bonus(effect), 0.0)


## 1 when nothing is in his way, never less than LEAST_FORM.
func get_form() -> float:
	var form := 1.0
	for factor: float in _get_troubles().values():
		form *= factor
	return maxf(form, LEAST_FORM)


## What keeps him from doing what he can, the worst first. Keys of REASONS.
func get_reasons() -> Array[StringName]:
	var troubles := _get_troubles()
	var result: Array[StringName] = []
	result.assign(troubles.keys().filter(func(reason: StringName) -> bool: return troubles[reason] < 0.95))
	result.sort_custom(func(a: StringName, b: StringName) -> bool: return troubles[a] < troubles[b])
	return result


## So many blows may follow straight out of the first.
func get_links() -> int:
	var level := _player.skills.get_level(&"fight")
	var links := int(level >= LINKS_AT) + int(level >= LINKS_MORE_AT)
	return maxi(links - int(get_form() < CLUMSY_BELOW), 0)


## How far he has come from the one who shut his eyes: 0 to 1.
func get_calm() -> float:
	return _player.skills.get_growth(&"fight") * get_form()


func on_dodged() -> void:
	_since_dodge = 0.0


## Somebody has lunged at him and was too late.
func on_missed(_by: Zombie) -> void:
	if _since_dodge > EVADE_SECONDS:
		return
	_opening_left = OPENING_SECONDS
	_since_dodge = INF                         # once for every dodge
	_player.deeds.add(&"evade")


## What the next blow gains by it. It is gone with the blow.
func take_opening() -> float:
	var bonus := get_bonus(&"counter") if _opening_left > 0.0 else 0.0
	_opening_left = 0.0
	return bonus


func _look_around() -> void:
	watched = null
	_hunters = 0
	var closest := INF
	for zombie: Zombie in get_tree().get_nodes_in_group(&"zombies"):
		if zombie.state_id not in Zombie.HUNTING:
			continue
		var distance := Iso.distance(_player.global_position, zombie.global_position)
		_hunters += int(distance < CROWD_M)
		if distance < closest:
			closest = distance
			watched = zombie
	_is_faced = _is_faced or closest < CLOSE_M
	if closest <= AWAY_M:
		_quiet = 0.0
	if _is_faced and _quiet >= OVER_SECONDS:
		_is_faced = false
		if _faced_in <= 0.0:
			_faced_in = FACED_EVERY
			_player.deeds.add(&"faced")
	if closest > WATCH_M or _player.skills.get_level(&"fight") < WATCHES_AT:
		watched = null


## Only if the hands are free.
func _can_raise() -> bool:
	return watched != null and _player.skills.get_level(&"fight") >= RAISES_AT and _player.state == Player.State.MOVE and _player.get_work_progress() < 0.0 \
			and not _player.animation.is_gesturing() and Iso.distance(_player.global_position, watched.global_position) < RAISE_M


## Reason -> what is left because of it.
func _get_troubles() -> Dictionary[StringName, float]:
	var nerves := maxi(_hunters - CALM_WITH - _player.skills.get_level(&"fight") / 2, 0)
	var health := _player.health.current / _player.health.maximum
	return {
		&"breath": lerpf(0.6, 1.0, clampf(_player.stamina.current / _player.stamina.maximum / Damage.SLOW_BELOW, 0.0, 1.0)),
		&"cold": 1.0 if _player.body_temperature.stage == BodyTemperatureComponent.Stage.WARM else 0.85 if _player.body_temperature.stage == BodyTemperatureComponent.Stage.CHILLED else 0.65,
		&"tired": 1.0 if _player.rest.stage == RestComponent.Stage.RESTED else 0.65 if _player.rest.stage == RestComponent.Stage.WORN_OUT else 0.85,
		&"hurt": lerpf(0.6, 1.0, clampf(health / 0.6, 0.0, 1.0)),
		&"crowd": maxf(1.0 - NERVES * nerves, WORST_NERVES)}
