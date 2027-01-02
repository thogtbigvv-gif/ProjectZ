class_name RoomClimate
extends Node2D
## The temperature of every room of a building. Rooms lose warmth through the walls, much
## faster through broken windows and open doors, share it with rooms next to them where a
## door stands open, and gain it from the fires inside.

## Nobody heats, but walls keep the wind off and hold on to the warmth of the day.
const SHELTER_DEGREES := 8.0
## And what the snow is worth that lies against them in the great cold.
const SNOW_DEGREES := 8.0
## Nobody heats beyond this: the last TAPER degrees come slower and slower.
const TOO_HOT := 34.0
const TAPER := 12.0
## How far from the front of a stove the next room is looked for, in tiles.
const BEHIND_TILES := 1.0
## Share of the difference in temperature that passes per game minute, in a room of
## REFERENCE_AREA tiles. Larger rooms react more slowly.
const THROUGH_DOOR := 1.0 / 16.0
const THROUGH_WINDOW := 1.0 / 55.0
const REFERENCE_AREA := 9.0
const OUTSIDE := -1

## In tiles, from the building's position. Where two overlap, the later one is meant.
@export var rooms: Array[Rect2i] = []
## Real floor area of each room in tiles, where that is not the area of the rectangle.
@export var areas := PackedFloat32Array()
## Doorways without a door, in screen pixels from the building's position.
@export var open_passages := PackedVector2Array()
## Game minutes until a room without a fire has lost two thirds of its extra warmth.
@export var holds_warmth_for := 120.0

## What people did about it: felt on the walls makes the warmth last this many times as long.
var insulation := 1.0
## Share of what passes through doorways that felt curtains keep back, 0 to 1.
var separation := 0.0

## One per room, in °C.
var temperatures := PackedFloat32Array()


class Opening:
	var a := OUTSIDE
	var b := OUTSIDE
	## A Door, a WindowPane, or null for a doorway that is always open.
	var node: Node2D

	func get_flow() -> float:
		if node is Door:
			return THROUGH_DOOR if (node as Door).is_open or (node as Door).is_broken else 0.0
		if node is WindowPane:
			return THROUGH_WINDOW if (node as WindowPane).is_broken else 0.0
		return THROUGH_DOOR


var _is_collected := false
var _openings: Array[Opening] = []
var _fires: Array[Array] = []
## Stoves on the other side of a wall of the room.
var _walls: Array[Array] = []
var _weather: Weather


func _ready() -> void:
	add_to_group(&"room_climates")
	_weather = Weather.find(self)
	temperatures.resize(rooms.size())
	temperatures.fill(_get_unheated())
	for _room in rooms:
		_fires.append([])
		_walls.append([])
	_collect.call_deferred()                # doors, windows and stoves must be ready first
	var clock := GameClock.find(self)
	if clock != null:
		clock.ticked.connect(_on_ticked)


## Index of the room at a global position, or OUTSIDE.
func get_room(point: Vector2) -> int:
	var tile := Iso.screen_to_tile(point - global_position)
	for i in range(rooms.size() - 1, -1, -1):
		if Rect2(rooms[i]).has_point(tile):
			return i
	return OUTSIDE


func get_temperature_at(point: Vector2) -> float:
	var room := get_room(point)
	return temperatures[room] if room != OUTSIDE else _get_outside()


## All rooms one can walk to from `room` without opening a door, itself included. Contains
## OUTSIDE if the way leads there. Nobody climbs through windows.
func get_connected_rooms(room: int) -> Array[int]:
	var found: Array[int] = [room]
	var next := 0
	while next < found.size():
		var here := found[next]
		next += 1
		for opening in _openings:
			if here == OUTSIDE or opening.node is WindowPane or opening.get_flow() <= 0.0 or here not in [opening.a, opening.b]:
				continue
			var there := opening.b if opening.a == here else opening.a
			if there not in found:
				found.append(there)
	return found


func count_broken_windows(in_rooms: Array[int]) -> int:
	return _openings.filter(func(opening: Opening) -> bool:
		return opening.node is WindowPane and (opening.node as WindowPane).is_broken and (opening.a in in_rooms or opening.b in in_rooms)).size()


func save_state() -> Dictionary:
	return {temperatures = Array(temperatures).map(func(value: float) -> float: return snappedf(value, 0.01))}


## Rooms the save does not know stay as cold as they are.
func load_state(state: Dictionary) -> void:
	var saved: Array = state.get("temperatures", [])
	for i in rooms.size():
		temperatures[i] = saved[i] if i < saved.size() else _get_unheated()


func _get_outside() -> float:
	return _weather.outdoor_temperature if _weather != null else Air.MILD


func _get_unheated() -> float:
	return _get_outside() + get_shelter()


## Degrees that it is warmer behind the walls than outside, without any fire.
func get_shelter() -> float:
	if _weather == null:
		return 0.0
	return SHELTER_DEGREES + (SNOW_DEGREES * _weather.season.depth if _weather.season != null else 0.0)


## The temperature a room settles at with a fire of this warmth day and night, with the doors shut and
## the snow as deep as it gets.
func expect(room: int, outside: float, fire_warmth: float) -> float:
	var unheated := outside + SHELTER_DEGREES + SNOW_DEGREES
	var gain := fire_warmth * _get_reaction(room) * holds_warmth_for * insulation
	var low := unheated
	var high := maxf(TOO_HOT, unheated)
	for _i in 24:                                # it gains less the warmer it is, so there is one such point
		var middle := (low + high) * 0.5
		if unheated + gain * clampf((TOO_HOT - middle) / TAPER, 0.0, 1.0) > middle:
			low = middle
		else:
			high = middle
	return low


## Nobody was there for so long. The fires burn down meanwhile, and the rooms get as cold, or as
## warm, as they would have. What was longer ago than LONG_AGO minutes makes no difference to them.
func pass_time(minutes: float) -> void:
	const LONG_AGO := 720.0
	const STEP := 2.0
	_collect()
	_burn(maxf(minutes - LONG_AGO, 0.0))
	minutes = minf(minutes, LONG_AGO)
	while minutes > 0.0:
		var passed := minf(STEP, minutes)
		minutes -= passed
		_advance(passed)
		_burn(passed)


func _burn(minutes: float) -> void:
	for fires in _fires:
		for fire: HeatSource in fires:
			fire.pass_time(minutes)


## Finds out which rooms each door and window lies between, and which room each fire is in.
func _collect() -> void:
	if _is_collected:
		return
	_is_collected = true
	var building := get_parent()
	for child in building.find_children("*", "Node2D", true, false):
		if child is Door:
			_add_opening((child as Door).get_centre(), child as Door)
		elif child is WindowPane:
			_add_opening((child as WindowPane).get_centre(), child as WindowPane)
		elif child is HeatSource:
			var room := get_room((child as HeatSource).global_position)
			if room != OUTSIDE:
				_fires[room].append(child)
				for behind in _get_rooms_behind(child as HeatSource, room):
					_walls[behind].append(child)
	for point in open_passages:
		_add_opening(global_position + point, null)


## The rooms on the other side of the wall a stove stands against.
func _get_rooms_behind(fire: HeatSource, room: int) -> Array[int]:
	var behind: Array[int] = []
	if fire.type.wall_share > 0.0:
		for step: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1)]:
			var other := get_room(fire.global_position + Iso.tile_to_screen(step * BEHIND_TILES))
			if other not in [OUTSIDE, room] and other not in behind:
				behind.append(other)
	return behind


func _add_opening(centre: Vector2, node: Node2D) -> void:
	for step: Vector2 in [Vector2(0, 0.4), Vector2(0.4, 0)]:
		var opening := Opening.new()
		opening.a = get_room(centre - Iso.tile_to_screen(step))
		opening.b = get_room(centre + Iso.tile_to_screen(step))
		opening.node = node
		if opening.a != opening.b:
			_openings.append(opening)
			return


func _on_ticked() -> void:
	_advance(GameClock.TICK_MINUTES)


func _advance(minutes: float) -> void:
	var change := PackedFloat32Array()
	change.resize(rooms.size())
	var outside := _get_outside()
	for i in rooms.size():
		change[i] = (_get_unheated() - temperatures[i]) / (holds_warmth_for * insulation)
		var share := _get_reaction(i) * clampf((TOO_HOT - temperatures[i]) / TAPER, 0.0, 1.0)
		for fire: HeatSource in _fires[i]:
			change[i] += fire.get_warmth() * share
		for fire: HeatSource in _walls[i]:
			change[i] += fire.get_warmth() * fire.type.wall_share * share
	for opening in _openings:
		var flow := opening.get_flow()
		if opening.node is not WindowPane and opening.a != OUTSIDE and opening.b != OUTSIDE:
			flow *= 1.0 - separation
		if flow <= 0.0:
			continue
		var at_a := temperatures[opening.a] if opening.a != OUTSIDE else outside
		var at_b := temperatures[opening.b] if opening.b != OUTSIDE else outside
		if opening.a != OUTSIDE:
			change[opening.a] += (at_b - at_a) * flow * _get_reaction(opening.a)
		if opening.b != OUTSIDE:
			change[opening.b] += (at_a - at_b) * flow * _get_reaction(opening.b)
	for i in rooms.size():
		temperatures[i] += change[i] * minutes


func _get_reaction(room: int) -> float:
	return REFERENCE_AREA / (areas[room] if room < areas.size() else float(rooms[room].get_area()))
