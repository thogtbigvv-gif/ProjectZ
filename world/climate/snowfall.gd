class_name Snowfall
extends Control
## Falling snow and the haze of a storm, over the world and under the interface. The
## flakes belong to the world: when the camera moves, they stay where they are.

const FAR := preload("res://assets/prototype/fx/snow_far.png")
const NEAR := preload("res://assets/prototype/fx/snow_near.png")
const STREAKS := preload("res://assets/prototype/fx/snow_streaks.png")
## Texture, speed, start offset. The more it snows, the more of them are drawn.
const SHEETS: Array[Array] = [[FAR, 0.8, Vector2(0, 0)], [NEAR, 1.0, Vector2(31, 77)], [FAR, 0.95, Vector2(64, 23)], [NEAR, 1.2, Vector2(97, 11)],
	[FAR, 1.1, Vector2(17, 90)], [NEAR, 1.35, Vector2(53, 131)]]
const CALM := Vector2(-14, 46)
const STORM := Vector2(-330, 150)
const HAZE := Color(0.74, 0.79, 0.86)
const HAZE_ALPHA := 0.7
## Wind from which flakes turn into streaks.
const STREAKS_FROM := 0.5
## At night flakes catch what light there is: a little brighter than the street behind them.
const FLAKES_AT_NIGHT := Color(0.66, 0.72, 0.84)
const CATCH := 0.4

@export var weather: Weather
@export var daylight: Daylight
@export var camera: Camera2D

## What is on show, 0 to 1. Fades out indoors.
var amount := 0.0

var _drift := Vector2.ZERO


func _process(delta: float) -> void:
	var ears := Sounds.listener
	var is_indoors := is_instance_valid(ears) and District.building_at(ears) != null
	amount = move_toward(amount, 0.0 if is_indoors else 1.0, 3.0 * delta)
	visible = amount > 0.0 and weather.snowfall > 0.02
	if visible and not get_tree().paused:
		_drift += CALM.lerp(STORM, weather.wind) * delta
	modulate.a = amount
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(HAZE * daylight.color, (1.0 - weather.sight) * HAZE_ALPHA))
	for i in SHEETS.size():
		_draw_sheet(SHEETS[i][0] as Texture2D, SHEETS[i][1], SHEETS[i][2], weather.snowfall * SHEETS.size() - i)
	_draw_sheet(STREAKS, 1.6, Vector2.ZERO, inverse_lerp(STREAKS_FROM, 1.0, weather.wind) * weather.snowfall)


func _draw_sheet(texture: Texture2D, speed: float, start: Vector2, alpha: float) -> void:
	if alpha <= 0.0:
		return
	var from := start - _drift * speed + camera.get_screen_center_position()
	draw_texture_rect_region(texture, Rect2(Vector2.ZERO, size), Rect2(from.posmodv(texture.get_size()).floor(), size), Color(_get_flake_color(), minf(alpha, 1.0)))


func _get_flake_color() -> Color:
	return daylight.color.lerp(FLAKES_AT_NIGHT, CATCH * (1.0 - daylight.brightness))
