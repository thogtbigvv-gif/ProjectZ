class_name RopeDown
extends Interactable
## Knotted sheets over a balcony: a way out for somebody who cannot use the stairs any more.
## It leads down, and nobody gets up on it.

const CLIMB_SECONDS := 3.2
const STAMINA := 35.0
## From where it is tied to where one lands, away from the wall.
const FOOT_TILES := 0.9

func _init() -> void:
	super()
	prompt_key = "ACTION_CLIMB_DOWN"
	gesture = &"work"
	arm_m = 0.95


func get_subject() -> String:
	return tr("ROPE_OF_SHEETS")


func is_possible() -> bool:
	return get_refusal().is_empty()


func get_refusal() -> String:
	var player := get_tree().get_first_node_in_group(&"player") as Player
	return "NOTICE_TOO_TIRED_TO_CLIMB" if player != null and not player.stamina.can_spend(STAMINA) else ""


func get_work_seconds() -> float:
	return CLIMB_SECONDS


func get_work_key() -> String:
	return "TASK_CLIMB_DOWN"


func get_work_sound() -> StringName:
	return &"rustle"


func interact(by: Node2D) -> void:
	super(by)
	var storeys := Storeys.find(self)
	if not enabled or storeys == null or not by is Player:
		return
	(by as Player).stamina.spend(STAMINA)
	storeys.climb(by as Player, 0, PathFollower.nearest_walkable(by, storeys.fold(global_position, 0) + Iso.tile_to_screen(Vector2(0, FOOT_TILES))))
