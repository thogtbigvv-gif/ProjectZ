class_name Storeys
extends Node2D
## The floors of the block above the ground. Every one is a building of its own that stands on the
## same plane as the settlement, but far outside of it, so that collision, paths, sight, sound and
## saved positions work there without knowing about floors. Taking the stairs means being moved to
## the same spot of the block on the next one.
##
## Only the floor the player is on exists. Leaving it writes it down as a saved game would, and
## coming back restores it and catches up on what went by. The ground floor belongs to the district
## and is always there. Who comes after the player over the stairs is up to StairTraffic.

## The player is on another floor. Everything there is in place.
signal changed(level: int)

## Tiles between two floors.
const APART := 200
## Of the height of a floor.
const CLIMB_STAMINA := 4.0
const STEPS := 4
const STEP_SECONDS := 0.085
## Share of a noise that gets through a ceiling.
const THROUGH_CEILING := 0.5
## The loader starts with the floors one could go to next.
const LOOK_SECONDS := 0.5

## By level, the ground floor first.
@export var plans: Array[StoreyPlan] = []

## Where the player is: 0 is the ground floor and everything outside.
var level := 0
var traffic: StairTraffic
## capture.call(level) describes everything that is on a floor, restore.call(level, state) puts it
## back. See SessionState.
var capture: Callable
var restore: Callable

## Level -> what a floor was like when he left it, or null if nobody has been there.
var _states: Dictionary[int, Dictionary] = {}
var _floor: Building
var _view: SettlementView
var _curtain: Curtain
var _is_climbing := false
var _look_left := 0.0
var _scenes: Dictionary[int, PackedScene] = {}
## Floors the loader is busy with.
var _on_their_way: Dictionary[int, bool] = {}

@onready var _district: District = get_parent()


func _ready() -> void:
	add_to_group(&"storeys")
	_curtain = Curtain.new()
	add_child(_curtain)
	traffic = StairTraffic.new()
	traffic.name = "Traffic"
	traffic.storeys = self
	add_child(traffic)


## Those of the running session, or null, as in small tests.
static func find(node: Node) -> Storeys:
	return node.get_tree().get_first_node_in_group(&"storeys") as Storeys


## The floor a place in the world belongs to. 0 where there are none.
static func level_of(node: Node, point: Vector2) -> int:
	var storeys := find(node)
	return storeys.level_at(point) if storeys != null else 0


func level_at(point: Vector2) -> int:
	return clampi(roundi((Iso.screen_to_tile(point - global_position).x - plans[0].origin.x) / APART), 0, plans.size() - 1)


func get_plan(at: int) -> StoreyPlan:
	return plans[at] if at >= 0 and at < plans.size() else null


## The corner of the block on a floor, in global coordinates.
func get_origin(at: int) -> Vector2:
	return global_position + Iso.tile_to_screen(plans[at].origin)


## A place on a floor in global coordinates, given in tiles from the corner of the block.
func get_point(at: int, tile: Vector2) -> Vector2:
	return get_origin(at) + Iso.tile_to_screen(tile)


## The same spot of the block, or of the street in front of it, on the plane of another floor.
func fold(point: Vector2, to: int) -> Vector2:
	return point - get_origin(level_at(point)) + get_origin(to)


## Where something that is on another floor would be drawn if one could see it from here.
func project(point: Vector2) -> Vector2:
	return fold(point, level) + Vector2(0, (level - level_at(point)) * Iso.STOREY_PX)


## Where one stands on floor `to` after having come from floor `from`.
func get_landing(to: int, from: int) -> Vector2:
	return get_point(to, plans[to].from_below if from < to else plans[to].from_above)


## The part of a floor the camera may go to, in tiles.
func get_camera_bounds(at: int) -> Rect2:
	return Rect2(plans[at].origin, get_block().footprint).grow(-0.5)


func get_block() -> Building:
	for building: Building in get_tree().get_nodes_in_group(&"buildings"):
		if building.entity_id == plans[0].entity_id:
			return building
	return null


## Whether one can get up from the ground floor.
func is_open() -> bool:
	return get_tree().get_nodes_in_group(&"stairs").all(func(stairs: Stairs) -> bool: return not stairs.is_blocked)


# --- going there -----------------------------------------------------------------------------------

## Up or down the stairs, or, given `landing`, some other way.
func climb(player: Player, to: int, landing := Vector2.INF) -> void:
	if _is_climbing or get_plan(to) == null:
		return
	_is_climbing = true
	var flights := absi(to - level)
	player.stamina.spend(CLIMB_STAMINA * flights * player.get_load_effort())
	_play_steps(player)
	await _curtain.close()
	if is_instance_valid(player) and player.is_alive() and not player.sleep.is_active():
		go_to(player, to, landing)
	await _curtain.open()
	_is_climbing = false


## The change itself, all of it at once.
func go_to(player: Player, to: int, landing := Vector2.INF) -> void:
	var from := level
	if to == from:
		return
	traffic.follow(player, from, to)
	player.interaction.drop()
	player.interactor.let_go()
	if from > 0:
		_put_away(from)
	level = to
	if to > 0:
		_set_up(to)
	var at := landing if landing != Vector2.INF else get_landing(to, from)
	player.global_position = at
	player.reset_physics_interpolation()
	player.update_footing()
	if landing == Vector2.INF:
		player.face(Iso.to_ground(Iso.tile_to_screen(Vector2(0, 1))))
	_show_surroundings()
	changed.emit(to)


func is_climbing() -> bool:
	return _is_climbing


func _play_steps(player: Player) -> void:
	for i in STEPS:
		if i > 0:
			await get_tree().create_timer(STEP_SECONDS).timeout
		if is_instance_valid(player):
			Sounds.play(&"step_hard", player.global_position, player, -1.0, -2.0)


## What is known about the floors he has been to and is not on now, by level. Renewal writes into it.
func get_left_floors() -> Dictionary[int, Dictionary]:
	return _states


## Somebody who is in the block, but not on the floor that is there: on the stairs, or on one he has left.
func hides(zombie_id: StringName) -> bool:
	return traffic.has_climber(zombie_id) or _states.values().any(func(state: Dictionary) -> bool: return state.get("zombies", {}).has(String(zombie_id)))


func _put_away(at: int) -> void:
	var state: Dictionary = capture.call(at)
	state.seen = _get_veil().seen.duplicate()
	state.minutes = _get_minutes()
	_states[at] = state
	# Not at the end of the frame: what comes next asks who and what is there.
	for thing in get_things(at):
		thing.free()
	_floor = null


func _set_up(at: int) -> void:
	var plan := plans[at]
	_floor = _get_scene(at).instantiate() as Building
	_floor.entity_id = plan.entity_id
	_floor.position = Iso.tile_to_screen(plan.origin).round()
	_district.sorted.add_child(_floor)
	var state := get_state(at)
	restore.call(at, state)
	_get_veil().seen.assign(state.get("seen", []))
	if state.has("minutes"):
		_floor.get_climate().pass_time(maxf(_get_minutes() - state.minutes, 0.0))
	_states.erase(at)


## Everything that has to be gone when nobody is on a floor.
func get_things(at: int) -> Array[Node]:
	var found: Array[Node] = []
	for group: StringName in [&"buildings", &"zombies", &"corpses", &"ground_piles"]:
		for thing: Node2D in get_tree().get_nodes_in_group(group):
			if level_at(thing.global_position) == at:
				found.append(thing)
	return found


func _show_surroundings() -> void:
	var block := get_block()
	block.set_cut(level)
	block.set_view(Building.View.INSIDE if level == 0 and block.contains(_get_player().global_position) else Building.View.OUTSIDE, true)
	_district.finish_shading()
	if level == 0:
		if _view != null:
			_view.queue_free()
			_view = null
		return
	if _view == null:
		_view = SettlementView.new()
	_view.shift = get_origin(0) - get_origin(level) - Vector2(0, level * Iso.STOREY_PX)
	if not _view.is_inside_tree():
		add_child(_view)
	_floor.set_view(Building.View.INSIDE, true)
	_get_veil().look_at_once()


## True if a place outside is on the screen now, below the floor he is on.
func is_on_screen(point: Vector2, margin_px: float) -> bool:
	return _view != null and _view.get_visible_rect().grow(margin_px).has_point(point)


func _get_veil() -> Veil:
	return _floor.get_node(^"Veil") as Veil


func _get_minutes() -> float:
	var clock := GameClock.find(self)
	return snappedf(clock.minutes, 0.01) if clock != null else 0.0


func _get_player() -> Player:
	return get_tree().get_first_node_in_group(&"player") as Player


# --- floors nobody is on ----------------------------------------------------------------------------

## What a floor is like while nobody is there. May be changed. The first time it is asked for, those
## who were left behind on it are where they have been all the time.
func get_state(at: int) -> Dictionary:
	if not _states.has(at):
		var plan := plans[at]
		var zombies := {}
		for id in plan.residents:
			if SandboxSettings.active.zombie_amount >= plan.resident_amounts[id]:
				zombies[String(id)] = {type = "walker", position = SaveFile.pack_point(get_point(at, plan.residents[id]))}
		_states[at] = {zombies = zombies}
	return _states[at]


## Whether one gets from `point` to the stairs that lead to floor `to` without opening a door, and
## how far it is. INF if not.
func get_way(point: Vector2, to: int) -> float:
	var at := level_at(point)
	var foot := get_landing(at, to)
	var path := NavigationServer2D.map_get_path(get_world_2d().navigation_map, point, foot, true)
	if path.is_empty() or Iso.distance(path[path.size() - 1], foot) > 1.0:
		return INF
	var closed := _get_closed_doors(at)
	var length := 0.0
	for i in range(1, path.size()):
		length += Iso.distance(path[i - 1], path[i])
		for door in closed:
			if Iso.distance(Geometry2D.get_closest_point_to_segment(door, path[i - 1], path[i]), door) < 0.4:
				return INF
	return length


func _get_closed_doors(at: int) -> Array[Vector2]:
	var closed: Array[Vector2] = []
	if at == 0 or at == level:
		for door: Door in get_tree().get_nodes_in_group(&"doors"):
			if level_at(door.global_position) == at and not door.is_open and not door.is_broken:
				closed.append(door.get_centre())
		return closed
	var plan := plans[at]
	var known: Dictionary = get_state(at).get("doors", {})
	for id in plan.doors:
		var state: Dictionary = known.get("%s/%s" % [plan.entity_id, id], {})
		var is_passable: bool = id in plan.open_doors if state.is_empty() else state.get("open", false) or state.get("health", 1.0) <= 0.0
		if not is_passable:
			closed.append(get_point(at, plan.doors[id]))
	return closed


# --- being ready ----------------------------------------------------------------------------------

func _process(delta: float) -> void:
	_look_left -= delta
	if _look_left > 0.0:
		return
	_look_left = LOOK_SECONDS
	for at: int in _on_their_way.keys():
		if ResourceLoader.load_threaded_get_status(plans[at].scene) == ResourceLoader.THREAD_LOAD_LOADED:
			_get_scene(at)
	var player := _get_player()
	if player == null or (level == 0 and not get_block().contains(player.global_position)):
		return
	for next: int in [level + 1, level - 1]:
		if next > 0 and next < plans.size() and not _scenes.has(next) and not _on_their_way.has(next) and ResourceLoader.load_threaded_request(plans[next].scene) == OK:
			_on_their_way[next] = true


## What has been asked for has to be fetched, or the loader keeps it.
func _exit_tree() -> void:
	for at: int in _on_their_way.keys():
		_get_scene(at)


func _get_scene(at: int) -> PackedScene:
	if not _scenes.has(at):
		var path := plans[at].scene
		_scenes[at] = (ResourceLoader.load_threaded_get(path) if _on_their_way.erase(at) else load(path)) as PackedScene
	return _scenes[at]


# --- saved games ------------------------------------------------------------------------------------

func save_state() -> Dictionary:
	var floors := {}
	for at in _states:
		floors[str(at)] = _states[at]
	if level > 0:
		var here: Dictionary = capture.call(level)
		here.seen = _get_veil().seen.duplicate()
		here.minutes = _get_minutes()
		floors[str(level)] = here
	return {level = level, is_open = is_open(), floors = floors, traffic = traffic.save_state()}


## An empty state is that of a new game, or of one from before 0.7.2: nobody has been up there.
## To be called before the player is put where they were.
func load_state(state: Dictionary) -> void:
	_states.clear()
	for key: String in state.get("floors", {}):
		var at := int(key)
		if at > 0 and at < plans.size():
			_states[at] = _with_whole_rooms((state.floors[key] as Dictionary).duplicate())
	if state.get("is_open", false):
		for stairs: Stairs in get_tree().get_nodes_in_group(&"stairs"):
			stairs.clear()
	level = clampi(int(state.get("level", 0)), 0, plans.size() - 1)
	if level > 0:
		_set_up(level)
	traffic.load_state(state.get("traffic", {}))


## Once the player is in place.
func show_surroundings() -> void:
	if level > 0:
		_show_surroundings()


## JSON knows no whole numbers.
func _with_whole_rooms(state: Dictionary) -> Dictionary:
	state.seen = (state.get("seen", []) as Array).map(func(room: Variant) -> int: return int(room))
	return state
