class_name Daylight
extends CanvasModulate
## Tints the world by the hour. One colour multiplies every pixel of the world and none of
## the interface, so the art stays exactly as sharp as it was drawn. Lights add to it.

## Luminance of the tint that counts as a dark night and as full day.
const DARK := 0.28
const BRIGHT := 0.86

## Offsets are parts of the day: 0 = midnight, 0.5 = noon.
@export var colours: Gradient
@export var clock: GameClock
@export var weather: Weather

## 0 on a dark night, 1 by day.
var brightness := 1.0


func _ready() -> void:
	add_to_group(&"daylight")
	_apply()


func _process(_delta: float) -> void:
	_apply()


## How bright it is outside, 0 to 1. Full day where there is no daylight, as in small tests.
static func brightness_at(node: Node) -> float:
	var daylight := node.get_tree().get_first_node_in_group(&"daylight") as Daylight
	return daylight.brightness if daylight != null else 1.0


func _apply() -> void:
	color = colours.sample(clock.hour / 24.0) * weather.tint
	brightness = clampf(remap(color.get_luminance(), DARK, BRIGHT, 0.0, 1.0), 0.0, 1.0)
