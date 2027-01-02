class_name StairTraffic
extends Node
## Those who come after the player over the stairs. On the ground floor whoever hunts him has to
## walk to the stairs; from the other floors, which are gone as soon as he is, they come after the
## time it takes. A closed door between them and the stairs keeps them where they are.
##
## Also carries noise from floor to floor, and whoever is drawn by it.

## Somebody is coming, and will be here in a moment.
signal approaching(from_above: bool)
signal arrived(zombie: Zombie)

const CHECK_SECONDS := 0.25
## So near to the foot of the stairs somebody is on them.
const ON_STAIRS_M := 1.3
## Hunters further away than this have lost him.
const HUNT_M := 25.0
## Whoever searches this close to him is on his track.
const ON_TRACK_M := 4.0
## For one flight, and from one flight to the next.
const FLIGHT_SECONDS := 3.6
## Their steps are heard this long before they arrive.
const WARNING_SECONDS := 3.4
const STEP_SECONDS := 0.55
## After this they give up, wherever they are.
const PATIENCE_SECONDS := 45.0
## Noise from which on somebody on another floor comes to look, in metres of what is left of it.
const LEAST_NOISE_M := 2.0
const HEARING := 0.75
const CURIOSITY := 0.6
const NOISE_GAP_SECONDS := 1.0
## Not more than this many on the stairs at once.
const MOST := 4


## Somebody between two floors.
class Climber:
	var id: StringName
	var state := {}
	## The floor they come from.
	var level := 0
	## Until they are on the next one.
	var left := 0.0
	var spent := 0.0
	## They know that somebody is there, instead of only having heard something.
	var is_sure := true
	var step_left := 0.0


var storeys: Storeys
## Main.spawn_zombie(). Without it nobody comes.
var spawn := Callable()
var rng := RandomNumberGenerator.new()

var _climbers: Array[Climber] = []
## Instance IDs of those who walk to the stairs on the ground floor -> seconds until they give up.
var _walkers: Dictionary[int, float] = {}
var _check_left := 0.0
var _noise_left := 0.0
var _is_passing_on := false


func _ready() -> void:
	rng.randomize()
	NoiseBus.noise_made.connect(_on_noise)


func count() -> int:
	return _climbers.size()


func _physics_process(delta: float) -> void:
	_noise_left -= delta
	for climber: Climber in _climbers.duplicate():
		_advance(climber, delta)
	_check_left -= delta
	if _check_left <= 0.0:
		_check_left = CHECK_SECONDS
		_watch_walkers(CHECK_SECONDS)


## Somebody on the stairs who is on no floor at the moment.
func has_climber(id: StringName) -> bool:
	return _climbers.any(func(climber: Climber) -> bool: return climber.id == id)


## He leaves floor `from` for floor `to`. To be called while everybody is still there.
func follow(player: Player, from: int, to: int) -> void:
	var direction := signi(to - from)
	_walkers.clear()
	for zombie: Zombie in get_tree().get_nodes_in_group(&"zombies"):
		if zombie.is_queued_for_deletion() or not _is_after(player, zombie) or storeys.level_at(zombie.global_position) != from \
				or Iso.distance(zombie.global_position, player.global_position) > HUNT_M or _climbers.size() + _walkers.size() >= MOST:
			continue
		if from == 0:
			_walkers[zombie.get_instance_id()] = PATIENCE_SECONDS
			_send_to_stairs(zombie)
			continue
		var way := storeys.get_way(zombie.global_position, from + direction)
		if way < INF:
			_add(zombie, from, way / zombie.config.chase_speed + FLIGHT_SECONDS)
			zombie.free()


## Hunts him, or has lost sight of him just now and looks where he went.
func _is_after(player: Player, zombie: Zombie) -> bool:
	return zombie.state_id in Zombie.HUNTING or zombie.state_id == &"search" and zombie.perception.has_lead \
			and Iso.distance(zombie.perception.lead, player.global_position) < ON_TRACK_M


func _send_to_stairs(zombie: Zombie) -> void:
	zombie.perception.set_lead(storeys.get_landing(0, 1))
	zombie.perception.is_sure = true


func _watch_walkers(seconds: float) -> void:
	if storeys.level == 0:
		_walkers.clear()
		return
	var foot := storeys.get_landing(0, 1)
	for id: int in _walkers.keys():
		var walker := instance_from_id(id) as Zombie
		_walkers[id] -= seconds
		if walker == null or walker.health.is_dead or _walkers[id] <= 0.0:
			_walkers.erase(id)
		elif Iso.distance(walker.global_position, foot) < ON_STAIRS_M and storeys.is_open():
			_walkers.erase(id)
			_add(walker, 0, FLIGHT_SECONDS)
			walker.free()
		elif walker.state_id not in Zombie.HUNTING:
			_send_to_stairs(walker)
			walker.change_state(&"chase")


func _add(zombie: Zombie, from: int, seconds: float) -> Climber:
	return _add_state(zombie.entity_id, zombie.save_state(), from, seconds)


func _add_state(id: StringName, state: Dictionary, from: int, seconds: float) -> Climber:
	var climber := Climber.new()
	climber.id = id
	climber.state = state
	climber.level = from
	climber.left = seconds
	_climbers.append(climber)
	return climber


func _advance(climber: Climber, delta: float) -> void:
	climber.left -= delta
	climber.spent += delta
	var direction := signi(storeys.level - climber.level)
	if absi(storeys.level - climber.level) <= 1 and climber.left < WARNING_SECONDS:
		climber.step_left -= delta
		if climber.step_left <= 0.0:
			if climber.step_left <= -delta:             # the first one
				approaching.emit(direction < 0)
			climber.step_left += STEP_SECONDS
			var stairs := storeys.get_landing(storeys.level, climber.level if direction != 0 else storeys.level - 1)
			Sounds.play(&"step_hard", stairs, null, 0.0, -4.0)
	if climber.left > _get_seen_for(climber):
		return
	if climber.level != storeys.level:
		climber.level += direction
	if climber.level == storeys.level or climber.spent > PATIENCE_SECONDS:
		_climbers.erase(climber)
		_arrive(climber, -direction)
	else:
		climber.left = FLIGHT_SECONDS


## So long before they are off the stairs they are seen on them.
func _get_seen_for(climber: Climber) -> float:
	var is_next := absi(storeys.level - climber.level) == 1
	return ZombieStairsState.get_seconds(ZombieConfig.find(StringName(climber.state.get("type", "walker")))) if is_next else 0.0


## `side` is where they come from: -1 below, 1 above, 0 if he came to meet them. Whoever is awake sees them
## come over the stairs.
func _arrive(climber: Climber, side: int, is_seen := true) -> Zombie:
	var from := climber.level + (side if side != 0 and storeys.get_plan(climber.level + side) != null else -1 if climber.level > 0 else 1)
	var at := storeys.get_landing(climber.level, from)
	if at == Vector2.INF or not at.is_finite():
		at = storeys.get_landing(climber.level, climber.level - 1)
	climber.state.position = SaveFile.pack_point(at)
	climber.state.home = climber.state.position
	climber.state.senses = {}
	climber.state.state = "idle"
	if climber.level != storeys.level and climber.level > 0:
		storeys.get_state(climber.level).zombies[String(climber.id)] = climber.state
		return null
	var zombie := spawn.call(at, ZombieConfig.find(StringName(climber.state.get("type", "walker"))), climber.id) as Zombie
	zombie.load_state(climber.state)
	var player := get_tree().get_first_node_in_group(&"player") as Player
	if climber.level == storeys.level and player != null and player.is_alive():
		zombie.perception.set_lead(player.global_position if climber.is_sure else at)
		zombie.perception.is_sure = climber.is_sure
		zombie.face(Iso.direction(at, player.global_position))
		var next: StringName = &"chase" if climber.is_sure else &"search"
		var stairs := _find_stairs(climber.level, from) if is_seen and side != 0 else null
		if stairs != null:
			zombie.come_over(stairs, next)
		else:
			zombie.change_state(next)
	arrived.emit(zombie)
	return zombie


## The flight on floor `at` that leads to floor `to`, or null.
func _find_stairs(at: int, to: int) -> Stairs:
	for stairs: Stairs in get_tree().get_nodes_in_group(&"stairs"):
		if stairs.leads == signi(to - at) and not stairs.is_blocked and storeys.level_at(stairs.global_position) == at:
			return stairs
	return null


# --- noise --------------------------------------------------------------------------------------------

func _on_noise(position: Vector2, radius_m: float, source: Node) -> void:
	if _is_passing_on or source is Zombie or not is_inside_tree():
		return
	var there := storeys.level_at(position)
	if there == 0 and storeys.level == 0 and Iso.distance(position, storeys.get_landing(0, 1)) > radius_m:
		return                                     # out in the street
	_is_passing_on = true
	for loaded: int in [0, storeys.level]:
		if loaded != there:
			NoiseBus.noise_made.emit(storeys.fold(position, loaded), radius_m * pow(Storeys.THROUGH_CEILING, absi(loaded - there)), source)
		if storeys.level == 0:
			break
	_is_passing_on = false
	if radius_m * Storeys.THROUGH_CEILING >= LEAST_NOISE_M and _noise_left <= 0.0 and source is Player:
		_noise_left = NOISE_GAP_SECONDS
		_call_others(position, radius_m, there)


## Whoever hears it on a floor nobody is on, and finds a way to the stairs, comes to look.
func _call_others(position: Vector2, radius_m: float, there: int) -> void:
	for at in range(1, storeys.plans.size()):
		if at == storeys.level or not is_way_open(at, storeys.level):
			continue
		var left := radius_m * pow(Storeys.THROUGH_CEILING, absi(at - there)) * HEARING
		if left < LEAST_NOISE_M * HEARING:
			continue
		var heard_at := storeys.fold(position, at)
		var zombies: Dictionary = storeys.get_state(at).zombies
		for id: String in zombies.keys():
			var from := SaveFile.unpack_point(zombies[id].position)
			if _climbers.size() < MOST and Iso.distance(from, heard_at) < left and rng.randf() < CURIOSITY:
				send(at, StringName(id))


## Somebody from floor `at`, which nobody is on, sets out for the player. False if they cannot.
func send(at: int, id: StringName) -> bool:
	var zombies: Dictionary = storeys.get_state(at).zombies
	if not zombies.has(String(id)) or at == storeys.level:
		return false
	var state: Dictionary = zombies[String(id)]
	var way := storeys.get_way(SaveFile.unpack_point(state.position), at + signi(storeys.level - at))
	if way == INF:
		return false
	zombies.erase(String(id))
	var speed := ZombieConfig.find(StringName(state.get("type", "walker"))).search_speed
	_add_state(id, state, at, way / speed + FLIGHT_SECONDS).is_sure = false
	return true


## One of those above or below sets out, whoever has an open way. Returns the floor and where on
## it that is, or nothing.
func send_somebody() -> Array:
	var ready_ones := _get_ready_ones(storeys.level)
	if ready_ones.is_empty() or _climbers.size() >= MOST:
		return []
	var chosen: Array = ready_ones[rng.randi() % ready_ones.size()]
	var from := SaveFile.unpack_point(storeys.get_state(chosen[0]).zombies[chosen[1]].position)
	return [chosen[0], from] if send(chosen[0], StringName(chosen[1])) else []


## Those on the floors above and below who would find an open way to `level`.
func count_ready(level: int) -> int:
	return _get_ready_ones(level).size()


## For somebody who sleeps up here: one of them stands at the head of the stairs. Null if there is none.
func send_visitor() -> Zombie:
	var ready_ones := _get_ready_ones(storeys.level)
	if ready_ones.is_empty() or not spawn.is_valid():
		return null
	var chosen: Array = ready_ones[rng.randi() % ready_ones.size()]
	var climber := _add_state(StringName(chosen[1]), storeys.get_state(chosen[0]).zombies[chosen[1]], chosen[0], 0.0)
	storeys.get_state(chosen[0]).zombies.erase(chosen[1])
	_climbers.erase(climber)
	climber.level = storeys.level
	return _arrive(climber, signi(int(chosen[0]) - storeys.level), false)


## [[level, ID], ...]
func _get_ready_ones(level: int) -> Array[Array]:
	var found: Array[Array] = []
	for at: int in [level - 1, level + 1]:
		if at < 1 or at >= storeys.plans.size() or at == storeys.level or not is_way_open(at, level):
			continue
		var zombies: Dictionary = storeys.get_state(at).zombies
		for id: String in zombies:
			if storeys.get_way(SaveFile.unpack_point(zombies[id].position), level) < INF:
				found.append([at, id])
	return found


## The stairs between two floors are free all the way.
func is_way_open(a: int, b: int) -> bool:
	return mini(a, b) > 0 or storeys.is_open()


# --- saved games ----------------------------------------------------------------------------------------

func save_state() -> Array:
	return _climbers.map(func(climber: Climber) -> Dictionary:
		return {id = String(climber.id), state = climber.state, level = climber.level, left = snappedf(climber.left, 0.01), spent = snappedf(climber.spent, 0.01), is_sure = climber.is_sure})


func load_state(state: Variant) -> void:
	_climbers.clear()
	_walkers.clear()
	for saved: Dictionary in state if state is Array else []:
		var climber := _add_state(StringName(saved.id), saved.state, int(saved.level), saved.left)
		climber.spent = saved.spent
		climber.is_sure = saved.is_sure
