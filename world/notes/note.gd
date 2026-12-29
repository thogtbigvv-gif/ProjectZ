class_name Note
extends Interactable
## A sheet of paper somebody left behind. What it says is a translation key: these texts
## tell what happened here, and most of them are also good advice.

@export var text_key := ""


func _init() -> void:
	super()
	prompt_key = "ACTION_READ"
	gesture = &"look"


func get_subject() -> String:
	return tr("NOTE_READ") if is_spent() else ""


func is_spent() -> bool:
	var player := get_tree().get_first_node_in_group(&"player") as Player
	return player != null and text_key in player.notes_read


func interact(by: Node2D) -> void:
	super(by)
	if enabled and by is Player:
		(by as Player).remember_note(text_key)
		Sounds.play(&"paper", global_position, by)
		(by as Player).note_opened.emit(self)
