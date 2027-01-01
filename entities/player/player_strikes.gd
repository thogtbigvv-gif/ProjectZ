class_name PlayerStrikes
extends Node
## Punches, shoves and blows with what is in the hand: the wind-up, the moment one lands, and
## the way back. One clock drives all of it and the animation too (see get_frame), so what is
## seen and what is hit cannot drift apart. Who is hit, and how hard, is up to MeleeComponent.

enum Kind { WEAPON, PUNCH, SHOVE }

const JAB := preload("res://data/combat/jab.tres")
const CROSS := preload("res://data/combat/cross.tres")
const HOOK := preload("res://data/combat/hook.tres")
const PUNCHES: Array[WeaponProperties] = [JAB, CROSS, HOOK]
## On the way back from a blow: here it turns into the next one, if there is one.
const LINK_AT := 0.5
## What comes out of the swing before has less behind it, costs less, and is on its way sooner.
const LINK_POWER := 0.85
const LINK_TIME := 1.1
## The moment in which a blow that lands stands still.
const IMPACT_SECONDS := 0.05
## A fist makes less wind than an axe.
const FIST_WIND_DB := -8.0
## Without aiming, somebody a little out of reach is still worth turning to.
const AIM_REACH := 1.3

@export var config: PlayerConfig
@export var melee: MeleeComponent
@export var stamina: StaminaComponent
## Null for whoever learns nothing.
@export var practice: PracticeComponent

var kind := Kind.SHOVE
## Which movement it is, as an action of the survivor's sheet.
var action: StringName = &"shove"
## Ground direction in which it lands, fixed when it begins.
var direction := Vector2.DOWN
var has_landed := false
## How many blows came straight out of one another before this one.
var link := 0

var _weapon: WeaponProperties
var _time := 0.0
var _hit_time := 0.0
var _total_time := 0.0
var _impact_left := 0.0
var _follow_up_left := 0.0
var _power := 1.0

@onready var _body: Node2D = get_parent()


func _ready() -> void:
	melee.struck.connect(func(targets: int, _is_critical: bool) -> void:
		if targets > 0:
			_impact_left = IMPACT_SECONDS)


func _physics_process(delta: float) -> void:
	_follow_up_left -= delta


## Starts one. `aim` is a ground direction; zero means the closest threat, or else `ahead`.
## Returns whether there was the strength for it. `is_linked`: out of the last one, see can_link().
func begin(new_kind: Kind, aim: Vector2, ahead: Vector2, is_linked := false) -> bool:
	var number := link + 1 if is_linked else 0
	var is_second := new_kind == Kind.PUNCH and (number == 1 or not is_linked and _follow_up_left > 0.0)
	var weapon: WeaponProperties = null
	match new_kind:
		Kind.WEAPON:
			weapon = melee.get_weapon()
		Kind.PUNCH:
			weapon = PUNCHES[number] if is_linked else CROSS if is_second else JAB
	var cost := (weapon.stamina if weapon != null else config.shove_stamina) * (melee.skills.get_factor(&"effort") if melee.skills != null else 1.0) \
			* (LINK_POWER if is_linked else 1.0)
	if not stamina.demand(cost):
		return false
	# Tired arms are slow: the whole movement stretches, wind-up and all.
	var slowness := Damage.swing_time_factor(stamina.current / stamina.maximum)
	stamina.spend(cost)
	kind = new_kind
	_weapon = weapon
	link = number if is_linked else int(is_second)
	var is_return := is_linked and new_kind == Kind.WEAPON
	action = &"shove" if weapon == null else weapon.link if is_return and number % 2 == 1 else weapon.blow
	_power = LINK_POWER if is_return else 1.0
	var recovery := practice.get_factor(&"recovery") if practice != null else 1.0
	_hit_time = (weapon.hit_time if weapon != null else config.shove_hit_time) * slowness * (LINK_TIME * recovery if is_linked else 1.0)
	_total_time = _hit_time + (weapon.total_time - weapon.hit_time if weapon != null else config.shove_total_time - config.shove_hit_time) * slowness * recovery
	_time = 0.0
	_impact_left = 0.0
	has_landed = false
	_follow_up_left = _total_time + config.follow_up_time if new_kind == Kind.PUNCH and link == 0 else 0.0
	direction = aim.normalized() if not aim.is_zero_approx() else _find_threat(weapon.reach if weapon != null else config.shove_reach, ahead)
	if weapon != null:
		melee.swing(FIST_WIND_DB if new_kind == Kind.PUNCH else 0.0)
	return true


## Returns whether it is still going on.
func advance(delta: float) -> bool:
	if _impact_left > 0.0:
		_impact_left -= delta
		return true
	_time += delta
	if not has_landed and _time >= _hit_time:
		has_landed = true
		_land()
	return _time < _total_time


## Far enough on the way back to walk off.
func can_walk_on() -> bool:
	return has_landed and _impact_left <= 0.0 and _time >= lerpf(_hit_time, _total_time, config.recovered_at)


## Whether the next blow can come straight out of this one: that takes practice, and a weapon
## that can be turned round in the air. Every blow costs its strength all the same.
func can_link() -> bool:
	if practice == null or kind == Kind.SHOVE or not has_landed or _impact_left > 0.0 or _time < lerpf(_hit_time, _total_time, LINK_AT):
		return false
	if link >= practice.get_links():
		return false
	return link + 1 < PUNCHES.size() if kind == Kind.PUNCH else melee.get_weapon() == _weapon and not _weapon.link.is_empty()


func get_time_left() -> float:
	return maxf(_total_time - _time, 0.0)


## The frame to show, of `count` frames of which `hit` is the one that lands.
func get_frame(hit: int, count: int) -> int:
	if not has_landed:
		return clampi(floori(_time / _hit_time * hit), 0, hit - 1)
	return clampi(hit + floori((_time - _hit_time) / (_total_time - _hit_time) * (count - hit)), hit, count - 1)


func _land() -> void:
	match kind:
		Kind.WEAPON:
			if melee.get_weapon() == _weapon:          # it may have been put away in mid-swing
				melee.strike(direction, null, _power, action == _weapon.link)
		Kind.PUNCH:
			melee.strike(direction, _weapon)
		Kind.SHOVE:
			melee.shove(direction, config)


func _find_threat(reach_m: float, ahead: Vector2) -> Vector2:
	var threat := melee.find_threat(reach_m * AIM_REACH)
	return Iso.direction(_body.global_position, threat.global_position) if threat != null else ahead
