class_name Shelter
extends RefCounted
## How well protected somebody is where they stand: which rooms belong together behind
## closed doors, whether one can walk in from outside, and who is around. A snapshot.

## What the survivor has to fear from those around.
enum Threat { NONE, SEARCHED, HUNTED }

## Zombies further away than this never find a sleeper by accident. That is the whole settlement: with
## 40 m hardly anybody was ever near enough, since they keep away from the house by themselves.
const AROUND_M := 60.0
## Chance per hour that one zombie right outside comes to look; less the further away.
const CHANCE_PER_ZOMBIE := 0.008
const MOST_LIKELY := 0.25
## Hunters and searchers within this distance make resting impossible.
const HUNT_M := 25.0
const CLOSE_M := 8.0
## Where a visitor turns up.
const VISIT_FROM_M := 9.0
const VISIT_TO_M := 14.0
## Around fences and through gates it may be further, but not across half the district.
const LONGEST_WALK_M := 28.0

var building: Building
## Rooms one can get to without opening a door.
var rooms: Array[int] = []
## Indoors, with every way in closed.
var is_enclosed := false
var broken_windows := 0
## Somebody else is in there, or right beside them in plain sight.
var has_company := false
var is_hunted := false

var _who: Player


static func around(who: Player) -> Shelter:
	var shelter := Shelter.new()
	shelter._who = who
	shelter.building = District.building_at(who)
	var climate := shelter.building.get_climate() if shelter.building != null else null
	if climate != null:
		shelter.rooms = climate.get_connected_rooms(climate.get_room(who.global_position))
		shelter.is_enclosed = not RoomClimate.OUTSIDE in shelter.rooms
		shelter.broken_windows = climate.count_broken_windows(shelter.rooms)
	shelter.is_hunted = get_threat(who, HUNT_M) != Threat.NONE
	for zombie: Zombie in who.get_tree().get_nodes_in_group(&"zombies"):
		var distance := Iso.distance(zombie.global_position, who.global_position)
		if shelter._is_inside(zombie) or (distance < CLOSE_M and zombie.perception.has_clear_line(who.global_position)):
			shelter.has_company = true
	return shelter


## Whether anybody within `range_m` is after them, or looking for them.
static func get_threat(who: Player, range_m: float) -> Threat:
	var threat := Threat.NONE
	for zombie: Zombie in who.get_tree().get_nodes_in_group(&"zombies"):
		var is_hunting := zombie.state_id in Zombie.HUNTING
		if (is_hunting or zombie.state_id == &"search") and Iso.distance(zombie.global_position, who.global_position) < range_m:
			threat = Threat.HUNTED if is_hunting else maxi(threat, Threat.SEARCHED) as Threat
			if threat == Threat.HUNTED:
				break
	return threat


## Chance per hour that somebody finds the way here. Those who clear the neighbourhood,
## close the doors and look after the windows sleep well.
func get_risk() -> float:
	var season := Season.find(_who)
	if season != null and season.is_shut_in():
		return 0.0
	var risk := 0.0
	for zombie: Zombie in _who.get_tree().get_nodes_in_group(&"zombies"):
		risk += CHANCE_PER_ZOMBIE * maxf(1.0 - Iso.distance(zombie.global_position, _who.global_position) / AROUND_M, 0.0)
	var storeys := Storeys.find(_who)
	if storeys != null:                          # over the stairs
		risk += CHANCE_PER_ZOMBIE * storeys.traffic.count_ready(storeys.level_at(_who.global_position))
	if not is_enclosed:
		risk *= 3.0
	risk *= 1.0 + 0.6 * mini(broken_windows, 2)
	var home := Home.find(_who)
	if home != null and building == home.building:
		risk *= home.get_exposure()
	var weather := Weather.find(_who)
	if weather != null:
		risk *= 1.0 - 0.5 * weather.wind        # a storm covers every trace
	if season != null:
		risk *= 1.0 - 0.6 * season.get_severity()
	return minf(risk, MOST_LIKELY)


## Lets the nearest zombie outdoors that is not after somebody already find the way here: it turns up not far away and knows
## that somebody is there. Nobody is created. Null if there is none.
func send_visitor(rng: RandomNumberGenerator) -> Zombie:
	var storeys := Storeys.find(_who)
	if storeys != null and storeys.level_at(_who.global_position) > 0:
		return storeys.traffic.send_visitor()
	return lead_to(_who, _who.global_position, rng)


## The same for any place, such as the home. Whoever is awake does not see anybody appear or vanish: then
## it walks all the way.
static func lead_to(who: Node2D, place: Vector2, rng: RandomNumberGenerator) -> Zombie:
	var best: Zombie = null
	var nearest := AROUND_M
	for zombie: Zombie in who.get_tree().get_nodes_in_group(&"zombies"):
		var distance := Iso.distance(zombie.global_position, place)
		if distance < nearest and zombie.state_id not in Zombie.HUNTING and District.building_at(zombie) == null:
			nearest = distance
			best = zombie
	if best == null:
		return null
	if nearest > VISIT_TO_M:
		var start := _find_approach(who, place, rng)
		var population := Population.find(who)
		var player := who.get_tree().get_first_node_in_group(&"player") as Player
		if start == Vector2.INF:
			return null
		if population == null or player == null or player.sleep.is_active() \
				or not population.is_in_view(start, population.config.keep_away_m) and not population.is_in_view(best.global_position, population.config.keep_away_m):
			best.global_position = start
			best.reset_physics_interpolation()
	best.perception.set_lead(place)
	best.perception.is_sure = true              # worth breaking down a door for
	best.change_state(&"search")
	return best


## A place outdoors from which one can walk to `place`, or Vector2.INF.
static func _find_approach(who: Node2D, place: Vector2, rng: RandomNumberGenerator) -> Vector2:
	var map := who.get_world_2d().navigation_map
	var turn := rng.randf() * TAU
	for i in 12:
		var wanted := place + Iso.to_screen(Vector2.from_angle(turn + i * TAU / 12.0) * rng.randf_range(VISIT_FROM_M, VISIT_TO_M))
		var point := PathFollower.nearest_walkable(who, wanted)
		var distance := Iso.distance(point, place)
		if distance < VISIT_FROM_M - 1.0 or distance > VISIT_TO_M + 1.0 or District.building_at_point(who, point) != null:
			continue
		var path := NavigationServer2D.map_get_path(map, point, place, true)
		if not path.is_empty() and Iso.distance(path[path.size() - 1], place) < 1.5 and _get_length(path) <= LONGEST_WALK_M:
			return point
	return Vector2.INF


static func _get_length(path: PackedVector2Array) -> float:
	var length := 0.0
	for i in range(1, path.size()):
		length += Iso.distance(path[i - 1], path[i])
	return length


func _is_inside(zombie: Zombie) -> bool:
	return building != null and is_enclosed and building.contains(zombie.global_position) \
			and building.get_climate().get_room(zombie.global_position) in rooms
