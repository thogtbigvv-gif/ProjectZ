class_name HeroFace
extends FaceView
## Temuulen. What is in his face is decided by HeroReport.get_expression().

const SHEET := preload("res://assets/prototype/ui/temuulen_faces.png")
const EXPRESSIONS: Array[StringName] = [&"calm", &"glad", &"worried", &"tense", &"cold", &"tired", &"hurt", &"hungry"]


func _get_sheet() -> Texture2D:
	return SHEET


func _get_expressions() -> Array[StringName]:
	return EXPRESSIONS
