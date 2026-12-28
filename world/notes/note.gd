class_name Note
extends Interactable
## A sheet of paper somebody left behind. What it says is a translation key: these texts
## tell what happened here, and most of them are also good advice.

@export var text_key := ""


func _init() -> void:
	super()
	prompt_key = "ACTION_READ"


func interact(by: Node2D) -> void:
	super(by)
	if enabled and by is Player:
		Sounds.play(&"paper", global_position, by)
		(by as Player).note_opened.emit(self)
