class_name SisterSenses
extends Node
## What she hears, who is there, and how safe that feels: the reasons for her fear.

## Something frightened her. `reason` is a dialogue topic such as "scared_noise".
signal startled(reason: StringName)
signal brother_left
## `hours` is how long he was away.
signal brother_came(hours: float)

const LOOK_SECONDS := 0.5
## Zombies in this distance from the house are heard through the walls.
const NEAR_HOUSE_M := 13.0
const LOUD_ENOUGH_M := 6.0
## One of them this close to her does harm, if it is not after somebody else.
const REACH_M := 1.3
const HARM_PER_SECOND := 5.0
## A scare is not repeated within this time.
const CALM_SECONDS := 14.0

## True while her brother is in the house.
var is_with_brother := true
## Somebody who does not belong there is in the house.
var has_intruder := false
var zombies_near := 0

var _look_left := 0.0
var _until_startled := 0.0

@onready var _sister: Sister = get_parent()


func _ready() -> void:
	NoiseBus.noise_made.connect(_on_noise)
	var clock := GameClock.find(self)
	if clock != null:
		clock.ticked.connect(_on_ticked)


func _physics_process(delta: float) -> void:
	_until_startled -= delta
	_look_left -= delta
	if _look_left <= 0.0:
		_look_left += LOOK_SECONDS
		look_around(LOOK_SECONDS)


## After loading: whoever was out when the game was saved does not leave once more.
func recall() -> void:
	var brother := _sister.get_brother()
	if _sister.home != null and brother != null:
		is_with_brother = _sister.home.is_inside(brother.global_position)


func look_around(seconds: float) -> void:
	var home := _sister.home
	var brother := _sister.get_brother()
	if home == null or brother == null:
		return
	var was_with := is_with_brother
	is_with_brother = home.is_inside(brother.global_position)
	if was_with and not is_with_brother:
		brother_left.emit()
	elif is_with_brother and not was_with:
		var hours := _sister.needs.hours_alone
		_sister.needs.hours_alone = 0.0
		brother_came.emit(hours)
	zombies_near = 0
	var had_intruder := has_intruder
	has_intruder = false
	for zombie: Zombie in get_tree().get_nodes_in_group(&"zombies"):
		if home.is_inside(zombie.global_position):
			has_intruder = true
			if Iso.distance(zombie.global_position, _sister.global_position) < REACH_M and zombie.state_id not in [&"chase", &"attack", &"down", &"stagger"]:
				_sister.receive_harm(HARM_PER_SECOND * seconds)
		if Iso.distance(zombie.global_position, home.building.to_global(Iso.tile_to_screen(Vector2(home.building.footprint) * 0.5))) < NEAR_HOUSE_M:
			zombies_near += 1
	if has_intruder and not had_intruder:
		_startle(&"scared_intruder", 70.0)
	_sister.needs.plenty = get_plenty()
	_sister.needs.unease = get_unease()


## A child of seven counts as well: what is on the shelves, and whether one's breath can be seen in the room.
func get_plenty() -> float:
	if _sister.home == null:
		return 0.0
	var days := Readiness.get_food_left(_sister, _sister.home.get_stores())
	var value := 4.0 if days >= 3.0 else -8.0 if days < 0.7 else 0.0
	var air := _sister.home.get_temperature()
	return value + (2.0 if air > 16.0 else -6.0 if air < 5.0 else 0.0)


## Where her fear settles as things are now.
func get_unease() -> float:
	var clock := GameClock.find(self)
	var hour := clock.hour if clock != null else 12.0
	var stove := _sister.home.get_stove() if _sister.home != null else null
	var weather := Weather.find(self)
	var value := 6.0 + zombies_near * 14.0
	if hour >= 19.0 or hour < 7.0:
		value += 10.0 + (0.0 if stove != null and stove.is_burning else 12.0)
	if weather != null:
		value += 14.0 * weather.wind
	if _sister.home != null:
		value += _sister.home.get_worry() - _sister.needs.plenty * 0.5
	var season := Season.find(self)
	if season != null:
		value += 6.0 * season.get_severity()
	if not is_with_brother:
		value += 10.0 + minf(_sister.needs.hours_alone, 8.0) * 3.0
	if _sister.has_comforter():
		value -= 12.0
	value -= _sister.needs.bond * 0.1
	return clampf(value, 0.0, 90.0) if not has_intruder else 95.0


func _on_ticked() -> void:
	if not is_with_brother:
		_sister.needs.hours_alone += GameClock.TICK_MINUTES / 60.0


func _on_noise(position: Vector2, radius_m: float, source: Node) -> void:
	if _sister.home == null or source == _sister or source is Player or radius_m < LOUD_ENOUGH_M:
		return
	if Iso.distance(position, _sister.global_position) < radius_m:
		_startle(&"scared_noise", 22.0)


## Glass or boards of the house gave way.
func hear_window_break() -> void:
	_startle(&"scared_window", 40.0)


func _startle(reason: StringName, amount: float) -> void:
	if _until_startled > 0.0 or _sister.needs.is_paused:
		return
	_until_startled = CALM_SECONDS
	_sister.needs.scare(amount)
	startled.emit(reason)
