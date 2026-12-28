class_name ExposureComponent
extends Node
## How well the survivor can be seen: by daylight, by a fire close by, or because they
## carry a light themselves. Zombies ask for it instead of measuring light on their own.

const CHECK_SECONDS := 0.2

@export var body: Node2D
@export var held_light: HeldLight

## 0 = in the dark, 1 = in full light.
var light := 1.0
## Share of its range that anybody sees through falling snow. 1 indoors.
var clarity := 1.0

var _check_left := 0.0


func _physics_process(delta: float) -> void:
	_check_left -= delta
	if _check_left <= 0.0:
		_check_left = CHECK_SECONDS
		update()


func update() -> void:
	var weather := Weather.find(self)
	clarity = weather.sight if weather != null and District.building_at(body) == null else 1.0
	_update_light()


func _update_light() -> void:
	light = Daylight.brightness_at(self)
	if light >= 1.0:
		return
	if held_light.is_lit:
		light = 1.0
		return
	for node in get_tree().get_nodes_in_group(&"lights"):
		var source := node as WorldLight
		if source.is_visible_to_zombies:
			light = maxf(light, source.get_light_at(body.global_position))
