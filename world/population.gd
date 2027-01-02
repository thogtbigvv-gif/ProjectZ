class_name Population
extends Node
## Who is out there, over days. Those who fell are replaced one by one, by others who come in
## along the roads or through the forest: slowly, away from the player and their home, and not
## where somebody has cleared up lately. And those who are there do not stay where they are: now
## and then one of them moves on to a part of the settlement where there are fewer.
##
## It only decides whether, when and where. The zombies themselves are made by Main and behave
## like all the others. Looks around once per LOOK_MINUTES, so it costs nothing in between.

signal arrived(zombie: Zombie)

const LOOK_MINUTES := 15.0
## Around the screen. A zombie is about 50 pixels tall.
const SCREEN_MARGIN_PX := 64.0
## Whoever is on foot anyway may also pass through where somebody fell just now.
const LEAST_OPEN := 0.08


class Fallen:
	var at := Vector2.ZERO
	## On the GameClock.
	var minutes := 0.0


@export var config: PopulationConfig

## Main.spawn_zombie(). Without it nobody comes.
var spawn := Callable()
var rng := RandomNumberGenerator.new()
var is_paused := false

var _fallen: Array[Fallen] = []
## Spawn points of the version that wrote the save.
var _known_points: Array = []
var _until_look := LOOK_MINUTES
## Nobody comes before this moment.
var _next_from := 0.0

@onready var _clock := GameClock.find(self)


func _ready() -> void:
	add_to_group(&"population")
	rng.randomize()
	if _clock != null:
		_clock.ticked.connect(_on_ticked)


## That of the running session, or null, as in small tests.
static func find(node: Node) -> Population:
	return node.get_tree().get_first_node_in_group(&"population") as Population


func _on_ticked() -> void:
	_until_look -= GameClock.TICK_MINUTES
	if _until_look <= 0.0:
		_until_look += LOOK_MINUTES
		look_around(LOOK_MINUTES / 60.0)


# --- how many ---------------------------------------------------------------------------------

## So many there would be by now if nobody had done anything about it.
func get_wanted() -> int:
	var at_start := _get_district().get_spawn_points().filter(func(point: SpawnPoint) -> bool: return point.is_wanted()).size()
	var growth := minf(1.0 + config.growth_per_day * (_clock.day - 1), config.most_growth)
	return mini(floori(at_start * growth), SandboxSettings.active.zombie_maximum)


func count() -> int:
	return _get_zombies().size()


## Those outdoors within `range_m` of a place.
static func count_near(node: Node, at: Vector2, range_m: float) -> int:
	return node.get_tree().get_nodes_in_group(&"zombies").filter(func(zombie: Zombie) -> bool:
		return Iso.distance(zombie.global_position, at) < range_m and zombie.building == null).size()


# --- when ---------------------------------------------------------------------------------------

## `hours` have passed since the last time. Whoever came is returned.
func look_around(hours: float) -> Zombie:
	if not spawn.is_valid() or _get_district() == null:
		return null
	_forget()
	_clear_emptied()
	_bury()
	var season := Season.find(self)
	if season != null and season.is_shut_in():   # nobody walks in this
		return null
	_move_on(hours)
	var missing := get_wanted() - count()
	if is_paused or missing <= 0 or _clock.minutes < _next_from:
		return null
	if rng.randf() >= 1.0 - exp(-missing * hours / config.return_hours):
		return null
	return let_in()


## One more, if there is a place for them now.
func let_in() -> Zombie:
	var player := _get_player()
	if count() >= SandboxSettings.active.zombie_maximum or (player != null and Shelter.get_threat(player, config.hunt_m) == Shelter.Threat.HUNTED):
		return null
	var district := _get_district()
	var point := _choose(district.get_spawn_points(), func(one: SpawnPoint) -> float:
		return get_chance(one.global_position) * (config.edge_share if district.is_at_edge(one.global_position) else 1.0))
	# Where little speaks for it, it happens seldom, also when every other place is worse.
	if point == null or rng.randf() >= get_chance(point.global_position):
		return null
	var zombie := spawn.call(point.position, point.config) as Zombie
	if district.is_at_edge(point.global_position):
		_walk_in(zombie)
	_next_from = _clock.minutes + config.least_gap_hours * 60.0
	arrived.emit(zombie)
	return zombie


## Loses interest, and goes to live somewhere else in the settlement.
func send_away(zombie: Zombie) -> void:
	_walk_in(zombie)
	zombie.perception.forget()
	zombie.change_state(&"roam")


## Whoever has been in one place for long goes on to another, on foot like everybody else. So a street
## that he has cleared does not stay empty because its neighbours never leave theirs.
func _move_on(hours: float) -> void:
	if is_paused:
		return
	for zombie: Zombie in _get_zombies():
		if zombie.is_unaware() and rng.randf() < 1.0 - exp(-hours / config.move_on_hours) and District.building_at(zombie) == null:
			_walk_in(zombie)


## Whoever comes from outside is on the way to somewhere in the settlement.
func _walk_in(zombie: Zombie) -> void:
	var district := _get_district()
	var goal := _choose(district.get_spawn_points(), func(one: SpawnPoint) -> float:
		var at := one.global_position
		if district.is_at_edge(at) or is_protected(at) or District.building_at_point(self, at) != null:
			return 0.0
		return maxf(get_openness(at), LEAST_OPEN) * _get_room(at))
	if goal != null:
		zombie.home = goal.global_position


func _choose(points: Array[SpawnPoint], get_weight: Callable) -> SpawnPoint:
	var index := rng.rand_weighted(PackedFloat32Array(points.map(get_weight)))
	return points[index] if index >= 0 else null


# --- where ----------------------------------------------------------------------------------------

## 0 = nobody may turn up at `at`, 1 = nothing speaks against it.
func get_chance(at: Vector2) -> float:
	if is_protected(at) or not _is_open(at):
		return 0.0
	var chance := (1.0 if _get_district().is_at_edge(at) else get_openness(at)) * _get_room(at)
	return chance if chance > 0.0 and not is_in_view(at, config.keep_away_m) else 0.0


## The home, its yard and the street in front of it, and houses that others live in.
func is_protected(at: Vector2) -> bool:
	var home := Home.find(self)
	if home != null and (home.is_inside(at) or home.is_in_yard(at) or Iso.distance(at, home.get_centre()) < config.home_m):
		return true
	var building := District.building_at_point(self, at)
	return building != null and building.is_closed


## Whether the player could see somebody appear at `at`: closer than `least_m`, on the screen,
## or further away with nothing in between.
func is_in_view(at: Vector2, least_m: float) -> bool:
	var player := _get_player()
	if player == null:
		return false
	var storeys := Storeys.find(self)
	if storeys != null and storeys.level > 0:    # he looks down on it
		return Iso.distance(storeys.fold(player.global_position, 0), at) < least_m or storeys.is_on_screen(at, SCREEN_MARGIN_PX)
	var distance := Iso.distance(at, player.global_position)
	if distance < least_m:
		return true
	var view := get_viewport()
	if view.get_visible_rect().grow(SCREEN_MARGIN_PX).has_point(view.get_canvas_transform() * at):
		return true
	if distance > config.sight_m:
		return false
	var query := PhysicsRayQueryParameters2D.create(player.global_position, at, CollisionLayers.SIGHT)
	return player.get_world_2d().direct_space_state.intersect_ray(query).is_empty()


## How much a place has recovered since somebody fell near it: 0 = just cleared, 1 = like any other.
func get_openness(at: Vector2) -> float:
	var least := 1.0
	for one in _fallen:
		if Iso.distance(one.at, at) < config.quiet_m:
			least = minf(least, (_get_age(one.minutes) - config.quiet_hours) / config.fading_hours)
	return maxf(least, 0.0)


## Less the more of them are around already.
func _get_room(at: Vector2) -> float:
	var around := _get_zombies().filter(func(zombie: Zombie) -> bool: return Iso.distance(zombie.global_position, at) < config.crowd_m).size()
	return maxf(1.0 - around / float(config.crowd), 0.0)


## Nobody comes out of a house whose doors are shut. Whoever clears one and closes the door
## behind them has it to themselves.
func _is_open(at: Vector2) -> bool:
	var building := District.building_at_point(self, at)
	if building == null:
		return true
	var climate := building.get_climate()
	return climate != null and RoomClimate.OUTSIDE in climate.get_connected_rooms(climate.get_room(at))


# --- those who fell ------------------------------------------------------------------------------

func remember(corpse: Corpse) -> void:
	corpse.since = _clock.minutes
	if Storeys.level_of(self, corpse.global_position) > 0:
		return
	var one := Fallen.new()
	one.at = corpse.global_position
	one.minutes = _clock.minutes
	_fallen.append(one)


func _forget() -> void:
	_fallen.assign(_fallen.filter(func(one: Fallen) -> bool: return _get_age(one.minutes) < config.quiet_hours + config.fading_hours))


## Those that have nothing in them any more are gone the next day, wherever they are. Only whoever
## stands over one and is awake still finds it there.
func _clear_emptied() -> void:
	var player := _get_player()
	for body: Corpse in get_tree().get_nodes_in_group(&"corpses"):
		if body.is_queued_for_deletion():
			continue
		body.look(_clock.minutes)
		if not body.is_over(_clock.minutes):
			continue
		if player != null and not player.rest.is_asleep and Iso.distance(player.global_position, body.global_position) < config.stand_over_m:
			continue
		if Storeys.level_of(self, body.global_position) > 0 or is_in_view(body.global_position, config.keep_away_m):
			body.fade()
		else:
			body.queue_free()


## The snow covers the bodies, out of sight. Not those with something in them that somebody left there.
func _bury() -> void:
	var bodies: Array[Corpse] = []
	bodies.assign(_on_the_ground(&"corpses"))
	bodies.sort_custom(func(a: Corpse, b: Corpse) -> bool: return a.since < b.since)
	var left := bodies.size()
	for body in bodies:
		if _get_age(body.since) < (config.least_lie_hours if left > config.most_corpses else config.lie_hours):
			break                       # the others fell later
		if (not body.container.is_opened() or body.container.is_spent()) and not is_in_view(body.global_position, config.keep_away_m):
			body.queue_free()
			left -= 1


func _get_age(minutes: float) -> float:
	return (_clock.minutes - minutes) / 60.0


func _get_district() -> District:
	return get_tree().get_first_node_in_group(&"district") as District


func _get_player() -> Player:
	return get_tree().get_first_node_in_group(&"player") as Player


## Those on the upper floors of the block are nobody's replacement, and nobody replaces them.
func _get_zombies() -> Array[Node]:
	return _on_the_ground(&"zombies")


func _on_the_ground(group: StringName) -> Array[Node]:
	var storeys := Storeys.find(self)
	return get_tree().get_nodes_in_group(group).filter(func(one: Node2D) -> bool:
		return not one.is_queued_for_deletion() and (storeys == null or storeys.level_at(one.global_position) == 0))


# --- saved games -----------------------------------------------------------------------------------

func save_state() -> Dictionary:
	return {
		points = _get_district().get_spawn_points().map(func(point: SpawnPoint) -> String: return String(point.entity_id)),
		fallen = _fallen.map(func(one: Fallen) -> Array: return SaveFile.pack_point(one.at) + [snappedf(one.minutes, 0.01)]),
		until_look = snappedf(_until_look, 0.01), next_from = snappedf(_next_from, 0.01),
	}


## An empty state is that of a new game, or of one from before 0.7.
func load_state(state: Dictionary) -> void:
	_known_points = state.get("points", [])
	_until_look = clampf(state.get("until_look", LOOK_MINUTES), 0.0, LOOK_MINUTES)
	_next_from = state.get("next_from", 0.0)
	_fallen.clear()
	for saved: Array in state.get("fallen", []):
		var one := Fallen.new()
		one.at = SaveFile.unpack_point(saved.slice(0, 2))
		one.minutes = saved[2]
		_fallen.append(one)


## False for a point that has been added to the district since the game was saved. For older
## games it says so of all of them.
func knows(point: SpawnPoint) -> bool:
	return String(point.entity_id) in _known_points
