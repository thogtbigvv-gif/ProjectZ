class_name SisterLookout
extends Node
## What she sees from the window while she keeps watch. She knows no more than what can be seen
## through that glass, and goes to the other window every now and then.

## `number` of them can be seen, one more than she has told. `side` is where, see SIDES.
signal spotted(number: int, side: StringName)

const LOOK_SECONDS := 0.7
## Those she has told about are not told again within this time.
const TOLD_SECONDS := 45.0
const NEAR_WINDOW_M := 1.4
## Around the house, by the ground axis that points there: the road, the woodpile at the front door, the swing, the back.
const SIDES: Dictionary[StringName, Vector2] = {&"road": Vector2(0, -1), &"woodpile": Vector2(1, 0), &"swing": Vector2(0, 1), &"back": Vector2(-1, 0)}

var _look_left := 0.0
var _time := 0.0
var _told: Dictionary[int, float] = {}

@onready var _sister: Sister = get_parent()


func is_watching() -> bool:
	return _sister.mind.phase == SisterMind.Phase.DO and _sister.mind.activity.id == &"watch"


func _physics_process(delta: float) -> void:
	_time += delta
	_look_left -= delta
	if _look_left <= 0.0:
		_look_left = LOOK_SECONDS
		if is_watching():
			look()


func look() -> void:
	var view := find_window()
	if view == null:
		return
	var seen := view.find_in_view(_sister.global_position)
	var news: Array[Zombie] = []
	for zombie in seen:
		var id := zombie.get_instance_id()
		if not _told.has(id) or _time - _told[id] > TOLD_SECONDS:
			news.append(zombie)
		_told[id] = _time if _told.has(id) and _time - _told[id] <= TOLD_SECONDS else _told.get(id, _time)
	if news.is_empty():
		return
	for zombie in news:
		_told[zombie.get_instance_id()] = _time
	spotted.emit(seen.size(), get_side(news[0].global_position))


## The window she stands at.
func find_window() -> WindowView:
	for pane in _sister.home.get_windows():
		for child in pane.get_children():
			if child is WindowView and Iso.distance((child as WindowView).global_position, _sister.global_position) < NEAR_WINDOW_M:
				return child
	return null


func get_side(point: Vector2) -> StringName:
	var footprint := Vector2(_sister.home.building.footprint)
	var tile := Iso.screen_to_tile(point - _sister.home.building.global_position) - footprint * 0.5
	var best := &"road"
	for side in SIDES:
		if (tile / footprint).dot(SIDES[side]) > (tile / footprint).dot(SIDES[best]):
			best = side
	return best
