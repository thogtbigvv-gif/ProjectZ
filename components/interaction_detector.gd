class_name InteractionDetector
extends Area2D
## Finds the best Interactable in reach, favouring what the character faces.

signal focus_changed(target: Interactable)

const REFRESH_SECONDS := 0.1

@export var reach_m := 1.5

var focus: Interactable
var look := Vector2.DOWN

var _refresh_left := 0.0


func _init() -> void:
	collision_layer = 0
	collision_mask = CollisionLayers.INTERACTABLE
	monitorable = false


func _ready() -> void:
	var shape := ConvexPolygonShape2D.new()
	shape.points = Iso.ground_circle(reach_m)
	var node := CollisionShape2D.new()
	node.shape = shape
	add_child(node)


func _physics_process(delta: float) -> void:
	_refresh_left -= delta
	if _refresh_left <= 0.0:
		_refresh_left = REFRESH_SECONDS
		refresh()


func refresh() -> void:
	var best: Interactable = null
	var best_score := INF
	for area in get_overlapping_areas():
		var candidate := area as Interactable
		if candidate == null or not candidate.enabled:
			continue
		var offset := Iso.to_ground(candidate.global_position - global_position)
		var score := offset.length() - 0.6 * offset.normalized().dot(look)
		if score < best_score and _is_in_view(candidate):
			best_score = score
			best = candidate
	if best != focus:
		focus = best
		focus_changed.emit(focus)


## Nothing can be reached through a wall or a closed door.
func _is_in_view(target: Interactable) -> bool:
	var query := PhysicsRayQueryParameters2D.create(global_position, target.global_position, CollisionLayers.SIGHT)
	var own := target.get_parent()       # a door leaf does not hide its own handle
	var ignored: Array[RID] = []
	for node: Node in [own] + own.get_children():
		if node is CollisionObject2D:
			ignored.append((node as CollisionObject2D).get_rid())
	query.exclude = ignored
	return get_world_2d().direct_space_state.intersect_ray(query).is_empty()


func interact(by: Node2D) -> bool:
	refresh()
	if focus == null:
		return false
	focus.interact(by)
	return true
