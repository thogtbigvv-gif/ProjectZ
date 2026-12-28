class_name CarAlarm
extends Node2D
## A few cars still have a charge left. Whoever searches one of those finds out, and so
## does the whole street. Which cars they are follows from the world seed.

const SHARE := 0.22
const BLASTS := 9
const GAP_SECONDS := 0.75
const FLASH := Color(1.5, 1.25, 0.9)

var _blasts_left := 0
var _next_in := 0.0

@onready var _container: LootContainer = get_parent().get_node(^"Container")
@onready var _visual: CanvasItem = get_parent().get_node(^"Visual")


func _ready() -> void:
	set_physics_process(false)
	_container.interacted.connect(_on_searched)


func is_armed() -> bool:
	var rng := RandomNumberGenerator.new()
	rng.seed = SandboxSettings.active.seed_for(EntityId.of(_container) + "/alarm")
	return rng.randf() < SHARE


func is_sounding() -> bool:
	return _blasts_left > 0


## `interacted` comes before the container is opened, so this only happens the first time.
func _on_searched(_by: Node2D) -> void:
	if not _container.is_opened() and is_armed():
		_blasts_left = BLASTS
		_next_in = 0.0
		set_physics_process(true)


func _physics_process(delta: float) -> void:
	_next_in -= delta
	if _next_in > 0.0:
		return
	_next_in = GAP_SECONDS
	if _blasts_left == 0:
		set_physics_process(false)
		return
	_blasts_left -= 1
	Sounds.play(&"car_alarm", global_position, self)
	_visual.modulate = FLASH
	create_tween().tween_property(_visual, "modulate", Color.WHITE, GAP_SECONDS * 0.6)
