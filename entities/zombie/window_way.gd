class_name WindowWay
extends RefCounted
## The way to somebody indoors through a window: which one, and where one stands before and after it.

## Boards take so long that a detour of this many metres is no worse.
const BOARDS_M := 9.0
const GLASS_M := 1.5
## Only the nearest ones are looked at closely.
const LOOK_AT := 3

var window: WindowPane
var outside := Vector2.ZERO
var inside := Vector2.ZERO
## All the way to the prey in metres, with what the window costs.
var length := INF


## The shortest way for `zombie` to `prey`, or null if none is shorter than `longest_m`. Leads only into
## rooms from which no closed door is between the window and the prey. Nobody finds a way into houses
## with people in them, nor to the upper floors.
static func find(zombie: Zombie, prey: Vector2, longest_m: float) -> WindowWay:
	var building := District.building_at_point(zombie, prey)
	if building == null or building.is_closed or building.is_storey():
		return null
	var climate := building.get_climate()
	var rooms: Array[int] = climate.get_connected_rooms(climate.get_room(prey)) if climate != null else [] as Array[int]
	var ways: Array[WindowWay] = []
	for window: WindowPane in zombie.get_tree().get_nodes_in_group(&"windows"):
		if not building.is_ancestor_of(window):
			continue
		var way := WindowWay.new()
		way.window = window
		way.length = Iso.distance(zombie.global_position, window.get_centre()) + Iso.distance(window.get_centre(), prey) \
				+ (0.0 if window.is_broken else BOARDS_M if window.is_boarded else GLASS_M)
		if way.length < longest_m:
			ways.append(way)
	ways.sort_custom(func(a: WindowWay, b: WindowWay) -> bool: return a.length < b.length)
	var best: WindowWay = null
	for way: WindowWay in ways.slice(0, LOOK_AT):
		if way._look_closely(zombie, building, climate, rooms, prey) and way.length < (longest_m if best == null else best.length):
			best = way
	return best


## The real way there. False if there is none.
func _look_closely(zombie: Zombie, building: Building, climate: RoomClimate, rooms: Array[int], prey: Vector2) -> bool:
	var normal := window.get_side(window.get_centre() + Iso.to_screen(Vector2.DOWN))
	var inwards := normal if building.contains(window.get_centre() + Iso.to_screen(normal * 0.3)) else -normal
	outside = window.get_stand(-inwards)
	inside = window.get_stand(inwards)
	if not outside.is_finite() or not inside.is_finite() or not building.contains(inside):
		return false
	if climate != null and climate.get_room(inside) not in rooms:
		return false
	length += PathFollower.measure(zombie, zombie.global_position, outside) - Iso.distance(zombie.global_position, window.get_centre())
	length += PathFollower.measure(zombie, inside, prey) - Iso.distance(window.get_centre(), prey)
	return is_finite(length)
