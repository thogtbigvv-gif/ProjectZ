class_name Stairs
extends Interactable
## A flight of stairs, taken from its foot, or from its head if it leads down. What happens
## then is up to Storeys.

## The way is clear for good.
signal cleared

const CLEAR_SECONDS := 9.0
## Wardrobes that go down a flight of concrete stairs.
const CLEAR_NOISE_M := 13.0

## From the middle of the prop to where the flight begins, and how steep it is.
const HALF_FLIGHT_M := 1.25
const RISE := 0.655

## 1 up, -1 down.
@export_range(-1, 1, 2) var leads := 1
## Filled with furniture, by somebody who did not want anybody to come down.
@export var is_blocked := false


func _init() -> void:
	super()
	gesture = &""
	arm_m = 0.95
	label_height = 40.0


func _ready() -> void:
	add_to_group(&"stairs")
	_show()


func get_action() -> String:
	return tr("ACTION_CLEAR_STAIRS" if is_blocked else "ACTION_GO_UP" if leads > 0 else "ACTION_GO_DOWN")


## Where they lead.
func get_subject() -> String:
	var storeys := Storeys.find(self)
	if is_blocked or storeys == null:
		return ""
	var plan := storeys.get_plan(storeys.level + leads)
	return tr(plan.name_key) if plan != null else ""


func get_gesture(_from: Vector2) -> StringName:
	return &"work" if is_blocked else &""


func get_work_seconds() -> float:
	return CLEAR_SECONDS if is_blocked else 0.0


func get_work_key() -> String:
	return "TASK_CLEAR_STAIRS"


func get_work_sound() -> StringName:
	return &"container_wood"


func interact(by: Node2D) -> void:
	super(by)
	if not enabled:
		return
	if is_blocked:
		clear()
		Sounds.play(&"door_break_wood", global_position, by, CLEAR_NOISE_M)
		cleared.emit()
		return
	var storeys := Storeys.find(self)
	if storeys != null and by is Player:
		storeys.climb(by as Player, storeys.level + leads)


## A place on the flight, or before it if `along_m` is below 0.
func get_step(along_m: float) -> Vector2:
	return (get_parent() as Node2D).global_position + Iso.tile_to_screen(Vector2(0, HALF_FLIGHT_M - along_m) / Iso.TILE_SIDE_M)


## How many metres above the floor that is.
func get_height(along_m: float) -> float:
	return leads * maxf(along_m, 0.0) * RISE


func clear() -> void:
	is_blocked = false
	_show()


func _show() -> void:
	var clear_picture := get_node_or_null(^"../Clear") as CanvasItem
	if clear_picture != null:
		clear_picture.visible = not is_blocked
		(get_node(^"../Visual") as CanvasItem).visible = is_blocked


func get_pictures() -> Array[CanvasItem]:
	var pictures := super()
	if has_node(^"../Clear"):
		pictures.append(get_node(^"../Clear") as CanvasItem)
	return pictures
