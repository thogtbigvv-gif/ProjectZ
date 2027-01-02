class_name HomeLamp
extends WorldLight
## The oil lamp on the table, and the electric ones one day. They burn while it is dark and somebody at
## home is awake.

const LOOK_SECONDS := 0.5
const DARK_BELOW := 0.62

## Nobody can sleep below this one: it goes out when she does, even if he is still up.
@export var is_for_two := false
## Burns on what is in the batteries, see HomePower.
@export var is_electric := false

var _look_left := 0.0


func _ready() -> void:
	super()
	add_to_group(&"home_lamps")


func _process(delta: float) -> void:
	super(delta)
	_look_left -= delta
	if _look_left <= 0.0:
		_look_left = LOOK_SECONDS
		is_lit = _is_wanted()
		($Flame as CanvasItem).visible = is_lit


func _is_wanted() -> bool:
	if Daylight.brightness_at(self) > DARK_BELOW:
		return false
	var home := Home.find(self)
	if is_electric and (home == null or not home.power.is_on):
		return false
	var sister := Sister.find(self)
	if sister != null and not sister.needs.is_asleep:
		return true
	if is_for_two and sister != null:
		return false
	var player := get_tree().get_first_node_in_group(&"player") as Player
	return player != null and home != null and home.is_inside(player.global_position) and (not player.sleep.is_active() or player.sleep.mode == SleepComponent.Mode.READ)
