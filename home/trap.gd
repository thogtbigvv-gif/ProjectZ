class_name Trap
extends Area2D
## Something in the snow that waits for uninvited guests: nails that bring them down, or a
## line with tins that tells everybody in the house. The survivor knows where it is.

signal sprung(trap: Trap, zombie: Zombie)

## The same one does not set it off twice within this time. In the world's time: it stands still with it.
const AGAIN_SECONDS := 3.0
const SPARK := Color("bfe6ff")

## "nails", "tins", "spikes", "stakes" or "current"
@export var kind: StringName = &"nails"
@export var damage := 22.0
@export var impact := 70.0
## How many will fall for it before it has to be mended. 0 = it lasts.
@export var uses := 0

var uses_left := 0

var _seconds := 0.0
var _last: Dictionary[int, float] = {}


func _init() -> void:
	collision_layer = 0
	collision_mask = CollisionLayers.ZOMBIE | CollisionLayers.DOWNED
	monitorable = false


func _ready() -> void:
	add_to_group(&"traps")
	uses_left = uses
	body_entered.connect(_on_body_entered)


func _physics_process(delta: float) -> void:
	_seconds += delta


func is_worn_out() -> bool:
	return uses > 0 and uses_left <= 0


func save_state() -> Dictionary:
	return {uses = uses_left}


func load_state(state: Dictionary) -> void:
	uses_left = clampi(int(state.get("uses", uses)), 0, uses)
	_apply()


func mend() -> void:
	uses_left = uses
	_apply()


func _on_body_entered(body: Node2D) -> void:
	var zombie := body as Zombie
	if zombie == null or is_worn_out() or zombie.is_down():
		return
	if _seconds - _last.get(zombie.get_instance_id(), -INF) < AGAIN_SECONDS:
		return
	if kind == &"current":
		var home := Home.find(self)
		if home != null and not home.power.take(HomePower.STRIKE):
			return                               # the batteries are empty: it is only a wire
	_last[zombie.get_instance_id()] = _seconds
	if uses > 0:
		uses_left -= 1
		_apply()
	Sounds.play(&"trap_tins" if kind == &"tins" else &"trap_wire" if kind == &"current" else &"trap_nails", global_position, zombie)
	if kind == &"current":
		zombie.flash(SPARK, 0.25)
	if damage > 0.0:
		zombie.receive_hit(damage, Vector2.ZERO, 0.8, null, impact)
	sprung.emit(self, zombie)


func _apply() -> void:
	var prop := get_parent() as CanvasItem
	if prop != null:
		prop.modulate = Color(0.75, 0.72, 0.72, 0.6) if is_worn_out() else Color.WHITE
