class_name SisterFace
extends FaceView
## Nomin. What is in her face is decided by SisterReport.get_expression().

const SHEET := preload("res://assets/prototype/ui/nomin_faces.png")
const EXPRESSIONS: Array[StringName] = [&"calm", &"happy", &"laugh", &"sad", &"afraid", &"cold", &"ill", &"tired", &"asleep", &"cheeky"]


func _get_sheet() -> Texture2D:
	return SHEET


func _get_expressions() -> Array[StringName]:
	return EXPRESSIONS
