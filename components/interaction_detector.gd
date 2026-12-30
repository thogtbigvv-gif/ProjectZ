class_name InteractionDetector
extends Area2D
## Finds the best Interactable in reach, favouring what the character faces.

signal focus_changed(target: Interactable)

const REFRESH_SECONDS := 0.1

@export var reach_m := 1.5

## Has somebody in their arms and looks for nothing to do.
var is_idle := false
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


## What was in reach a moment ago does not exist any more.
func let_go() -> void:
	focus = null
	focus_changed.emit(null)


func refresh() -> void:
	var best: Interactable = null
	var best_score := INF
	for area in get_overlapping_areas() if not is_idle else [] as Array[Area2D]:
		var candidate := area as Interactable
		if candidate == null or not candidate.enabled or not candidate.is_offered(global_position, look):
			continue
		var offset := Iso.to_ground(candidate.global_position - global_position)
		var score := offset.length() - 0.6 * offset.normalized().dot(look) + candidate.get_reluctance()
		if score < best_score and _is_in_view(candidate):
			best_score = score
			best = candidate
	if best != focus:
		focus = best
		focus_changed.emit(focus)


## Nothing can be reached through a wall, a window or a closed door.
func _is_in_view(target: Interactable) -> bool:
	return Reach.is_free(self, global_position, target.get_view_point(global_position), Reach.get_bodies(target.get_parent()))
