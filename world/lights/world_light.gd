class_name WorldLight
extends PointLight2D
## Light on the ground: a fire, a flashlight, the little that eyes make out in the dark.
## It fades away in daylight, where it would only bleach the picture.
##
## Light does not pass walls: indoors it reaches only what belongs to buildings, outdoors
## only the rest. People and things that can be in both places take part in both.

const OUTDOORS := 1
const INDOORS := 2
const ANYWHERE := OUTDOORS | INDOORS
const PLACE_CHECK_SECONDS := 0.2

@export var is_lit := true
@export var radius_m := 4.0:
	set(value):
		radius_m = value
		_fit()
@export_range(0, 1) var strength := 0.8
## How restless it is: 0 for a lamp, about 0.2 for a fire.
@export_range(0, 1) var flicker := 0.0
## False for light that helps the player see but that nobody could notice.
@export var is_visible_to_zombies := true

var _time := randf() * 100.0
var _place_check_left := 0.0


func _ready() -> void:
	add_to_group(&"lights")
	_fit()
	_process(0.0)


func _process(delta: float) -> void:
	_time += delta
	var wanted := strength * (1.0 - Daylight.brightness_at(self)) if is_lit else 0.0
	if flicker > 0.0:                   # two slow waves that never quite repeat
		wanted *= 1.0 - flicker * (0.5 + 0.25 * sin(_time * 7.3) + 0.25 * sin(_time * 11.9 + 1.7))
	energy = wanted
	enabled = wanted > 0.02
	_place_check_left -= delta
	if enabled and _place_check_left <= 0.0:
		_place_check_left = PLACE_CHECK_SECONDS
		range_item_cull_mask = INDOORS if District.building_at(self) != null else OUTDOORS


## How well something at `point` is lit by this, 0 to 1.
func get_light_at(point: Vector2) -> float:
	return clampf(1.5 * (1.0 - Iso.distance(global_position, point) / radius_m), 0.0, 1.0) if is_lit else 0.0


## Decides which lights reach a node and everything below it.
static func set_place(node: Node, place: int) -> void:
	if node is CanvasItem:
		(node as CanvasItem).light_mask = place
	for child in node.get_children(true):         # also the strips of a DepthSlicedSprite2D
		set_place(child, place)


func _fit() -> void:
	if texture != null:
		texture_scale = radius_m * Iso.PX_PER_M * 2.0 / texture.get_width()
