class_name HomeSite
extends Node
## Shows what is being built in and around the home: where it will stand while he thinks about it,
## how it comes together piece by piece once it is finished, and, for what can only be seen from the
## street, the house from outside. Changes nothing but the picture. Child of Home.

## The ghost of what is not there yet.
const GHOST := Color(0.72, 1.0, 1.12)
const GHOST_ALPHA := Vector2(0.62, 0.95)
const PULSE_SECONDS := 1.5
## Between one piece and the next, and for all of them together.
const PIECE_SECONDS := 0.13
const PIECES_SECONDS := 1.3
## Until the eye has arrived, and as long as it stays afterwards.
const LOOK_SECONDS := 0.35
const STAY_SECONDS := 0.9
## Further than this he does not look away from himself.
const GLANCE_M := 8.0
## From further away nobody sees it.
const WATCHED_FROM_M := 20.0
const DUST := Color("b9b2a3")
const DUST_COUNT := 9
## While he works a few shavings fly where it will stand.
const SHAVINGS_GAP := 0.9
const SHAVINGS := Color("a98a62")
const WORKS_GHOST_ALPHA := 0.95

## What is shown as a ghost, or null, and which step of it.
var upgrade: HomeUpgrade
var level := 0

var _ghosts: Array[Node2D] = []
## Where the pieces are, on the ground.
var _places := PackedVector2Array()
var _is_outside := false
## Of the work that is being done, or null.
var _task: TaskComponent
var _shavings_left := 0.0
var _time := 0.0

## Pieces that still have to come: [when, which part or null, index, place].
var _pending: Array[Array] = []
var _parts: Array[UpgradePart] = []
var _revealed := 0.0
var _reveal_ends := 0.0
var _player: Player

@onready var _home: Home = get_parent()


func _process(delta: float) -> void:
	_time += delta
	if not _ghosts.is_empty():
		_breathe(delta)
	if is_revealing():
		_go_on(delta)


# --- before -----------------------------------------------------------------------------------------

## Shows where the next step of it will be. Nothing of it can be touched.
func preview(new_upgrade: HomeUpgrade) -> void:
	var wanted := mini(_home.get_level(new_upgrade.id) + 1, new_upgrade.levels)
	if new_upgrade == upgrade and wanted == level:
		return
	clear()
	finish()
	upgrade = new_upgrade
	level = wanted
	_collect_places()
	if _home.get_level(upgrade.id) < level:
		for part in _find_parts(upgrade.id, level):
			_haunt(part.make_ghost(), part.place_ghost)
		match upgrade.id:
			&"door":
				for door in _home.get_outer_doors():
					_haunt(door.get_iron(level).instantiate() as Node2D, door.add_child)
			&"windows":
				for window in _home.get_windows():
					_haunt(window.make_ghost(1.0 + upgrade.get_effect(&"boards", level)), window.place_ghost)
		for window in _home.get_windows():
			var cladding := window.get_cladding(upgrade.id, level)
			if cladding != window.cladding:
				_haunt(window.make_ghost(window.strength, cladding), window.place_ghost)
	_show_from_outside(upgrade.get_step(level).is_outside)


func clear() -> void:
	for ghost in _ghosts:
		if is_instance_valid(ghost):
			ghost.queue_free()
	_ghosts.clear()
	_places.clear()
	upgrade = null
	level = 0
	_task = null
	if not is_revealing():
		_show_from_outside(false)


## He works on it until `task` ends. The ghost becomes denser meanwhile.
func accompany(new_upgrade: HomeUpgrade, task: TaskComponent) -> void:
	preview(new_upgrade)
	_show_from_outside(false)                # he wants to see who comes in meanwhile
	_task = task
	_shavings_left = SHAVINGS_GAP
	if not task.ended.is_connected(_on_task_ended):
		task.ended.connect(_on_task_ended, CONNECT_ONE_SHOT)


## Everything there is to see of it, in global coordinates. Without an upgrade the whole house.
func get_area() -> Rect2:
	if _places.is_empty() or upgrade != null and upgrade.get_step(level).is_outside:
		var size := Vector2(_home.building.footprint)
		var far := Iso.tile_to_screen(Vector2(0, size.y)).x
		return Rect2(_home.building.global_position + Vector2(far, 0), Vector2(Iso.tile_to_screen(Vector2(size.x, 0)).x - far, Iso.tile_to_screen(size).y))
	var area := Rect2(_places[0], Vector2.ZERO)
	for place in _places:
		area = area.expand(place)
	if upgrade != null:
		for part in _find_parts(upgrade.id, level):
			area = area.expand(part.get_middle() - Vector2(0, part.height_px))
	return area


func _on_task_ended(_is_completed: bool) -> void:
	if _task != null:
		clear()


func _haunt(ghost: Node2D, place: Callable) -> void:
	place.call(ghost)
	WorldLight.set_place(ghost, WorldLight.ANYWHERE)
	ghost.modulate = Color(GHOST, GHOST_ALPHA.x)
	_ghosts.append(ghost)


func _breathe(delta: float) -> void:
	var wave := 0.5 - 0.5 * cos(_time * TAU / PULSE_SECONDS)
	var alpha := lerpf(GHOST_ALPHA.x, GHOST_ALPHA.y, wave)
	if _task != null:
		alpha = lerpf(alpha * 0.6, WORKS_GHOST_ALPHA, _task.progress)
		_shavings_left -= delta
		if _shavings_left <= 0.0 and not _places.is_empty():
			_shavings_left = SHAVINGS_GAP
			_dust(_places[randi() % _places.size()], SHAVINGS, 4)
	for ghost in _ghosts:
		if is_instance_valid(ghost):
			ghost.modulate.a = alpha


func _collect_places() -> void:
	_places.clear()
	for part in _find_parts(upgrade.id, level):
		_places.append_array(_get_places(part))
	match upgrade.id:
		&"door":
			for door in _home.get_outer_doors():
				_places.append(door.get_centre())
		&"windows":
			for window in _home.get_windows():
				_places.append(window.get_centre())


# --- afterwards -------------------------------------------------------------------------------------

## Step `built` of it is there, and the rules know: now it is shown how it comes together. Anybody
## who walks away meanwhile sees it finished.
func reveal(built: HomeUpgrade, built_level: int) -> void:
	clear()
	finish()
	_player = get_tree().get_first_node_in_group(&"player") as Player
	if _player == null or Iso.distance(_player.global_position, _home.get_centre()) > WATCHED_FROM_M or Condition.get_threat(_player) == Shelter.Threat.HUNTED:
		return
	upgrade = built
	level = built_level
	_collect_places()
	_parts = _find_parts(built.id, built_level)
	var order: Array[Array] = []
	for part in _parts:
		if part is UpgradeTiles:
			(part as UpgradeTiles).begin_reveal()
		var places := _get_places(part)
		for i in part.get_pieces():
			order.append([0.0, part, i, places[i]])
	if order.is_empty():
		for place in _places:
			order.append([0.0, null, 0, place])
	var area := get_area()
	upgrade = null
	level = 0
	_places.clear()
	if order.is_empty():
		return
	order.sort_custom(func(a: Array, b: Array) -> bool: return (a[3] as Vector2).x < (b[3] as Vector2).x)
	var gap := minf(PIECE_SECONDS, PIECES_SECONDS / order.size())
	for i in order.size():
		order[i][0] = LOOK_SECONDS + gap * i
	_pending = order
	_revealed = 0.0
	_reveal_ends = LOOK_SECONDS + gap * order.size() + STAY_SECONDS
	_look_at(area.get_center())
	_show_from_outside(built.get_step(built_level).is_outside)


func is_revealing() -> bool:
	return _reveal_ends > 0.0


## Seconds until everything has been shown.
func get_time_left() -> float:
	return maxf(_reveal_ends - _revealed, 0.0)


## At once what is still to come.
func finish() -> void:
	if not is_revealing():
		return
	_reveal_ends = 0.0
	_revealed = 0.0
	_pending.clear()
	for part in _parts:
		if is_instance_valid(part):
			part.finish_reveal()
	_parts.clear()
	_look_at(Vector2.INF)
	_show_from_outside(false)


func _go_on(delta: float) -> void:
	if not is_instance_valid(_player) or not _player.get_wanted_move().is_zero_approx():
		finish()
		return
	_revealed += delta
	while not _pending.is_empty() and _revealed >= _pending[0][0]:
		var piece: Array = _pending.pop_front()
		if piece[1] != null and is_instance_valid(piece[1]):
			(piece[1] as UpgradePart).reveal(piece[2])
		_dust(piece[3], DUST, DUST_COUNT)
		Sounds.play(&"drop", piece[3], _player, 0.0)     # he was heard while he worked, not again now
	if _revealed >= _reveal_ends:
		finish()


func _look_at(point: Vector2) -> void:
	var camera := get_viewport().get_camera_2d() as IsoCamera
	if camera != null:
		camera.glance = Vector2.ZERO if point == Vector2.INF else Iso.to_ground(point - _player.global_position).limit_length(GLANCE_M)


func _show_from_outside(is_wanted: bool) -> void:
	if _is_outside != is_wanted:
		_is_outside = is_wanted
		_home.building.is_seen_from_outside = is_wanted


func _dust(place: Vector2, tint: Color, count: int) -> void:
	var parent := _home.building.get_parent() as Node2D
	if parent != null:
		Burst.spawn(parent, parent.to_local(place), Vector2.UP, tint, count)


func _get_places(part: UpgradePart) -> PackedVector2Array:
	var result := PackedVector2Array()
	for i in part.get_pieces():
		result.append((part as UpgradeTiles).get_place(i) if part is UpgradeTiles else part.get_middle())
	return result


func _find_parts(id: StringName, from_level: int) -> Array[UpgradePart]:
	var result: Array[UpgradePart] = []
	for part: UpgradePart in get_tree().get_nodes_in_group(&"upgrade_parts"):
		if part.upgrade == id and part.from_level == from_level:
			result.append(part)
	return result
