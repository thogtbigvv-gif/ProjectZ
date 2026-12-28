class_name HomeLamp
extends WorldLight
## The oil lamp on the table. It burns while it is dark and somebody at home is awake.

const LOOK_SECONDS := 0.5
const DARK_BELOW := 0.62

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
	var sister := Sister.find(self)
	if sister != null and not sister.needs.is_asleep:
		return true
	var player := get_tree().get_first_node_in_group(&"player") as Player
	var home := Home.find(self)
	return player != null and home != null and home.is_inside(player.global_position) and not player.sleep.is_active()
