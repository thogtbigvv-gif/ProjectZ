class_name SisterCompany
extends Node
## Her brother, as far as she wants to be with him: whether he is there, whether he stays where
## he is, and where there is room beside him. What she does with it is up to SisterMind.

## He looks in through a window from outside.
signal brother_looked_in

const LOOK_SECONDS := 0.5
## Somebody who moves less than this has settled down somewhere.
const STAY_M := 0.9
## So far beside him she stands or sits.
const BESIDE_M := 0.85
## If he is further away than this he has gone, and she no longer keeps him company.
const GONE_M := 2.4
const STOVE_M := 1.4
const FREE_M := 0.12
## How much faster work goes if there is somebody to hold the lamp and hand him the nails.
const HELPED := 0.8
const HELP_M := 1.6

## Seconds since he came to where he is, 0 if he is not in the house.
var stays_for := 0.0

var _place: ActivitySpot
var _stood_at := Vector2.INF
var _look_left := 0.0
var _was_peeking := false

@onready var _sister: Sister = get_parent()


## 1, or less if she is there to help him.
static func get_work_factor(player: Player) -> float:
	var sister := Sister.find(player)
	return HELPED if sister != null and sister.company.is_helping() else 1.0


func _physics_process(delta: float) -> void:
	_look_left -= delta
	if _look_left <= 0.0:
		_look_left += LOOK_SECONDS
		look_around(LOOK_SECONDS)


func look_around(seconds: float) -> void:
	var brother := _sister.get_brother()
	if brother == null or _sister.home == null:
		return
	if not is_here():
		stays_for = 0.0
		_stood_at = Vector2.INF
	elif _stood_at == Vector2.INF or Iso.distance(_stood_at, brother.global_position) > STAY_M:
		stays_for = 0.0
		_stood_at = brother.global_position
	else:
		stays_for += seconds
	var is_peeking := not is_here() and _sister.home.building.is_peeked
	if is_peeking and not _was_peeking:
		brother_looked_in.emit()
	_was_peeking = is_peeking


func is_here() -> bool:
	var brother := _sister.get_brother()
	return brother != null and brother.is_alive() and _sister.home != null and _sister.home.is_inside(brother.global_position)


## He sits or lies somewhere.
func is_he_resting() -> bool:
	return is_here() and _sister.get_brother().state == Player.State.REST


## What he is doing, for those who want to say something about it.
func get_his_work() -> String:
	var brother := _sister.get_brother()
	if brother == null:
		return ""
	match brother.get_posture():
		&"work", &"pry": return "work"
		&"eat", &"drink", &"use_low": return "eat"
		&"search", &"search_low": return "search"
		&"treat": return "treat"
		&"sit", &"lie": return "rest"
	var stove := _sister.home.get_stove()
	return "stove" if stove != null and Iso.distance(stove.global_position, brother.global_position) < STOVE_M else ""


## He went on while she was with him or on the way.
func has_he_gone() -> bool:
	return not is_here() or (_place != null and Iso.distance(_place.global_position, _sister.get_brother().global_position) > GONE_M)


## She stands beside him and has nothing else to do.
func is_helping() -> bool:
	var mind := _sister.mind
	return mind.phase == SisterMind.Phase.DO and mind.activity.is_with_him() and is_here() and Iso.distance(_sister.global_position, _sister.get_brother().global_position) < HELP_M


## Room beside him, as near to her as possible and turned to him.
func get_place() -> ActivitySpot:
	if _place == null:
		_place = ActivitySpot.new()
		_place.id = &"him"
		_place.name = "BesideHim"
		_sister.home.building.add_child(_place)
	var brother := _sister.get_brother()
	if not is_here():
		_place.global_position = _sister.home.get_centre()
		return _place
	var best := PathFollower.nearest_walkable(_sister, brother.global_position)
	var most := -INF
	for direction in Facing.COUNT:
		var wanted := brother.global_position + Iso.to_screen(Facing.to_ground(direction) * BESIDE_M)
		var point := PathFollower.nearest_walkable(_sister, wanted)
		var gap := Iso.distance(point, wanted)
		var score := -gap * 4.0 - Iso.distance(point, _sister.global_position) * 0.25 - 2.0 * float(gap > FREE_M)
		if not _sister.home.is_inside(point) or not Reach.is_free(brother, brother.global_position, point):
			score -= 20.0
		if score > most:
			most = score
			best = point
	_place.global_position = best
	_place.facing = Facing.from_ground(Iso.direction(best, brother.global_position))
	return _place
