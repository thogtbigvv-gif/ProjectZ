class_name Daylight
extends CanvasModulate
## Tints the world by the hour. One colour multiplies every pixel of the world and none of
## the interface, so the art stays exactly as sharp as it was drawn. Lights add to it.

## Luminance of the tint that counts as a dark night and as full day.
const DARK := 0.28
const BRIGHT := 0.86

## Brightness from which it counts as day.
const DAY := 0.5
## Less daylight than this is little.
const SOON_DARK_HOURS := 1.5

## Offsets are parts of the day: 0 = midnight, 0.5 = noon.
@export var colours: Gradient
@export var clock: GameClock
@export var weather: Weather
## Shared by everybody who walks around, see fx/moonlit.gdshader.
@export var figures: ShaderMaterial

## 0 on a dark night, 1 by day.
var brightness := 1.0
## Hours between which it is light on a clear day.
var dawn := 0.0
var dusk := 24.0


func _ready() -> void:
	add_to_group(&"daylight")
	_find_dawn_and_dusk()
	_apply()


func _process(_delta: float) -> void:
	_apply()


## How bright it is outside, 0 to 1. Full day where there is no daylight, as in small tests.
static func brightness_at(node: Node) -> float:
	var daylight := node.get_tree().get_first_node_in_group(&"daylight") as Daylight
	return daylight.brightness if daylight != null else 1.0


func is_day() -> bool:
	return clock.hour >= dawn and clock.hour < dusk


## Hours until it gets dark, or at night until it gets light.
func get_hours_left() -> float:
	return dusk - clock.hour if is_day() else fposmod(dawn - clock.hour, 24.0)


## The same as a share of the whole day or the whole night.
func get_share_left() -> float:
	return get_hours_left() / (dusk - dawn if is_day() else 24.0 - (dusk - dawn))


func _find_dawn_and_dusk() -> void:
	const STEPS := 480
	for i in STEPS:
		var is_light := _get_brightness(colours.sample(i / float(STEPS))) >= DAY
		if is_light and dawn == 0.0:
			dawn = i * 24.0 / STEPS
		elif is_light:
			dusk = (i + 1) * 24.0 / STEPS


func _apply() -> void:
	color = colours.sample(clock.hour / 24.0) * weather.tint
	brightness = _get_brightness(color)
	figures.set_shader_parameter(&"strength", snappedf(1.0 - brightness, 0.02))


func _get_brightness(tint: Color) -> float:
	return clampf(remap(tint.get_luminance(), DARK, BRIGHT, 0.0, 1.0), 0.0, 1.0)
