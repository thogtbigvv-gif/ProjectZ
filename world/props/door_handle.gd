class_name DoorHandle
extends Interactable
## What one does with a door depends on the side one is on: whether the hand pushes or pulls,
## whether the bolt is within reach, and where to stand so as not to be in its way.

## Nearer to the threshold than this, the leaf would close on somebody's back.
const CLEAR_M := 0.42
const STAND_M := 0.62
const REACH_M := 0.95
## So far to the side of the middle the hand still gets to the handle.
const SIDEWAYS_M := 0.42
## Whoever goes through this much more than along it means to come out on the other side.
const THROUGH := 0.3
## Physics frames for which it is remembered whether somebody is in the doorway.
const LOOK_FRAMES := 8

var _is_blocked := false
var _looked_at := -1000

@onready var _door: Door = get_parent()


func get_action() -> String:
	return tr(_get_action_key())


func _get_action_key() -> String:
	if _door.is_sealed:
		return "ACTION_KNOCK"
	if _door.is_snowed:
		return "ACTION_TAKE_SNOW"
	if _door.is_open:
		return "ACTION_CLOSE_DOOR"
	if not _door.is_locked:
		return "ACTION_OPEN_DOOR"
	if _is_at_bolt():
		return "ACTION_UNBOLT"
	if _has_key():
		return "ACTION_UNLOCK_DOOR"
	if not _door.is_known_to_be_locked():
		return "ACTION_OPEN_DOOR"
	return "ACTION_PRY_DOOR" if _can_pry() else "ACTION_LOCKED_DOOR"


func is_possible() -> bool:
	return get_refusal().is_empty()


func get_refusal() -> String:
	if _door.is_open:
		return "NOTICE_DOORWAY" if _is_in_the_way() else ""
	return ("NOTICE_BOARDED" if _door.is_boarded else "NOTICE_LOCKED") if _get_action_key() == "ACTION_LOCKED_DOOR" else ""


func get_subject() -> String:
	if _door.is_snowed:
		return tr("DOOR_SNOWED")
	if _door.is_open:
		return tr("DOOR_BLOCKED") if _is_in_the_way() else ""
	var share := _door.health.current / _door.health.maximum
	return tr("DOOR_GIVES_WAY") if share < Door.FAILING_BELOW else tr("DOOR_BATTERED") if share < Door.DAMAGED_BELOW else ""


## The leaf swings inwards, away from somebody at the front.
func get_gesture(from: Vector2) -> StringName:
	if _door.is_sealed:
		return &"push"
	if _door.is_snowed:
		return &"pull"
	if _door.is_locked:
		return &"push" if _is_at_bolt() or _has_key() else &"pry" if _door.is_known_to_be_locked() else &"pull"
	return &"push" if (_get_side(from) > 0.0) != _door.is_open else &"pull"


func is_within_arm(from: Vector2) -> bool:
	var offset := _get_offset(from)
	var across := offset.y * _get_side(from)
	return absf(offset.x) <= SIDEWAYS_M and across <= REACH_M and across >= (CLEAR_M if _door.is_open else 0.0)


func get_stand(from: Vector2) -> Vector2:
	var at := Vector2(clampf(_get_offset(from).x, -0.2, 0.2), STAND_M * _get_side(from))
	return global_position + Iso.tile_to_screen((at if _door.axis == "n" else Vector2(at.y, at.x)) / Iso.TILE_SIDE_M)


func get_pictures() -> Array[CanvasItem]:
	return _door.get_pictures()


## Metres along the threshold from its middle, and across it: positive at the front.
func _get_offset(from: Vector2) -> Vector2:
	var tile := Iso.screen_to_tile(from - global_position) * Iso.TILE_SIDE_M
	return tile if _door.axis == "n" else Vector2(tile.y, tile.x)


## 1 at the front, -1 behind it. Somebody in the doorway belongs to the side they are heading for.
func _get_side(from: Vector2) -> float:
	var across := _get_offset(from).y
	var player := _get_player()
	if player != null and _door.is_open and absf(across) < CLEAR_M:
		var heading := _get_offset(global_position + Iso.to_screen(player.motion.heading)).y
		if absf(heading) > THROUGH:
			return signf(heading)
	return 1.0 if across >= 0.0 else -1.0


func _is_at_bolt() -> bool:
	var player := _get_player()
	return player != null and _door.is_on_bolt_side(player.global_position)


func _has_key() -> bool:
	var player := _get_player()
	return player != null and _door.has_key(player)


func _can_pry() -> bool:
	var player := _get_player()
	return player != null and player.can_pry()


## Somebody else, that is: whoever wants to close it steps out of the way. Asked for by the
## prompt in every frame, and looked up less often.
func _is_in_the_way() -> bool:
	var now := Engine.get_physics_frames()
	if now - _looked_at >= LOOK_FRAMES:
		_looked_at = now
		_is_blocked = _door.is_blocked(_get_player())
	return _is_blocked


func _get_player() -> Player:
	return get_tree().get_first_node_in_group(&"player") as Player
