class_name PathFollower
extends RefCounted
## Follows NavigationServer2D paths and reports when it is stuck.
##
## Path queries are the most expensive thing a zombie does, and events such as a loud
## noise make a whole crowd want one at once. All followers therefore share a queue
## that answers a fixed number of requests per physics frame, first come first served.
## Until its turn comes a zombie keeps following its old path.

const QUERIES_PER_FRAME := 6
const WAYPOINT_REACHED_M := 0.22
const STUCK_SECONDS := 1.0
const STUCK_SPEED := 0.12
## Closer to the map than this counts as being on it.
const ON_MAP_M := 0.1

static var _queue: Array[PathFollower] = []
static var _served_frame := -1
## Those of the last map that was found to be ready.
static var _known_regions: Array[RID] = []

var destination := Vector2.ZERO
var is_active := false
var is_stuck := false
## On the last few steps, see go_straight().
var is_straight := false
var points := PackedVector2Array()

var _body: Node2D
var _index := 0
var _slow_time := 0.0
## Where it left the map, or INF. The way back leads through here.
var _left_map_at := Vector2.INF
var _is_queued := false


func _init(body: Node2D) -> void:
	_body = body


func go_to(target: Vector2) -> void:
	destination = target
	is_active = true
	is_stuck = false
	is_straight = false
	_slow_time = 0.0
	if not _is_queued:
		_is_queued = true
		_queue.append(self)


## The last few steps, where the map has a hole but nothing is in the way any more, as where
## furniture has been broken up. Costs no query.
func go_straight(target: Vector2) -> void:
	destination = target
	if not is_straight:
		_slow_time = 0.0
		if _left_map_at == Vector2.INF:
			_left_map_at = _body.global_position
	is_straight = true
	is_active = true
	is_stuck = false
	_index = 0
	points = PackedVector2Array([target])


func stop() -> void:
	is_active = false
	points = PackedVector2Array()


## Ground direction to walk in, or zero when there is nothing to do right now.
## Call once per physics frame.
func advance(speed: float, delta: float) -> Vector2:
	_serve_queue()
	if not is_active or (_is_queued and points.is_empty()):
		return Vector2.ZERO
	var position := _body.global_position
	while _index < points.size() and Iso.distance(position, points[_index]) < WAYPOINT_REACHED_M:
		_index += 1
	if _index >= points.size():
		is_active = _is_queued          # end of the old path, a new one is coming
		return Vector2.ZERO
	_slow_time = _slow_time + delta if speed < STUCK_SPEED else 0.0
	is_stuck = _slow_time > STUCK_SECONDS
	return Iso.direction(position, points[_index])


## Metres still to go, or 0 while the way is not known.
func get_length() -> float:
	if not is_active or _is_queued or _index >= points.size():
		return 0.0
	var length := Iso.distance(_body.global_position, points[_index])
	for i in range(_index + 1, points.size()):
		length += Iso.distance(points[i - 1], points[i])
	return length


## The same for a way nobody is on. INF if there is none. Answered at once: not for every frame.
static func measure(body: Node2D, from: Vector2, to: Vector2) -> float:
	var way := NavigationServer2D.map_get_path(body.get_world_2d().navigation_map, from, to, true)
	if way.is_empty() or Iso.distance(way[-1], to) > WAYPOINT_REACHED_M:
		return INF
	var length := 0.0
	for i in range(1, way.size()):
		length += Iso.distance(way[i - 1], way[i])
	return length


## Closest place somebody can stand to `point`, or `point` itself while the map is
## still being built: an empty map answers every query with the world origin.
static func nearest_walkable(body: Node2D, point: Vector2) -> Vector2:
	var map := body.get_world_2d().navigation_map
	return NavigationServer2D.map_get_closest_point(map, point) if is_map_ready(map) else point


## True once every region is part of the map. They get into it one by one, the small ones first, and
## until then the closest point to a place in the settlement may be one on an upper floor.
static func is_map_ready(map: RID) -> bool:
	var regions := NavigationServer2D.map_get_regions(map)
	if regions.is_empty() or NavigationServer2D.map_get_iteration_id(map) == 0:
		return false
	if regions == _known_regions:
		return true
	for region in regions:
		var middle := NavigationServer2D.region_get_bounds(region).get_center()
		if NavigationServer2D.map_get_closest_point_owner(map, middle) != region:
			return false
	_known_regions = regions
	return true


static func _serve_queue() -> void:
	var frame := Engine.get_physics_frames()
	if frame == _served_frame:
		return
	_served_frame = frame
	for _i in mini(QUERIES_PER_FRAME, _queue.size()):
		var follower: PathFollower = _queue.pop_front()
		follower._is_queued = false
		if follower.is_active and is_instance_valid(follower._body):
			follower._find_path()


func _find_path() -> void:
	_index = 0
	var map := _body.get_world_2d().navigation_map
	points = PackedVector2Array()
	if NavigationServer2D.map_get_iteration_id(map) > 0:
		var from := _body.global_position
		if _left_map_at != Vector2.INF:
			if Iso.distance(from, NavigationServer2D.map_get_closest_point(map, from)) > ON_MAP_M:
				from = _left_map_at
			else:
				_left_map_at = Vector2.INF
		points = NavigationServer2D.map_get_path(map, from, destination, true)
	if points.is_empty():
		points = PackedVector2Array([destination])
