class_name LookoutPost
extends Interactable
## The platform of the lookout. Up there he sees over the fences who is around the house and on which
## side, and on the day of a horde where it is coming from. He climbs down by himself before anybody
## gets hold of the ladder.

const SEES_EVERY := 0.5
## Said again when more of them have come, but not all the time.
const SAYS_EVERY := 5.0
## Somebody who hunts him is this close: time to get down.
const TOO_CLOSE_M := 3.0
## Share of the reach that is left in a dark night.
const IN_THE_DARK := 0.35
## The camera goes this far towards the nearest of them.
const LEAN_M := 5.0
## Behind the middle of the platform, so that its rail is in front of him.
const BEHIND := Vector2(0, -9)
## So much room his head needs below what is written above him, on the screen.
const HEAD := 64.0
const SIDES: Array[StringName] = [&"north", &"east", &"south", &"west"]

@export var reach_m := 32.0
## Height of the platform on the screen.
@export var lift_px := 76.0

## Those he sees now.
var seen: Array[Zombie] = []

var _player: Player
var _stood := Vector2.ZERO
var _see_left := 0.0
var _say_left := 0.0
var _told := 0
var _marks: LookoutMarks


func _init() -> void:
	super()
	prompt_key = "ACTION_CLIMB_LOOKOUT"
	stop_key = "ACTION_CLIMB_DOWN"
	gesture = &"peer"
	arm_m = 0.9


func _ready() -> void:
	set_physics_process(false)


func _exit_tree() -> void:
	if is_instance_valid(_player):
		let_go(_player)


func is_possible() -> bool:
	return _find_hunter() == null


func get_refusal() -> String:
	return "NOTICE_TOO_CLOSE_TO_CLIMB"


func interact(by: Node2D) -> void:
	super(by)
	if not enabled or not by is Player or _player != null:
		return
	_player = by as Player
	_stood = _player.global_position
	_player.motion.stop()
	_player.global_position = (get_parent() as Node2D).global_position + BEHIND
	_player.reset_physics_interpolation()
	(get_parent() as Prop).is_climbed = true
	_player.animation.perch(lift_px + BEHIND.y)
	_marks = LookoutMarks.new()
	add_child(_marks)
	_set_far(true)
	_see_left = 0.0
	_told = -1
	_say_left = 0.0
	set_physics_process(true)


## Above him while he is up there.
func get_label_point() -> Vector2:
	return super() if _player == null else _player.global_position + _player.animation.animator.position - Vector2(0, HEAD)


func holds(by: Node2D) -> bool:
	return by == _player and _player != null and _find_hunter() == null


func let_go(by: Node2D) -> void:
	if _player == null or by != _player:
		return
	_player.global_position = _stood
	_player.reset_physics_interpolation()
	_player.animation.perch(0.0)
	_player = null
	(get_parent() as Prop).is_climbed = false
	seen.clear()
	set_physics_process(false)
	if _marks != null:
		_marks.queue_free()
		_marks = null
	_set_far(false)


func _physics_process(delta: float) -> void:
	_see_left -= delta
	_say_left -= delta
	if _see_left > 0.0 or _player == null:
		return
	_see_left = SEES_EVERY
	seen = find_in_view()
	_marks.zombies = seen
	_lean()
	if _told < 0 or seen.size() > _told and _say_left <= 0.0:
		_say_left = SAYS_EVERY
		_told = seen.size()
		_player.called_out.emit(describe())
	_told = mini(_told, seen.size())


## Everybody outside within reach of his eyes. Fences hide nobody from up there, walls and roofs do.
func find_in_view() -> Array[Zombie]:
	var result: Array[Zombie] = []
	var weather := Weather.find(self)
	var reach := reach_m * lerpf(IN_THE_DARK, 1.0, Daylight.brightness_at(self)) * (weather.sight if weather != null else 1.0)
	var storeys := Storeys.find(self)
	for zombie: Zombie in get_tree().get_nodes_in_group(&"zombies"):
		if zombie.is_queued_for_deletion() or storeys != null and storeys.level_at(zombie.global_position) != 0:
			continue
		if Iso.distance(zombie.global_position, global_position) <= reach and District.building_at(zombie) == null:
			result.append(zombie)
	return result


## Who is where, and what is coming tonight.
func describe() -> String:
	var words := PackedStringArray()
	if seen.is_empty():
		words.append(tr("TOWER_NOBODY"))
	else:
		var home := Home.find(self)
		var numbers: Dictionary[StringName, int] = {}
		var nearest := INF
		for zombie in seen:
			var side := HomeWatch.get_side(home, zombie.global_position)
			numbers[side] = numbers.get(side, 0) + 1
			nearest = minf(nearest, Iso.distance(zombie.global_position, global_position))
		var parts := PackedStringArray()
		for side in SIDES:
			if numbers.has(side):
				parts.append("%s %d" % [tr("TOWER_" + String(side).to_upper()), numbers[side]])
		var where := ", ".join(parts)
		words.append(tr("TOWER_SEES") % [where.left(1).to_upper() + where.substr(1), roundi(nearest)])
	var horde := Horde.find(self)
	if horde != null and horde.phase == Horde.Phase.COMING and not horde.side.is_empty():
		words.append(tr("TOWER_HORDE") % [tr("FROM_" + String(horde.side).to_upper()), maxi(roundi(horde.get_hours_left()), 1)])
	return " ".join(words)


func _find_hunter() -> Zombie:
	for zombie: Zombie in get_tree().get_nodes_in_group(&"zombies"):
		if zombie.state_id in Zombie.HUNTING and Iso.distance(zombie.global_position, global_position) < TOO_CLOSE_M:
			return zombie
	return null


func _lean() -> void:
	var camera := get_viewport().get_camera_2d() as IsoCamera
	if camera == null:
		return
	var nearest: Zombie = null
	for zombie in seen:
		if nearest == null or Iso.distance(zombie.global_position, global_position) < Iso.distance(nearest.global_position, global_position):
			nearest = zombie
	camera.glance = Iso.to_ground(nearest.global_position - global_position).limit_length(LEAN_M) if nearest != null else Vector2.ZERO


func _set_far(is_far: bool) -> void:
	var camera := get_viewport().get_camera_2d() as IsoCamera if is_inside_tree() else null
	if camera != null:
		camera.is_far = is_far
		if not is_far:
			camera.glance = Vector2.ZERO
