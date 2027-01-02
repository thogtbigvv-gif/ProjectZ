class_name Horde
extends Node
## Every few days many of them come to the house in one night. In the morning one can tell: the
## day before is for boards, nails and wood. They walk in from one side of the map, stay for some
## hours and move on; who is left of them belongs to the settlement from then on.
##
## Only decides when, how many and where from. They are zombies like all others.

## He can tell that it will be tonight.
signal announced
## The first of them have reached the settlement. `side` is one of those in SIDES.
signal arrived(number: int, side: StringName)
## It is over. `fallen` of them stay.
signal passed(fallen: int, number: int)

enum Phase { QUIET, COMING, HERE }

## The ends of the settlement, as the district names them.
const SIDES: Array[String] = ["east", "west", "south", "north"]
const LOOK_MINUTES := 5.0
## Steps to the side of the place where the first one comes in.
const APART_M := 3.0
## Whoever has reached the house looks for a way in around this far from its middle.
const AROUND_M := 6.0

@export_group("When")
## The first one comes on this day, or later.
@export var first_day := 4
@export var days_min := 4
@export var days_max := 6
## The signs are there from this hour on.
@export var signs_hour := 7.0
@export var from_hour := 19.5
@export var to_hour := 22.5
## So long do they stay at the house.
@export var stay_hours := 2.5

@export_group("How many")
@export var least := 4
@export var more_per_day := 0.45
@export var most := 12
## Minutes between two of them.
@export var gap_min := 0.5
@export var gap_max := 2.5
## Share of them that will break a door for it. The others only look around.
@export_range(0, 1) var sure := 0.45
## With him away, nothing moves in the house. So much is left of that share.
@export_range(0, 1) var sure_if_quiet := 0.35

var is_paused := false
var rng := RandomNumberGenerator.new()
var phase := Phase.QUIET
## Of the next one, or of the one that is here.
var day := 0
var hour := 0.0
var number := 0
var side: StringName = &""

var _members: Array[StringName] = []
var _to_come := 0
var _until_next := 0.0
var _until_look := 0.0
var _ends_at := 0.0

@onready var _clock := GameClock.find(self)


func _ready() -> void:
	add_to_group(&"horde")
	rng.randomize()
	if _clock != null:
		_clock.ticked.connect(_on_ticked)


## That of the running session, or null, as in small tests.
static func find(node: Node) -> Horde:
	return node.get_tree().get_first_node_in_group(&"horde") as Horde


func is_expected() -> bool:
	return phase != Phase.QUIET


## Hours until they come, once he can tell.
func get_hours_left() -> float:
	return maxf((day - 1) * 24.0 + hour - _clock.minutes / 60.0, 0.0) if phase == Phase.COMING else 0.0


func get_size(on_day: int) -> int:
	var settings := SandboxSettings.active
	return clampi(roundi((least + more_per_day * (on_day - first_day)) * settings.hordes * minf(settings.zombie_amount, 1.5)), 0, most)


func _on_ticked() -> void:
	if is_paused or SandboxSettings.active.hordes <= 0.0 or SandboxSettings.active.zombie_amount <= 0.0:
		return
	if day <= 0:
		plan(maxi(first_day, _clock.day + 1))
	match phase:
		Phase.QUIET:
			if _clock.day >= day and _clock.hour >= signs_hour:
				if _clock.hour >= from_hour or _is_stormy():
					plan(_clock.day + 1)         # too late for today, or nobody would see the signs
				else:
					announce()
		Phase.COMING:
			if _clock.minutes >= ((day - 1) * 24.0 + hour) * 60.0:
				begin()
		Phase.HERE:
			_until_next -= GameClock.TICK_MINUTES
			if _to_come > 0 and _until_next <= 0.0:
				_until_next = rng.randf_range(gap_min, gap_max)
				_send_in()
			_until_look -= GameClock.TICK_MINUTES
			if _until_look <= 0.0:
				_until_look = LOOK_MINUTES
				_keep_at_it()


func plan(on_day: int) -> void:
	phase = Phase.QUIET
	day = on_day
	hour = rng.randf_range(from_hour, to_hour)


func announce() -> void:
	phase = Phase.COMING
	day = _clock.day
	number = maxi(get_size(day), 1)
	side = &""
	var gate := _choose_gate()                   # from the lookout one can see where they gather
	if gate != null:
		side = StringName(name_side(gate.global_position))
	announced.emit()


func begin() -> void:
	var gate := _choose_gate()
	if gate == null:                             # he stands at every way in: that does not happen, but still
		plan(_clock.day + 1)
		return
	phase = Phase.HERE
	number = maxi(number, 1)
	_to_come = number
	_until_next = 0.0
	_until_look = LOOK_MINUTES
	_ends_at = _clock.minutes + stay_hours * 60.0
	_members.clear()
	side = StringName(name_side(gate.global_position))
	arrived.emit(number, side)


## Those who are still on their feet and belong to it.
func get_members() -> Array[Zombie]:
	var result: Array[Zombie] = []
	for zombie: Zombie in get_tree().get_nodes_in_group(&"zombies"):
		if zombie.entity_id in _members and not zombie.is_queued_for_deletion():
			result.append(zombie)
	return result


## Those who have gone into the block after him and are on its stairs or on another floor.
func _count_in_block() -> int:
	var storeys := Storeys.find(self)
	return _members.filter(func(id: StringName) -> bool: return storeys.hides(id)).size() if storeys != null else 0


## One more of them comes in. With the settlement full, one of those who are there comes along. If
## there is no way in just now, they wait for the next moment.
func _send_in() -> void:
	var population := Population.find(self)
	var gate := _choose_gate()
	if gate == null or population == null or not population.spawn.is_valid():
		return
	var zombie: Zombie = null
	if population.count() < SandboxSettings.active.zombie_maximum:
		var at := PathFollower.nearest_walkable(gate, gate.global_position + Iso.to_screen(Vector2.from_angle(rng.randf() * TAU) * APART_M * rng.randf()))
		zombie = population.spawn.call(at, gate.config) as Zombie
	else:
		zombie = _find_idler()
	if zombie == null:
		return
	_to_come -= 1
	_members.append(zombie.entity_id)
	_lead(zombie, true)


func _find_idler() -> Zombie:
	for zombie: Zombie in get_tree().get_nodes_in_group(&"zombies"):
		if zombie.entity_id not in _members and zombie.state_id in [&"idle", &"roam"] and District.building_at(zombie) == null:
			return zombie
	return null


func _lead(zombie: Zombie, is_new := false) -> void:
	var home := Home.find(self)
	if home == null:
		return
	var place := home.get_centre()
	if not is_new:
		place += Iso.to_screen(Vector2.from_angle(rng.randf() * TAU) * AROUND_M)
	zombie.home = PathFollower.nearest_walkable(zombie, place)
	zombie.perception.set_lead(place)
	if is_new:
		var player := get_tree().get_first_node_in_group(&"player") as Player
		var is_quiet := player == null or not home.is_in_yard(player.global_position) and not home.is_inside(player.global_position)
		zombie.perception.is_sure = rng.randf() < sure * minf(home.get_exposure(), 1.0) * (sure_if_quiet if is_quiet else 1.0)
	zombie.change_state(&"search")


## Whoever has lost interest looks around once more, until it is over.
func _keep_at_it() -> void:
	var members := get_members()
	if _clock.minutes >= _ends_at or (_to_come <= 0 and members.is_empty() and _count_in_block() == 0):
		_end(members)
		return
	for zombie in members:
		if zombie.state_id in [&"idle", &"roam"]:
			_lead(zombie)


func _end(members: Array[Zombie]) -> void:
	var population := Population.find(self)
	for zombie in members:
		if zombie.state_id not in Zombie.HUNTING and population != null:
			population.send_away(zombie)
	var fallen := number - _to_come - members.size() - _count_in_block()
	_members.clear()
	_to_come = 0
	plan(_clock.day + roundi(rng.randi_range(days_min, days_max) / clampf(SandboxSettings.active.hordes, 0.5, 2.0)))
	passed.emit(maxi(fallen, 0), number)


## They keep together: whatever way in is nearest to that of the first, and out of his sight.
func _choose_gate() -> SpawnPoint:
	var population := Population.find(self)
	var district := get_tree().get_first_node_in_group(&"district") as District
	if population == null or district == null:
		return null
	var gates: Array[SpawnPoint] = []
	for point in district.get_spawn_points():
		if district.is_at_edge(point.global_position) and not population.is_protected(point.global_position) and not population.is_in_view(point.global_position, population.config.keep_away_m) \
				and District.building_at_point(self, point.global_position) == null:
			gates.append(point)
	if gates.is_empty():
		return null
	if phase == Phase.QUIET or side.is_empty():
		return gates[rng.randi() % gates.size()]
	var same := gates.filter(func(point: SpawnPoint) -> bool: return name_side(point.global_position) == String(side))
	if same.is_empty():
		same = gates
	return same[rng.randi() % same.size()]


## The end of the settlement that `at` belongs to.
func name_side(at: Vector2) -> String:
	var marks := (get_tree().get_first_node_in_group(&"district") as District).get_node(^"Marks")
	var best := ""
	var nearest := INF
	for name_of_side in SIDES:
		var mark := marks.get_node_or_null(name_of_side) as Node2D
		if mark != null and Iso.distance(mark.global_position, at) < nearest:
			nearest = Iso.distance(mark.global_position, at)
			best = name_of_side
	return best


func _is_stormy() -> bool:
	var season := Season.find(self)
	if season != null and season.is_great_cold():
		return true
	var weather := Weather.find(self)
	var story := Story.find(self)
	return weather != null and weather.wind > 0.6 or story != null and (story.has_flag(&"front_coming") or story.has_flag(&"storm_warning") and not story.has_flag(&"storm_over"))


# --- saved games -----------------------------------------------------------------------------------

func save_state() -> Dictionary:
	return {phase = phase, day = day, hour = snappedf(hour, 0.01), number = number, side = side, members = _members.duplicate(), to_come = _to_come, ends_at = snappedf(_ends_at, 0.1)}


## An empty state is a new game, or one from before there were any. See _on_ticked().
func load_state(state: Dictionary) -> void:
	phase = clampi(int(state.get("phase", Phase.QUIET)), 0, Phase.size() - 1) as Phase
	day = int(state.get("day", 0))
	hour = float(state.get("hour", 0.0))
	number = int(state.get("number", 0))
	side = StringName(state.get("side", ""))
	_members.clear()
	for id: String in state.get("members", []):
		_members.append(StringName(id))
	_to_come = int(state.get("to_come", 0))
	_ends_at = float(state.get("ends_at", 0.0))
	_until_next = 0.0
	_until_look = LOOK_MINUTES
