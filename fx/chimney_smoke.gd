class_name ChimneySmoke
extends Node2D
## Smoke over a chimney: a few squares that rise, spread and lean with the wind. One can see
## from the street whether somebody is at home, and so can others.

const PUFFS := 7
const RISE_PX := 46.0
const SECONDS := 4.6
const COLOR := Color(0.80, 0.81, 0.85, 0.42)

## Its fire, or null for a house where somebody else keeps one.
@export var fire_path: NodePath
@export var chimney := Vector2.ZERO

var strength := 0.0
## For houses without a fire of their own that one could look at.
var is_wanted := false

var _time := 0.0
var _fire: HeatSource
var _weather: Weather


func _ready() -> void:
	_fire = get_node_or_null(fire_path) as HeatSource
	_weather = Weather.find(self)
	_time = randf() * SECONDS


func _process(delta: float) -> void:
	var wanted := (_fire != null and _fire.is_burning) or is_wanted
	strength = move_toward(strength, float(wanted), delta * 0.4)
	if strength <= 0.0:
		return
	_time += delta
	queue_redraw()


func _draw() -> void:
	if strength <= 0.0:
		return
	var wind := _weather.wind if _weather != null else 0.2
	for i in PUFFS:
		var age := fposmod(_time / SECONDS + float(i) / PUFFS, 1.0)
		var size := roundf(lerpf(3.0, 11.0, age))
		var sway := sin(age * 7.0 + i * 1.7) * 2.5 * age
		var at := chimney + Vector2(sway + age * age * (10.0 + 60.0 * wind), -age * RISE_PX * (1.0 - 0.45 * wind))
		var color := COLOR
		color.a *= strength * (1.0 - age) * minf(age * 8.0, 1.0)
		draw_rect(Rect2((at - Vector2.ONE * size * 0.5).round(), Vector2.ONE * size), color)
