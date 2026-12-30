class_name Breath
extends Node2D
## Breath that shows in cold air: slowly at rest, in quick clouds when out of breath. A room
## in which it no longer shows is a warm one.

const VISIBLE_BELOW := 4.0
const GAP_CALM := 3.2
const GAP_RUNNING := 1.5
const GAP_EXHAUSTED := 0.85
const SECONDS := 1.1
## Metres ahead of the feet and above the ground, for movements whose sheet does not say.
const MOUTH := Vector2(0.17, 1.48)
const RISE_PX := 7.0
const DRIFT_PX := 6.0
## Where the squares of a cloud are, and how large they are.
const CLOUD: Array[Vector3] = [Vector3(0, 0, 2), Vector3(2, -1, 2), Vector3(-2, -2, 1), Vector3(1, -3, 1)]

@export var player: Player

var _until_next := GAP_CALM
var _time := INF
var _from := Vector2.ZERO
var _towards := Vector2.ZERO


func _ready() -> void:
	z_index = 1


## Whose breath it is, what they feel of the cold and how fast they breathe.
func get_animator() -> DirectionalAnimator:
	return player.animator


func is_visible_in_air() -> bool:
	return player.is_alive() and player.body_temperature.air < VISIBLE_BELOW


func get_gap() -> float:
	return GAP_EXHAUSTED if player.stamina.is_exhausted else GAP_RUNNING if player.is_running else GAP_CALM


func _process(delta: float) -> void:
	_until_next -= delta
	if _until_next <= 0.0:
		_until_next = get_gap()
		if is_visible_in_air():
			_begin()
	if _time < SECONDS:
		_time += delta
		queue_redraw()


func _begin() -> void:
	_towards = Iso.to_screen(Facing.to_ground(get_animator().facing)).normalized()
	_from = (get_parent() as Node2D).global_position + get_mouth()
	_time = 0.0


## Where the mouth is, from the feet, in pixels: lower for somebody who crouches or gasps for air.
func get_mouth() -> Vector2:
	var animator := get_animator()
	var mouths: Dictionary = animator.sprite_frames.get_meta(&"mouths", {})
	var at: Vector2 = mouths.get(animator.action, MOUTH)
	return animator.position + Iso.to_screen(Facing.to_ground(animator.facing) * at.x) - Vector2(0, at.y * Iso.PX_PER_M_UP)


func _draw() -> void:
	if _time >= SECONDS:
		return
	var age := _time / SECONDS
	var at := _from - global_position + _towards * DRIFT_PX * age - Vector2(0, RISE_PX * age)
	for part in CLOUD:
		var spread := 1.0 + age
		draw_rect(Rect2((at + Vector2(part.x, part.y) * spread).round(), Vector2(part.z, part.z)), Color(0.93, 0.95, 1.0, 0.5 * (1.0 - age)))
