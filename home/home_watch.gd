class_name HomeWatch
extends Node
## Lets those outside find the house now and then: drawn by smoke, by light in a window, or
## by chance. How often depends on who is around and on how well the house is kept, see
## Home.get_exposure(). While the brother sleeps in it, SleepComponent does the same.

## Somebody is on the way here.
signal visited(zombie: Zombie)

## Chance per hour that one zombie right outside comes to look; less the further away.
const CHANCE_PER_ZOMBIE := 0.014
const MOST_LIKELY := 0.14
const LOOK_MINUTES := 10.0
## At night they wander more, and light can be seen from further away.
const NIGHT := 1.5
const SMOKE := 1.25
## They are left alone on the first day until evening.
const PEACE_UNTIL_HOURS := 18.0
## Out of so many visitors one knows that somebody is in there, and tries the door.
const SURE := 0.45

var rng := RandomNumberGenerator.new()
var is_paused := false

var _until_look := LOOK_MINUTES


func _ready() -> void:
	rng.randomize()
	var clock := GameClock.find(self)
	if clock != null:
		clock.ticked.connect(_on_ticked)


func _on_ticked() -> void:
	_until_look -= GameClock.TICK_MINUTES
	if _until_look > 0.0:
		return
	_until_look += LOOK_MINUTES
	var home := Home.find(self)
	var player := get_tree().get_first_node_in_group(&"player") as Player
	if is_paused or home == null or player == null or (player.sleep.mode == SleepComponent.Mode.SLEEP and home.is_inside(player.global_position)):
		return
	if rng.randf() < 1.0 - pow(1.0 - get_risk(), LOOK_MINUTES / 60.0):
		send()


## Per game hour.
func get_risk() -> float:
	var home := Home.find(self)
	var clock := GameClock.find(self)
	if home == null or clock.minutes / 60.0 < PEACE_UNTIL_HOURS:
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
