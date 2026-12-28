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

static var _queue: Array[PathFollower] = []
static var _served_frame := -1

var destination := Vector2.ZERO
var is_active := false
var is_stuck := false
var points := PackedVector2Array()

var _body: Node2D
var _index := 0
var _slow_time := 0.0
var _is_queued := false


func _init(body: Node2D) -> void:
	_body = body


func go_to(target: Vector2) -> void:
	destination = target
	is_active = true
	is_stuck = false
	_slow_time = 0.0
	if not _is_queued:
		_is_queued = true
		_queue.append(self)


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


## Closest place somebody can stand to `point`, or `point` itself while the map is
## still being built: an empty map answers every query with the world origin.
static func nearest_walkable(body: Node2D, point: Vector2) -> Vector2:
	var map := body.get_world_2d().navigation_map
	return NavigationServer2D.map_get_closest_point(map, point) if is_map_ready(map) else point


static func is_map_ready(map: RID) -> bool:
	return NavigationServer2D.map_get_iteration_id(map) > 0 \
			and NavigationServer2D.map_get_closest_point_owner(map, Vector2.ZERO).is_valid()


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
		points = NavigationServer2D.map_get_path(map, _body.global_position, destination, true)
	if points.is_empty():
		points = PackedVector2Array([destination])
