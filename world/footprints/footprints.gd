class_name Footprints
extends MultiMeshInstance2D
## Footprints in the snow of a district. All of them together are one node and one draw
## call: a ring of places in which the newest footprint takes that of the oldest.
##
## They wear away in game time, so they are gone after a night's sleep; falling snow fills
## them faster and a storm wipes them out. They lie below everything that stands on the
## ground, as a child of the last ground layer, which also dims them with the street.
##
## Zombies have a node of their own, so that no crowd of them wears out his trail, and so that they do
## not go after each other. One of their feet drags: whoever sees such a trail knows who made it.

const SHEET := preload("res://assets/prototype/fx/footprints.png")
const SHADER := preload("res://world/footprints/footprints.gdshader")
## Cells of the sheet: directions clockwise from east, and how deep.
const DIRECTIONS := 16
const DEPTHS := 3
## The last row of the sheet: a foot that is not lifted.
const DRAGGED := 3
## No more than this at a time, unless `most` says otherwise.
const MOST := 512
## When there are that many, the last of the trail thins out instead of being cut off.
const THINNING := 48
## Pixels from the origin of the district within which they are drawn.
const REACH := 1e5
## Slower than this nobody makes a new one.
const SLOWEST := 0.15
## Where a foot comes down, seen from the middle of the body.
const AHEAD_M := 0.42
const ASIDE_M := 0.08
## Middle, toes and heel must all be on snow.
const SOLE_M: Array[float] = [0.0, 0.13, -0.13]
## Share of its life in which a footprint tells that somebody was here only just now.
const FRESH := 0.25

## Those of the zombies.
@export var are_of_zombies := false
@export var most := MOST
## Game minutes until one is gone in calm weather.
@export var life_minutes := 90.0
## By how much more they wear in full snowfall, and on top of that when a full storm drives it.
@export var snowfall_wear := 6.0
@export var storm_wear := 8.0

var _points := PackedVector2Array()
var _directions := PackedVector2Array()
var _depths := PackedByteArray()
## Reading of `_wear` when each was made.
var _made := PackedFloat64Array()
## Goes up by 1 in the life of a footprint, whatever the weather does to it.
var _wear := 0.0
var _next := 0
var _count := 0
var _is_stale := false

@onready var _district := owner as District


func _ready() -> void:
	add_to_group(&"zombie_footprints" if are_of_zombies else &"footprints")
	_points.resize(most)
	_directions.resize(most)
	_depths.resize(most)
	_made.resize(most)
	_prepare_drawing()
	var clock := GameClock.find(self)
	if clock != null:
		clock.ticked.connect(_on_ticked)


## Those of the running game, or null, as in small tests.
static func find(node: Node) -> Footprints:
	return node.get_tree().get_first_node_in_group(&"footprints") as Footprints


static func find_of_zombies(node: Node) -> Footprints:
	return node.get_tree().get_first_node_in_group(&"zombie_footprints") as Footprints


## Somebody at `point` with that ground velocity puts a foot down. False if it leaves no
## mark: indoors, where no snow is to be seen, or because they are not going anywhere.
func tread(point: Vector2, velocity: Vector2, is_left: bool, is_running: bool) -> bool:
	if velocity.length() < SLOWEST:
		return false
	var direction := velocity.normalized()
	var foot := point + Iso.to_screen(direction * AHEAD_M + direction.orthogonal() * (ASIDE_M if is_left else -ASIDE_M))
	for along in SOLE_M:
		if not _district.is_snow_at(foot + Iso.to_screen(direction * along)):
			return false
	if District.building_at_point(self, foot) != null:
		return false
	_add(foot, direction, DRAGGED if are_of_zombies and not is_left else mini(int(is_running) + _district.get_ground(foot).print_depth, DEPTHS - 1))
	return true


## Somebody has gone along `way`, a list of points. Only where nobody `is_watched(point)`, and
## where there is snow. Returns how many footprints there are of it now, at the most `at_most`.
func lay(way: PackedVector2Array, at_most: int, is_watched: Callable) -> int:
	const STEP_M := 0.7
	const PACE := 1.3
	var made := 0
	var is_left := false
	var along := 0.0
	for i in way.size() - 1:
		var length := Iso.distance(way[i], way[i + 1])
		var direction := Iso.direction(way[i], way[i + 1])
		while along < length and made < at_most:
			var at := way[i].lerp(way[i + 1], along / length)
			if not is_watched.call(at) and tread(at, direction * PACE, is_left, false):
				made += 1
			is_left = not is_left
			along += STEP_M
		along -= length
	return made


func get_count() -> int:
	return _count


## How much is left of a footprint, from 1 to 0. Number 0 is the oldest one.
func get_strength(number: int) -> float:
	var thinning := clampf(float(number + 1 + most - _count) / THINNING, 0.0, 1.0)
	return clampf(1.0 - _get_age(number), 0.0, 1.0) * thinning


func get_point(number: int) -> Vector2:
	return _points[_slot(number)]


## Which way it points, on the ground.
func get_direction(number: int) -> Vector2:
	return _directions[_slot(number)]


## 0 for somebody walking, 1 for somebody running; 1 more in deep snow. DRAGGED for a foot that is not lifted.
func get_depth(number: int) -> int:
	return _depths[_slot(number)]


## Number of the newest one within `reach_m` of `point`, or -1 if none of them is fresh.
func find_fresh(point: Vector2, reach_m: float) -> int:
	for number in range(_count - 1, -1, -1):
		var slot := _slot(number)
		if _wear - _made[slot] > FRESH:
			break
		if Iso.to_ground(_points[slot] - point).length_squared() <= reach_m * reach_m:
			return number
	return -1


func _add(foot: Vector2, direction: Vector2, depth: int) -> void:
	if _count == most:
		_drop_oldest()
	_points[_next] = foot
	_directions[_next] = direction
	_depths[_next] = depth
	_made[_next] = _wear
	var column := posmod(roundi(direction.angle() / TAU * DIRECTIONS), DIRECTIONS)
	multimesh.set_instance_transform_2d(_next, Transform2D(0.0, to_local(foot).round()))
	multimesh.set_instance_custom_data(_next, Color(column, _depths[_next], 0.0, 0.0))
	multimesh.set_instance_color(_next, Color.WHITE)
	_next = (_next + 1) % most
	_count += 1
	_refresh(mini(_count, THINNING) if _count > most - THINNING else 0)


func _drop_oldest() -> void:
	multimesh.set_instance_transform_2d(_slot(0), Transform2D(0.0, Vector2.ZERO, 0.0, Vector2.ZERO))
	_count -= 1


func _slot(number: int) -> int:
	return posmod(_next - _count + number, most)


func _get_age(number: int) -> float:
	return _wear - _made[_slot(number)]


func _on_ticked() -> void:
	if _count == 0:
		return
	var weather := Weather.find(self)
	var harm := weather.snowfall * (snowfall_wear + storm_wear * weather.wind) if weather != null else 0.0
	_wear += GameClock.TICK_MINUTES / life_minutes * (1.0 + harm)
	while _count > 0 and _get_age(0) >= 1.0:
		_drop_oldest()
	if not _is_stale:                   # hours can pass in one frame; they are drawn once
		_is_stale = true
		_refresh_all.call_deferred()


func _refresh_all() -> void:
	_is_stale = false
	_refresh(_count)


## Shows what is left of the oldest `amount`.
func _refresh(amount: int) -> void:
	for number in amount:
		multimesh.set_instance_color(_slot(number), Color(1.0, 1.0, 1.0, get_strength(number)))


func _prepare_drawing() -> void:
	var quad := QuadMesh.new()
	quad.size = SHEET.get_size() / Vector2(DIRECTIONS, DEPTHS + 1)
	multimesh = MultiMesh.new()
	multimesh.use_colors = true
	multimesh.use_custom_data = true
	multimesh.mesh = quad
	multimesh.instance_count = most
	# Known from the start, or whatever is added later would be left out as off the screen.
	multimesh.custom_aabb = AABB(Vector3(-REACH, -REACH, -1.0), Vector3(2.0 * REACH, 2.0 * REACH, 2.0))
	for i in most:
		multimesh.set_instance_transform_2d(i, Transform2D(0.0, Vector2.ZERO, 0.0, Vector2.ZERO))
	texture = SHEET
	var look := ShaderMaterial.new()
	look.shader = SHADER
	look.set_shader_parameter(&"cells", Vector2(DIRECTIONS, DEPTHS + 1))
	material = look
