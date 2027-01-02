class_name HomeWatch
extends Node
## Lets those outside find the house now and then: drawn by smoke, by light in a window, or
## by chance. How often depends on who is around and on how well the house is kept, see
## Home.get_exposure(). While the brother sleeps or waits in it, SleepComponent does the same.

## Somebody is on the way here.
signal visited(zombie: Zombie)
## Somebody who looks for people has come close to the fence and touched the wire of the lookout's bell.
## `side` is "north", "east", "south" or "west".
signal approached(zombie: Zombie, side: StringName)

## Chance per hour that one zombie right outside comes to look; less the further away.
const CHANCE_PER_ZOMBIE := 0.008
const MOST_LIKELY := 0.14
const LOOK_MINUTES := 10.0
## At night they wander more, and light can be seen from further away.
const NIGHT := 1.5
const SMOKE := 1.25
## They are left alone on the first day until evening.
const PEACE_UNTIL_HOURS := 18.0
## Out of so many visitors one knows that somebody is in there, and tries the door.
const SURE := 0.45
const LISTEN_SECONDS := 0.5
## The bell has rung enough for a while.
const QUIET_SECONDS := 40.0

var rng := RandomNumberGenerator.new()
var is_paused := false

var _until_look := LOOK_MINUTES
var _listen_left := LISTEN_SECONDS
var _quiet_left := 0.0


func _ready() -> void:
	rng.randomize()
	var clock := GameClock.find(self)
	if clock != null:
		clock.ticked.connect(_on_ticked)


func _physics_process(delta: float) -> void:
	_quiet_left -= delta
	_listen_left -= delta
	if _listen_left <= 0.0:
		_listen_left = LISTEN_SECONDS
		if _quiet_left <= 0.0:
			_listen()


## Who is on the way to the house and already within reach of the bell's wires.
func _listen() -> void:
	var home := Home.find(self)
	var reach := home.get_value(&"watch") if home != null else 0.0
	if reach <= 0.0:
		return
	for zombie: Zombie in get_tree().get_nodes_in_group(&"zombies"):
		if zombie.is_unaware() or zombie.is_down():
			continue
		var gap := _get_gap(home, zombie.global_position)
		if gap != Vector2.ZERO and gap.length() * Iso.TILE_SIDE_M <= reach:
			_quiet_left = QUIET_SECONDS
			approached.emit(zombie, get_side(home, zombie.global_position))
			return


## The side of the yard that `point` is on: "north", "east", "south" or "west".
static func get_side(home: Home, point: Vector2) -> StringName:
	var gap := _get_gap(home, point)
	if gap == Vector2.ZERO:                      # in the yard
		gap = Iso.screen_to_tile(point - home.building.global_position) - Vector2(home.building.footprint) * 0.5
	return (&"east" if gap.x > 0.0 else &"west") if absf(gap.x) > absf(gap.y) else (&"south" if gap.y > 0.0 else &"north")


## From the fence to `point`, in tiles.
static func _get_gap(home: Home, point: Vector2) -> Vector2:
	var at := Iso.screen_to_tile(point - home.building.global_position)
	return at - at.clamp(Vector2(home.yard.position), Vector2(home.yard.end))


func _on_ticked() -> void:
	_until_look -= GameClock.TICK_MINUTES
	if _until_look > 0.0:
		return
	_until_look += LOOK_MINUTES
	var home := Home.find(self)
	var player := get_tree().get_first_node_in_group(&"player") as Player
	if is_paused or home == null or player == null or (player.sleep.is_active() and home.is_inside(player.global_position)):
		return
	if rng.randf() < 1.0 - pow(1.0 - get_risk(), LOOK_MINUTES / 60.0):
		send()


## Per game hour.
func get_risk() -> float:
	var home := Home.find(self)
	var clock := GameClock.find(self)
	if home == null or clock.minutes / 60.0 < PEACE_UNTIL_HOURS:
		return 0.0
	var season := Season.find(self)
	if season != null and season.is_shut_in():
		return 0.0
	var centre := home.get_centre()
	var risk := 0.0
	for zombie: Zombie in get_tree().get_nodes_in_group(&"zombies"):
		risk += CHANCE_PER_ZOMBIE * maxf(1.0 - Iso.distance(zombie.global_position, centre) / Shelter.AROUND_M, 0.0)
	var is_night := Daylight.brightness_at(self) < HomeLamp.DARK_BELOW
	if is_night:
		risk *= NIGHT
	elif home.get_stove() != null and home.get_stove().is_burning:
		risk *= SMOKE
	var weather := Weather.find(self)
	if weather != null:
		risk *= 1.0 - 0.5 * weather.wind
	if season != null:
		risk *= 1.0 - 0.6 * season.get_severity()
	return minf(risk * home.get_exposure(), MOST_LIKELY)


func send() -> Zombie:
	var home := Home.find(self)
	var visitor := Shelter.lead_to(home.building, home.get_centre(), rng)
	if visitor == null:
		return null
	visitor.perception.is_sure = rng.randf() < SURE
	Sounds.play(&"zombie_groan", visitor.global_position, visitor, 0.0)
	visited.emit(visitor)
	return visitor
