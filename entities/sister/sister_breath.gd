class_name SisterBreath
extends Breath
## The little clouds in front of her mouth, "in the house!".

@onready var _sister: Sister = get_parent()


func get_animator() -> DirectionalAnimator:
	return _sister.animator


func is_visible_in_air() -> bool:
	return not _sister.needs.is_paused and _sister.needs.air < VISIBLE_BELOW and _sister.animator.action != &"hide"


func get_gap() -> float:
	return GAP_RUNNING if _sister.is_running and not _sister.has_arrived() or _sister.needs.fear > 65.0 else GAP_CALM
