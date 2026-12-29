class_name Curtain
extends CanvasLayer
## A moment of darkness over the world, below the interface, while a floor is exchanged.

const LAYER := 7
const CLOSE_SECONDS := 0.16
const OPEN_SECONDS := 0.24

var _cloth := ColorRect.new()


func _init() -> void:
	layer = LAYER
	visible = false
	_cloth.color = Color(0.02, 0.025, 0.035)
	_cloth.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cloth.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_cloth)


## To be awaited.
func close() -> void:
	_cloth.modulate.a = 0.0
	visible = true
	await _fade(1.0, CLOSE_SECONDS)


func open() -> void:
	await _fade(0.0, OPEN_SECONDS)
	visible = false


func _fade(alpha: float, seconds: float) -> void:
	var tween := create_tween()
	tween.tween_property(_cloth, "modulate:a", alpha, seconds)
	await tween.finished
