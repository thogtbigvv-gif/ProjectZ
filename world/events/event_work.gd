class_name EventWork
extends RefCounted
## What events do, in words such as "shots east 3". Each of them works on what is really there:
## shots are heard by the zombies as well, a trail ends at something one can pick up, a door is
## open because it has been opened, and nobody comes out of nothing. The player may not be able
## to see it happen, but can always come and look.
##
## All of them return false, with nothing changed, if there is no place for it at the moment.

const WORDS: Array[String] = ["shots", "blast", "weather", "voice", "trail", "door", "leave", "herd", "steps", "behind_the_wall", "indoors", "pane", "lamp", "crate"]
## How far a shot at the end of the road reaches, and a blast behind the hills.
const SHOT_HEARD_M := 60.0
const BLAST_HEARD_M := 100.0
## Of a radio. Further away nobody would know that it had said something.
const EARSHOT_M := 9.0
## Between him and where a trail begins: outside of the picture, but on his way.
const TRAIL_FROM_M := 15.0
const TRAIL_TO_M := 21.0
const MOST_PRINTS := 90
const LEAST_PRINTS := 14
## Nothing changes nearer to him than this, in case he turns round.
const UNSEEN_M := 14.0
const NEARBY_M := 46.0
## He notices something from this near, for so many hours after it happened.
const NOTICED_M := 7.0
const FRESH_HOURS := 14.0
const LAMP_SEEN_M := 24.0
## What somebody has lost waits until he comes by. As long as so much of it does, nobody loses
## more: the settlement gives little.
const LOST := &"lost_things"
const MOST_LOST := 3

var _events: WorldEvents
var _rng: RandomNumberGenerator
var _tweens: Array[Tween] = []
## What there is for him to find: [x, y, topic, game minutes until it is old]
var _finds: Array[Array] = []


func _init(events: WorldEvents) -> void:
	_events = events
	_rng = events.rng


func run(word: String, value := "") -> bool:
	var words := value.split(" ", false)
	if _get_player() == null or _get_district() == null:
		return false
	match word:
		"shots": return _shots(words)
		"blast": return _blast(words[0])
		"weather": return _weather(StringName(words[0]), _rng.randf_range(float(words[1]), float(words[2])))
		"voice": return _voice(StringName(words[0]), float(words[1]))
		"trail": return _trail(words[0] == "walker", StringName(words[1]))
		"door": return _door(StringName(words[0]))
		"leave": return _leave(StringName(words[0]), _get_mark(words[1]), StringName(words[2]))
		"herd": return _herd(int(words[0]))
		"steps": return _steps()
		"behind_the_wall": return _behind_the_wall()
		"indoors": return _indoors()
		"pane": return _pane()
		"crate": return _crate()
		"lamp": return _lamp(_rng.randf_range(float(words[0]), float(words[1])))
	return false


# --- far away ---------------------------------------------------------------------------------------

## "shots <side> <number> [<number> ...]": salvoes with a pause between them.
func _shots(words: PackedStringArray) -> bool:
	const GAP_MIN := 0.45
	const GAP_MAX := 1.1
	const PAUSE := 2.6
	var at := _get_side(words[0])
	if at == Vector2.INF:
		return false
	var tween := _begin()
	for salvo in range(1, words.size()):
		for shot in int(words[salvo]):
			tween.tween_callback(_shoot.bind(at, shot == 0)).set_delay(PAUSE if shot == 0 and salvo > 1 else _rng.randf_range(GAP_MIN, GAP_MAX))
	tween.tween_callback(_say.bind(&"shots_signal" if words.size() > 2 else &"shots")).set_delay(1.6)
	return true


## Whoever hears it goes there, but once for every salvo is enough to think about it.
func _shoot(at: Vector2, is_first: bool) -> void:
	_play_far(&"far_shot", at)
	if is_first:
		NoiseBus.emit_noise(at, SHOT_HEARD_M, _events)


func _blast(side: String) -> bool:
	const JOLT_PX := 3.0
	var at := _get_side(side)
	if at == Vector2.INF:
		return false
	_play_far(&"far_blast", at)
	NoiseBus.emit_noise(at, BLAST_HEARD_M, _events)
	var camera := _events.get_viewport().get_camera_2d() as IsoCamera
	if camera != null:
		camera.jolt(Vector2.DOWN, JOLT_PX)
	if District.building_at(_get_player()) != null:
		Sounds.play_around(&"house_creak", _rng.randf() * TAU, 3.0)
	_begin().tween_callback(_say.bind(&"blast")).set_delay(2.4)
	return true


## It has a direction, but it comes from further away than anybody can walk.
func _play_far(sound: StringName, at: Vector2) -> void:
	Sounds.play_around(sound, Iso.to_ground(at - _get_ground_point()).angle(), SoundBank.get_event(sound).range_m * 0.45)


## An aeroplane, a chute, and somebody who hopes that there is anybody left. It hits the ground out of
## his sight, and all of them have heard it.
func _crate() -> bool:
	const LEAST_M := 24.0
	const MOST_M := 60.0
	const FALLS_SECONDS := 9.0
	const HEARD_M := 34.0
	var drops := ItemDrops.find(_events)
	if drops == null or _events.get_tree().get_nodes_in_group(&"ground_piles").any(func(pile: GroundPile) -> bool: return pile.kind == &"crate" and pile.is_unopened()):
		return false
	var here := _get_ground_point()
	var at := _find_open_place(here, LEAST_M, MOST_M)
	if at == Vector2.INF:
		return false
	var pile := drops.create_pile(at, &"", &"crate")
	pile.is_falling = true
	_play_far(&"far_plane", at)
	var tween := _begin()
	tween.tween_callback(func() -> void:
		pile.is_falling = false
		Sounds.play_around(&"body_fall", Iso.to_ground(at - here).angle(), 14.0)
		NoiseBus.emit_noise(at, HEARD_M, _events)
		_events.crate_fell.emit(pile)).set_delay(FALLS_SECONDS)
	return true


func _weather(type: StringName, hours: float) -> bool:
	var weather := Weather.find(_events)
	if weather == null or weather.type.id == type:
		return false
	weather.set_type(WeatherType.find(type), hours)
	return true


# --- voices -----------------------------------------------------------------------------------------

## The nearest radio speaks up, as loud as it was left. They hear it as well, `noise_m` away.
func _voice(topic: StringName, noise_m: float) -> bool:
	var player := _get_player()
	for radio: Node2D in _events.get_tree().get_nodes_in_group(&"radios"):
		if Iso.distance(radio.global_position, player.global_position) < EARSHOT_M and Storeys.level_of(radio, radio.global_position) == Storeys.level_of(player, player.global_position):
			if not _say(topic):
				return false
			Sounds.play(&"radio_voice", radio.global_position, null, noise_m)
			return true
	return false


# --- traces -----------------------------------------------------------------------------------------

## Footprints that pass not far from him and end where somebody lost something, or at one of them.
func _trail(leads_to_walker: bool, topic: StringName) -> bool:
	const TRIES := 8
	var player := _get_player()
	var footprints := Footprints.find(_events)
	if footprints == null or not _is_outdoors(player) or not leads_to_walker and _count_lost() >= MOST_LOST:
		return false
	for _i in TRIES:
		var goal := _find_open_place(player.global_position, TRAIL_TO_M, NEARBY_M)
		if goal == Vector2.INF:
			return false
		var walker := _find_walker(goal, NEARBY_M) if leads_to_walker else null
		if leads_to_walker and walker == null:
			return false
		var start := PathFollower.nearest_walkable(player, player.global_position + Iso.to_screen(Vector2.from_angle(_rng.randf() * TAU) * _rng.randf_range(TRAIL_FROM_M, TRAIL_TO_M)))
		var way := NavigationServer2D.map_get_path(player.get_world_2d().navigation_map, start, goal, true)
		if District.building_at_point(player, start) != null or way.size() < 2 or Iso.distance(way[-1], goal) > 1.0:
			continue
		var made := footprints.lay(way, MOST_PRINTS, _is_in_picture)
		if made < LEAST_PRINTS:
			continue
		if walker != null:
			walker.halt()
			walker.global_position = goal
			walker.reset_physics_interpolation()
			walker.home = goal
			walker.change_state(&"idle")
		else:
			_leave(LOST, goal, LOST)
		_add_find(_get_nearest(footprints, made, player.global_position), topic)
		return true
	return false


## A house that was shut is open. Either one of them has walked in since, or somebody has been
## there who is gone.
func _door(topic: StringName) -> bool:
	var player := _get_player()
	var somebody_was_there := _count_lost() < MOST_LOST
	var doors := _shuffle(_events.get_tree().get_nodes_in_group(&"doors").filter(func(door: Door) -> bool:
		return not (door.is_open or door.is_broken or door.is_locked or door.is_sealed or door.is_boarded) and _is_free(door.get_centre())))
	for door: Door in doors:
		var ahead := Iso.tile_to_screen(Vector2(0, 0.7) if door.axis == "n" else Vector2(0.7, 0))
		var inside := door.get_centre() + ahead
		var outside := door.get_centre() - ahead
		if District.building_at_point(player, inside) == null:
			inside = outside
			outside = door.get_centre() + ahead
		var building := District.building_at_point(player, inside)
		if building == null or District.building_at_point(player, outside) != null or building == District.building_at(player):
			continue
		var walker := _find_walker(outside, NEARBY_M * 0.7) if not somebody_was_there or _rng.randf() < 0.5 else null
		if walker == null and not somebody_was_there or not door.set_open(true):
			continue
		if walker != null:
			_send(walker, inside)
		else:
			_leave(LOST, inside, LOST)
		_add_find(door.get_centre(), topic)
		return true
	return false


## Something lies at `at` that was not there before.
func _leave(table: StringName, at: Vector2, topic: StringName) -> bool:
	var drops := ItemDrops.find(_events)
	if drops == null or at == Vector2.INF or _is_seen(at):
		return false
	var loot := load("res://data/loot/%s.tres" % table) as LootTable
	var pile := drops.create_pile(PathFollower.nearest_walkable(_get_player(), at))
	for stack in loot.roll(_rng, SandboxSettings.active.loot_amount):
		pile.container.get_grid().add(stack)
	pile.watch()
	if not topic.is_empty():
		_add_find(at, topic)
	return true


# --- the others ---------------------------------------------------------------------------------------

## Some who stood together leave for a part of the settlement where there are few of them, also
## if that is because somebody has cleared it.
func _herd(number: int) -> bool:
	const TOGETHER_M := 16.0
	const APART_M := 2.5
	var population := Population.find(_events)
	var leader := _find_walker(_get_ground_point(), INF)
	if population == null or leader == null:
		return false
	var group := _get_walkers().filter(func(zombie: Zombie) -> bool: return Iso.distance(zombie.global_position, leader.global_position) < TOGETHER_M)
	if group.size() < 2:
		return false
	var goal := Vector2.INF
	var fewest := INF
	for point in _shuffle(_get_open_places()).slice(0, 8):
		var far := Iso.distance(point, leader.global_position)
		var around := _get_walkers().filter(func(zombie: Zombie) -> bool: return Iso.distance(zombie.global_position, point) < TOGETHER_M).size()
		if far > TOGETHER_M and far < NEARBY_M and around < fewest:
			fewest = around
			goal = point
	if goal == Vector2.INF:
		return false
	group.sort_custom(func(a: Zombie, b: Zombie) -> bool: return Iso.distance(a.global_position, leader.global_position) < Iso.distance(b.global_position, leader.global_position))
	for zombie: Zombie in group.slice(0, number):
		var place := PathFollower.nearest_walkable(zombie, goal + Iso.to_screen(Vector2.from_angle(_rng.randf() * TAU) * APART_M * _rng.randf()))
		zombie.home = place
		_send(zombie, place)
	return true


## On the floor above or below somebody starts to walk, and finds the stairs.
func _steps() -> bool:
	var storeys := Storeys.find(_events)
	if storeys == null or storeys.level == 0:
		return false
	var from := storeys.traffic.send_somebody()
	if from.is_empty():
		return false
	Sounds.play(&"steps_above", from[1])
	_say(&"steps_above" if from[0] > storeys.level else &"steps_below")
	return true


## Behind a door of this floor somebody has noticed that he is there.
func _behind_the_wall() -> bool:
	var player := _get_player()
	var storeys := Storeys.find(_events)
	if storeys == null or storeys.level == 0:
		return false
	var building := District.building_at(player)
	for zombie: Zombie in _events.get_tree().get_nodes_in_group(&"zombies"):
		if building != null and building.contains(zombie.global_position) and _is_calm(zombie) and building.hides(zombie.global_position):
			_send(zombie, player.global_position)
			Sounds.play(&"body_fall", zombie.global_position, zombie)
			_say(&"behind_the_wall")
			return true
	return false


## The same in a house he walks past.
func _indoors() -> bool:
	const NEAR_M := 20.0
	var player := _get_player()
	if not _is_outdoors(player):
		return false
	for zombie: Zombie in _events.get_tree().get_nodes_in_group(&"zombies"):
		var building := District.building_at(zombie)
		if building != null and _is_calm(zombie) and Iso.distance(zombie.global_position, player.global_position) < NEAR_M:
			_send(zombie, player.global_position)
			Sounds.play(&"container_metal", zombie.global_position, zombie)
			_say(&"in_that_house")
			return true
	return false


## The storm pushes in a window of the floor he is on.
func _pane() -> bool:
	const LEAST_M := 2.0
	var player := _get_player()
	var building := District.building_at(player)
	if building == null:
		return false
	for pane: WindowPane in _shuffle(_events.get_tree().get_nodes_in_group(&"windows")):
		if building.is_ancestor_of(pane) and not pane.is_broken and not pane.is_boarded and Iso.distance(pane.get_centre(), player.global_position) > LEAST_M:
			pane.receive_hit(1.0, null)
			_say(&"pane")
			return true
	return false


## One lamp in the street comes on as if nothing had happened. They go and stand below it.
func _lamp(minutes: float) -> bool:
	const DRAWN_M := 20.0
	var here := _get_ground_point()
	for lamp: StreetLamp in _shuffle(_events.get_tree().get_nodes_in_group(&"street_lamps")):
		var far := Iso.distance(lamp.global_position, here)
		if lamp.is_lit or far > NEARBY_M or far < 4.0:
			continue
		lamp.burn(minutes)
		for zombie in _get_walkers():
			if Iso.distance(zombie.global_position, lamp.global_position) < DRAWN_M:
				_send(zombie, lamp.global_position)
		_add_find(lamp.global_position, &"lamp", LAMP_SEEN_M)
		return true
	return false


# --- what there is to find ----------------------------------------------------------------------------

func _add_find(at: Vector2, topic: StringName, near_m := NOTICED_M) -> void:
	_finds.append([at.x, at.y, String(topic), _events.get_minutes() + FRESH_HOURS * 60.0, near_m])


## He says so when he comes across something that is new. It is there without that, too.
func look_around() -> void:
	var player := _get_player()
	if _finds.is_empty() or player == null:
		return
	for find: Array in _finds.duplicate():
		var at := Vector2(find[0], find[1])
		if _events.get_minutes() > find[3] and find[2] != String(LOST):
			_finds.erase(find)
		elif Iso.distance(at, player.global_position) < find[4] and not _events.is_he_busy() and _say(StringName(find[2])):
			_finds.erase(find)


func _count_lost() -> int:
	return _finds.filter(func(find: Array) -> bool: return find[2] == String(LOST)).size()


func count_finds() -> int:
	return _finds.size()


func save_state() -> Array:
	return _finds.map(func(find: Array) -> Array: return [snappedf(find[0], 0.1), snappedf(find[1], 0.1), find[2], snappedf(find[3], 0.1), find[4]])


func load_state(state: Array) -> void:
	for tween in _tweens:
		tween.kill()
	_tweens.clear()
	_finds.clear()
	for find: Array in state:
		_finds.append(find.duplicate())


# --- who and where ----------------------------------------------------------------------------------------

func _say(topic: StringName) -> bool:
	var story := Story.find(_events)
	return story != null and story.remark(topic)


## Stops with the game, and is over with the session.
func _begin() -> Tween:
	_tweens = _tweens.filter(func(old: Tween) -> bool: return old.is_valid())
	_tweens.append(_events.create_tween())
	return _tweens[-1]


func _get_player() -> Player:
	return _events.get_tree().get_first_node_in_group(&"player") as Player


func _get_district() -> District:
	return _events.get_tree().get_first_node_in_group(&"district") as District


## Where he would be if he stood in the street.
func _get_ground_point() -> Vector2:
	var player := _get_player()
	var storeys := Storeys.find(_events)
	return storeys.fold(player.global_position, 0) if storeys != null and storeys.level > 0 else player.global_position


func _is_outdoors(who: Node2D) -> bool:
	return Storeys.level_of(who, who.global_position) == 0 and District.building_at(who) == null


## A side of the map, "any" of them, or INF.
func _get_side(side: String) -> Vector2:
	return _get_mark((["east", "west", "south", "north"] as Array[String])[_rng.randi() % 4] if side == "any" else side)


## A place with a name. See DistrictBaker.
func _get_mark(place: String) -> Vector2:
	var mark := _get_district().get_node_or_null("Marks/" + place) as Marker2D
	return mark.global_position if mark != null else Vector2.INF


func _is_in_picture(at: Vector2) -> bool:
	const MARGIN_PX := 24.0
	var view := _events.get_viewport()
	return Storeys.level_of(_events, _get_player().global_position) == 0 and view.get_visible_rect().grow(MARGIN_PX).has_point(view.get_canvas_transform() * at)


func _is_seen(at: Vector2) -> bool:
	var population := Population.find(_events)
	return population != null and population.is_in_view(at, UNSEEN_M)


## Out of doors or not, but near enough to matter, not in sight, and not the home of the two.
func _is_free(at: Vector2) -> bool:
	var population := Population.find(_events)
	return Storeys.level_of(_events, at) == 0 and Iso.distance(at, _get_ground_point()) < NEARBY_M and not _is_seen(at) and (population == null or not population.is_protected(at))


func _get_open_places() -> Array[Vector2]:
	var population := Population.find(_events)
	var result: Array[Vector2] = []
	for point in _get_district().get_spawn_points():
		if District.building_at_point(_events, point.global_position) == null and (population == null or not population.is_protected(point.global_position)):
			result.append(point.global_position)
	return result


func _find_open_place(from: Vector2, least_m: float, most_m: float) -> Vector2:
	for at: Vector2 in _shuffle(_get_open_places()):
		var far := Iso.distance(at, from)
		if far >= least_m and far <= most_m and not _is_seen(at):
			return at
	return Vector2.INF


## In the streets, with nothing on their minds.
func _get_walkers() -> Array[Zombie]:
	var result: Array[Zombie] = []
	for zombie: Zombie in _events.get_tree().get_nodes_in_group(&"zombies"):
		if _is_calm(zombie) and _is_outdoors(zombie):
			result.append(zombie)
	return result


## The nearest one that he cannot see, or null.
func _find_walker(from: Vector2, most_m: float) -> Zombie:
	var best: Zombie = null
	var nearest := most_m
	for zombie in _get_walkers():
		var far := Iso.distance(zombie.global_position, from)
		if far < nearest and not _is_seen(zombie.global_position):
			nearest = far
			best = zombie
	return best


func _is_calm(zombie: Zombie) -> bool:
	return zombie.state_id in [&"idle", &"roam"] and not zombie.is_queued_for_deletion()


## It goes there by itself, looks around, and stays closer to that place.
func _send(zombie: Zombie, to: Vector2) -> void:
	zombie.perception.set_lead(PathFollower.nearest_walkable(zombie, to))
	zombie.change_state(&"search")


## That of the last `number` footprints which is closest to `point`.
func _get_nearest(footprints: Footprints, number: int, point: Vector2) -> Vector2:
	var best := Vector2.INF
	for i in range(footprints.get_count() - number, footprints.get_count()):
		var at := footprints.get_point(i)
		if best == Vector2.INF or Iso.distance(at, point) < Iso.distance(best, point):
			best = at
	return best


func _shuffle(all: Array) -> Array:
	var result := all.duplicate()
	for i in range(result.size() - 1, 0, -1):
		var j := _rng.randi() % (i + 1)
		var other: Variant = result[i]
		result[i] = result[j]
		result[j] = other
	return result
