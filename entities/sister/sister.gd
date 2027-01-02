class_name Sister
extends IsoBody
## Nomin, seven years old. This is only her body: it walks, sits and lies down where the mind
## wants it to. What she needs is in SisterNeeds, what frightens her in SisterSenses, what she
## does next in SisterMind, and what she says in the story's DialogueBook.
##
## She never leaves the house, never fights, and nothing hunts her: what finds its way in is
## dangerous because she is in the same room, not because it is after her.

signal ate(item: ItemDefinition, was_given: bool)
signal harmed
signal died

const WALK_SPEED := 1.1
const RUN_SPEED := 2.4
## Whoever is cold or low goes slowly. The same as in her sheet.
const BEARING_SPEEDS: Dictionary[StringName, float] = {&"": WALK_SPEED, &"cold": 0.75, &"low": 0.65}
## In air colder than this she takes a blanket along, and puts it away above the other.
const BLANKET_BELOW := 6.0
const NO_BLANKET_ABOVE := 8.5
const ACCELERATION := 9.0
## From here on she sits down instead of walking.
const SEAT_REACH_M := 0.9
const SEAT_SECONDS := 0.35
const DOOR_REACH_M := 1.0
const FACE_SECONDS := 0.4
## Harm is told once and then only every so many points.
const HARM_STEP := 10.0
## She looks at her brother when he is this close and she has nothing else to look at.
const GLANCE_M := 3.0

var home: Home
var facing: int = Facing.S
var is_running := false
## Item IDs of the toys and books she was given.
var gifts: Array[StringName] = []
## How she carries herself: "cold", "low", or empty if she is well. Some of what she does has a
## picture of its own for that, "walk_cold" for example.
var bearing: StringName = &""
## How often her brother did something with her, by what: "talk", "comfort", "story", ...
var moments: Dictionary[StringName, int] = {}
## Game minutes of the last time, by the same names.
var last_moments: Dictionary[StringName, float] = {}

var _path := PathFollower.new(self)
var _target: ActivitySpot
var _is_on_the_way := false
var _is_seated := false
var _pose: StringName = &"idle"
var _velocity := Vector2.ZERO
var _seat: Tween
## A yawn or a wave, and how long it still takes. Nothing else happens meanwhile.
var _gesture: StringName = &""
var _gesture_left := 0.0
var _step_distance := 0.0
var _harm := 0.0
var _harm_told := 0.0

@onready var needs: SisterNeeds = $Needs
@onready var senses: SisterSenses = $Senses
@onready var mind: SisterMind = $Mind
@onready var hold: SisterHold = $Hold
@onready var company: SisterCompany = $Company
@onready var lookout: SisterLookout = $Lookout
@onready var animator: DirectionalAnimator = $Animator
@onready var interactable: Interactable = $Interactable


func _ready() -> void:
	add_to_group(&"sister")
	home = Home.find(self)
	needs.rate = SandboxSettings.active.needs_rate
	needs.died.connect(func() -> void: died.emit())
	needs.changed.connect(update_bearing)
	var clock := GameClock.find(self)
	if clock != null and home != null:
		clock.ticked.connect(_feel_the_air)
	interactable.interacted.connect(func(by: Node2D) -> void:
		if by is Player:
			(by as Player).sister_addressed.emit(self))


static func find(node: Node) -> Sister:
	return node.get_tree().get_first_node_in_group(&"sister") as Sister


func get_brother() -> Player:
	return get_tree().get_first_node_in_group(&"player") as Player


func _physics_process(delta: float) -> void:
	if hold.is_active():
		return
	if _gesture_left > 0.0:
		_gesture_left -= delta
		if _gesture_left <= 0.0:
			_end_gesture()
		return
	if _is_on_the_way:
		_walk(delta)
	if not _is_seated:
		_animate()


# --- moving -------------------------------------------------------------------------------------

func go_to(spot: ActivitySpot, in_a_hurry := false) -> void:
	_stand_up()
	_target = spot
	_is_on_the_way = true
	is_running = in_a_hurry or needs.fear > 65.0
	if is_running:
		_end_gesture()
	_path.go_to(PathFollower.nearest_walkable(self, spot.global_position))


func has_arrived() -> bool:
	return not _is_on_the_way


## Stops where she is and looks at her brother.
func stand() -> void:
	_stand_up()
	_is_on_the_way = false
	_velocity = Vector2.ZERO
	ground_velocity = Vector2.ZERO
	_path.stop()
	look_at_brother()


## The same for somebody who is busy, if he is near.
func turn_to_brother() -> void:
	var brother := get_brother()
	if brother == null or home == null or Iso.distance(global_position, brother.global_position) > GLANCE_M or not home.is_inside(brother.global_position):
		return
	facing = Facing.from_ground(Iso.direction(global_position, brother.global_position), facing)
	if _is_seated and _gesture.is_empty():
		_show(_pose)


## Puts down what she has in her hands, but stays where she sits. On the floor she turns to him.
func look_up() -> void:
	if _target != null and _target.lift_px <= 0.0 and _pose != &"hide":
		turn_to_brother()
	show_pose(&"perch" if _pose in [&"perch", &"eat"] else _pose if _pose == &"hide" else &"sit")


func look_at_brother() -> void:
	var brother := get_brother()
	if brother != null and not _is_seated:
		facing = Facing.from_ground(Iso.direction(global_position, brother.global_position), facing)


## Sits, lies or stands at `spot` in the way she does it there.
func settle(spot: ActivitySpot, pose: StringName) -> void:
	_is_on_the_way = false
	_is_seated = true
	_pose = pose
	facing = spot.facing
	_velocity = Vector2.ZERO
	ground_velocity = Vector2.ZERO
	_end_gesture()
	_show(pose)
	if _seat != null:
		_seat.kill()
	_seat = create_tween().set_parallel()
	_seat.tween_property(self, "global_position", spot.global_position, SEAT_SECONDS)
	_seat.tween_property(animator, "position:y", -spot.lift_px, SEAT_SECONDS)
	($Shadow as CanvasItem).visible = spot.lift_px <= 0.0


## Does something where she is, without a chair.
func show_pose(pose: StringName) -> void:
	_is_on_the_way = false
	_is_seated = true
	_pose = pose
	_end_gesture()
	_show(pose)


## Once, with nothing else in her hands: "yawn", "wave", "jump". `seconds` is for those that go on.
func make_gesture(action: StringName, seconds := 0.0) -> void:
	if needs.is_asleep or hold.is_active() or get_pose() != &"idle" or is_running and _is_on_the_way:
		return
	_gesture = action
	_gesture_left = seconds if seconds > 0.0 else animator.get_length(action) / animator.get_fps(action)
	_velocity = Vector2.ZERO
	ground_velocity = Vector2.ZERO
	animator.trigger(action, facing)


## The yawn, the wave or the jump that can be seen right now, or empty.
func get_gesture() -> StringName:
	return _gesture


func _end_gesture() -> void:
	_gesture_left = 0.0
	if not _gesture.is_empty():
		_gesture = &""
		_show(_pose)


## The picture of `action` for how she is, if there is one.
func _show(action: StringName, speed := 1.0) -> void:
	var own := StringName("%s_%s" % [action, bearing])
	animator.show_action(own if not bearing.is_empty() and animator.has_action(own) else action, facing, speed)


## What one sees from the other end of the room.
func update_bearing() -> void:
	var is_chilly := not needs.is_paused and (needs.get_level(&"cold") != Condition.Level.FINE or needs.air < (NO_BLANKET_ABOVE if bearing == &"cold" else BLANKET_BELOW))
	var is_low := not needs.is_paused and [&"hungry", &"ill", &"weak", &"sad"].any(func(trouble: StringName) -> bool: return needs.get_level(trouble) != Condition.Level.FINE)
	var now := &"cold" if is_chilly else &"low" if is_low else &""
	if now != bearing:
		bearing = now
		if _is_seated and _gesture.is_empty() and not hold.is_active():
			_show(_pose)


## Is there at once, as after loading.
func appear_at(spot: ActivitySpot) -> void:
	_is_on_the_way = false
	global_position = spot.global_position
	reset_physics_interpolation()


func get_pose() -> StringName:
	if hold.is_active():
		return hold.pose
	return _pose if _is_seated else &"idle"


func _stand_up() -> void:
	hold.end()
	if not _is_seated:
		return
	_is_seated = false
	_pose = &"idle"
	if _seat != null:
		_seat.kill()
	animator.position.y = 0.0
	($Shadow as CanvasItem).show()
	var free := PathFollower.nearest_walkable(self, global_position)
	if home != null and home.is_inside(free) and Iso.distance(free, global_position) < 1.6:
		global_position = free


func _walk(delta: float) -> void:
	var sleep := get_brother().sleep if get_brother() != null else null
	if sleep != null and sleep.is_active() and _target != null:       # hours pass in seconds
		appear_at(_target)
		return
	var direction := _path.advance(ground_velocity.length(), delta)
	if not _path.is_active or (_target != null and Iso.distance(global_position, _target.global_position) < 0.25):
		_is_on_the_way = false
		_velocity = Vector2.ZERO
		ground_velocity = Vector2.ZERO
		return
	var speed := RUN_SPEED if is_running else BEARING_SPEEDS[bearing]
	_velocity = _velocity.move_toward(direction * speed, ACCELERATION * delta)
	move_on_ground(_velocity, delta)
	if not direction.is_zero_approx():
		facing = Facing.from_ground(direction, facing)
		_open_doors(direction)
	_step_distance += ground_velocity.length() * delta
	if _step_distance > 0.5:
		_step_distance = 0.0
		Sounds.play(District.floor_at(self).step_sound, global_position, self, 0.0, -9.0)


## Children leave doors open behind them. She does not go near the front door.
func _open_doors(direction: Vector2) -> void:
	for door in home.get_doors() if home != null else [] as Array[Door]:
		if door.is_open or door.is_broken or home.get_door_name(door) != "DOOR_INNER":
			continue
		var offset := Iso.to_ground(door.get_centre() - global_position)
		if offset.length() < DOOR_REACH_M and offset.normalized().dot(direction) > 0.4 and door.set_open(true):
			Sounds.play(&"door_wood_open", door.get_centre(), self, 0.0, -6.0)


func _animate() -> void:
	var speed := ground_velocity.length()
	if speed < 0.12:
		_show(&"idle")
	elif is_running:
		animator.show_action(&"run", facing, clampf(speed / RUN_SPEED, 0.6, 1.3))
	else:
		_show(&"walk", clampf(speed / BEARING_SPEEDS[bearing], 0.6, 1.5))


func _feel_the_air() -> void:
	needs.air = home.building.get_climate().get_temperature_at(global_position)
	needs.extra_bedding = home.get_value(&"bedding")
	needs.homely = home.get_value(&"joy")
	needs.care = Home.get_care_factor(self)
	if &"one_room" in home.makeshift:
		needs.air += Home.ONE_ROOM_DEGREES
	var fire := home.get_stove()
	if fire != null:
		needs.air += fire.get_radiance_at(global_position) * 0.5


# --- together -----------------------------------------------------------------------------------

## Remembers that he took the time. `hours` later it counts in full again.
func remember_moment(id: StringName) -> void:
	moments[id] = moments.get(id, 0) + 1
	var clock := GameClock.find(self)
	last_moments[id] = clock.minutes if clock != null else 0.0


func get_hours_since(id: StringName) -> float:
	var clock := GameClock.find(self)
	return (clock.minutes - last_moments[id]) / 60.0 if clock != null and last_moments.has(id) else INF


func count_gifts(kind: StringName) -> int:
	return gifts.filter(func(id: StringName) -> bool:
		var item := ItemDatabase.get_item(id)
		var gift := item.find(GiftProperties) as GiftProperties if item != null else null
		return gift != null and gift.activity == kind).size() if not kind.is_empty() else 0


## Something to hold on to.
func has_comforter() -> bool:
	return gifts.any(func(id: StringName) -> bool:
		var item := ItemDatabase.get_item(id)
		var gift := item.find(GiftProperties) as GiftProperties if item != null else null
		return gift != null and gift.comfort > 0.0)


## Somebody who should not be here is too close.
func receive_harm(amount: float) -> void:
	needs.hurt(amount)
	needs.scare(amount * 2.0)
	_harm += amount
	if _harm - _harm_told >= HARM_STEP or _harm_told == 0.0:
		_harm_told = _harm
		harmed.emit()


# --- saving -------------------------------------------------------------------------------------

func save_state() -> Dictionary:
	return {position = SaveFile.pack_point(global_position), facing = facing, needs = needs.save_state(), mind = mind.save_state(),
		gifts = gifts.map(func(id: StringName) -> String: return String(id)), moments = moments.duplicate(), last_moments = last_moments.duplicate()}


func load_state(state: Dictionary) -> void:
	if state.is_empty():
		return
	global_position = SaveFile.unpack_point(state.get("position"), global_position)
	reset_physics_interpolation()
	facing = posmod(int(state.get("facing", facing)), Facing.COUNT)
	needs.load_state(state.get("needs", {}))
	senses.recall()
	gifts.clear()
	for id: String in state.get("gifts", []):
		if ItemDatabase.get_item(StringName(id)) != null:
			gifts.append(StringName(id))
	for key: String in state.get("moments", {}):
		moments[StringName(key)] = int(state.moments[key])
	for key: String in state.get("last_moments", {}):
		last_moments[StringName(key)] = float(state.last_moments[key])
	mind.load_state(state.get("mind", {}))
