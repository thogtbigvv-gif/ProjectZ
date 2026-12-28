class_name WindowGlow
extends Node2D
## A lit window seen from the street, and its light on the snow. Boards put an end to it.

const LOOK_SECONDS := 0.5
const COLOR := Color(1.0, 0.72, 0.36, 0.62)
const EMBERS := 0.45
## The glass in the picture of the wall, from the middle of its lower edge.
const PANES: Array[PackedVector2Array] = [
	[Vector2(-11, -62), Vector2(-1, -57), Vector2(-1, -27), Vector2(-11, -32)],
	[Vector2(1, -56), Vector2(6, -53.5), Vector2(6, -23.5), Vector2(1, -26)]]

## Of the wall it is in.
@export var cell := Vector2i.ZERO

## 0 = dark, 1 = the lamp is lit.
var strength := 0.0

var _look_left := 0.0


func _ready() -> void:
	var unshaded := CanvasItemMaterial.new()
	unshaded.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	material = unshaded


func _process(delta: float) -> void:
	_look_left -= delta
	if _look_left > 0.0:
		return
	_look_left = LOOK_SECONDS
	var wanted := _get_wanted()
	if wanted != strength:
		strength = wanted
		var light := $Light as WorldLight
		light.is_lit = strength > 0.0
		light.strength = 0.6 * strength
		queue_redraw()


func _get_wanted() -> float:
	var home := Home.find(self)
	if home == null or Daylight.brightness_at(self) > HomeLamp.DARK_BELOW:
		return 0.0
	for window in home.get_windows():
		if window.cell == cell and window.axis == "n" and window.is_boarded:
			return 0.0
	return home.get_light()


func _draw() -> void:
	if strength > 0.0:
		for pane in PANES:
			draw_colored_polygon(pane, Color(COLOR, COLOR.a * strength))
