class_name Toolbox
extends Interactable
## Father's tools. From here one works on the house, see Home.get_work() and WorkPanel.


func _init() -> void:
	super()
	prompt_key = "ACTION_WORK_ON_HOUSE"
	gesture = &"search_low"


func interact(by: Node2D) -> void:
	super(by)
	if enabled and by is Player:
		(by as Player).toolbox_opened.emit(self)
