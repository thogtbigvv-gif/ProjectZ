class_name WindowView
extends Interactable
## A look through a window: who is out there before one opens the door, or what waits inside
## before one goes in. Lasts as long as one stands there. WindowPane makes one for itself.

const NEAR_M := 1.0
## Cosine of how squarely one has to face the glass to be offered it.
const FACING := 0.6
## From the middle of the glass to the face in front of it.
const FACE_M := 0.32
const STAND_M := 0.6
## So far to either side one sees through it, as a cosine.
const WIDTH := 0.45
const RANGE_M := 18.0
const RANGE_IN_THE_DARK_M := 5.0
const FROM_ABOVE := 1.6
const CLOSE_M := 4.0
const MANY := 5
## The picture leans out this far.
const LEAN_M := 3.4
## Brightness and sight below which there is nothing to see but night or snow.
const DARK := 0.25
const THICK := 0.6

var _pane: WindowPane
var _building: Building
var _viewer: Player


static func create(pane: WindowPane, building: Building) -> WindowView:
	var view := WindowView.new()
	view._pane = pane
	view._building = building
	view.gesture = &"peer"
	view.arm_m = 0.5
	view.reluctance = 0.4
	view.label_height = 52.0
	var shape := CollisionShape2D.new()
	shape.shape = CircleShape2D.new()
	(shape.shape as CircleShape2D).radius = 6.0
	view.add_child(shape)
	return view


func get_action() -> String:
	var player := get_tree().get_first_node_in_group(&"player") as Player
	return tr("ACTION_LOOK_OUTSIDE" if player != null and _building.contains(player.global_position) else "ACTION_LOOK_INSIDE")


## Not through planks, nor through the curtains of people who want to be left alone.
func is_offered(from: Vector2, look: Vector2) -> bool:
	if _pane.is_boarded or (_building.is_closed and not _building.contains(from)):
		return false
	var offset := Iso.to_ground(global_position - from)
	return _viewer != null or (offset.length() < NEAR_M and look.dot(-_get_side(from)) > FACING)


func get_view_point(from: Vector2) -> Vector2:
	return get_handle(from)


func get_handle(from: Vector2) -> Vector2:
	return global_position + Iso.to_screen(_get_side(from) * FACE_M)


func get_look_point(from: Vector2) -> Vector2:
	return from - Iso.to_screen(_get_side(from))


func get_stand(from: Vector2) -> Vector2:
	return global_position + Iso.to_screen(_get_side(from) * STAND_M)


func interact(by: Node2D) -> void:
	super(by)
	if not enabled or not by is Player:
		return
	_viewer = by as Player
	var towards := -_get_side(by.global_position)
	var looks_out := _building.contains(by.global_position)
	if looks_out:
		_lean(towards * LEAN_M)
	else:
		_building.is_peeked = true
	_viewer.spoke.emit(tr(_describe(towards, looks_out)))


func holds(by: Node2D) -> bool:
	return by == _viewer and not _pane.is_boarded


func let_go(by: Node2D) -> void:
	if by == _viewer:
		_viewer = null
		_building.is_peeked = false
		_lean(Vector2.ZERO)


func get_pictures() -> Array[CanvasItem]:
	return []                                    # it is part of the wall


## Unit ground direction from the glass to the side `from` is on.
func _get_side(from: Vector2) -> Vector2:
	var normal := Vector2(-1.0, 1.0) if _pane.axis == "n" else Vector2(1.0, 1.0)       # towards the front of the tile
	normal = normal.normalized()
	return normal if Iso.to_ground(from - global_position).dot(normal) >= 0.0 else -normal


func _lean(offset_m: Vector2) -> void:
	var camera := get_viewport().get_camera_2d() as IsoCamera
	if camera != null:
		camera.glance = offset_m


## What there is to say about it: whoever can be seen from here, or why nobody can.
func _describe(towards: Vector2, looks_out: bool) -> String:
	var weather := Weather.find(self)
	var brightness := Daylight.brightness_at(self)
	var sight := weather.sight if weather != null else 1.0
	var reach := lerpf(RANGE_IN_THE_DARK_M, RANGE_M, brightness) * sight if looks_out else RANGE_M
	var eye := global_position + Iso.to_screen(towards * FACE_M)
	var number := 0
	var nearest := INF
	var storeys := Storeys.find(self)
	var is_high_up := storeys != null and storeys.level_at(global_position) > 0
	if is_high_up:                               # over the fences, into the street
		reach *= FROM_ABOVE
		eye = storeys.fold(eye, 0)
	for zombie: Zombie in get_tree().get_nodes_in_group(&"zombies"):
		if is_high_up and (storeys.level_at(zombie.global_position) != 0 or District.building_at(zombie) != null):
			continue
		var offset := Iso.to_ground(zombie.global_position - eye)
		if offset.length() > reach or offset.normalized().dot(towards) < WIDTH or _building.contains(zombie.global_position) == looks_out:
			continue
		var ray := PhysicsRayQueryParameters2D.create(eye, zombie.global_position, CollisionLayers.SIGHT)
		if is_high_up or get_world_2d().direct_space_state.intersect_ray(ray).is_empty():
			number += 1
			nearest = minf(nearest, offset.length())
	if not looks_out:
		return "VIEW_IN_NOBODY" if number == 0 else "VIEW_IN_ONE" if number == 1 else "VIEW_IN_SOME"
	if number > 0:
		if is_high_up:
			return "VIEW_DOWN_ONE" if number == 1 else "VIEW_DOWN_SOME" if number < MANY else "VIEW_OUT_MANY"
		return "VIEW_OUT_CLOSE" if nearest < CLOSE_M else "VIEW_OUT_ONE" if number == 1 else "VIEW_OUT_SOME" if number < MANY else "VIEW_OUT_MANY"
	return "VIEW_OUT_SNOW" if sight < THICK else "VIEW_OUT_DARK" if brightness < DARK else "VIEW_DOWN_NOBODY" if is_high_up else "VIEW_OUT_NOBODY"
