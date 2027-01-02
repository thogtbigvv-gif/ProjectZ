class_name RestSpot
extends Interactable
## Somewhere to lie or sit down: beds, mattresses, armchairs, benches, the bus shelter.
## What happens then is up to SleepComponent.

## Feet of somebody who sits, from the edge of the seat.
const FEET_M := 0.1

@export var name_key := "REST_BED"
## How well one sleeps in it. 0 = only good for sitting and waiting.
@export_range(0, 1) var quality := 1.0
## What blankets or upholstery are worth, in degrees.
@export var bedding := 7.0
## Blankets that somebody added.
var extra_bedding := 0.0
## How much better one rests in it since then, 0.2 = a fifth.
var extra_comfort := 0.0
@export_group("Shelter")
## Share of the wind that it keeps off whoever is within `shelter_m`.
@export_range(0, 1) var shelter := 0.0
@export var shelter_m := 1.3
@export_group("Seat")
## What one sits or lies on, in metres along the tile axes, from the middle of the thing.
@export var seat := Rect2(-0.4, -0.4, 0.8, 0.8)
## The way one looks who sits on it, see Facing; -1 if one can sit down on any side.
@export var faces := -1
## The way the feet point of somebody who lies on it, and how high that is on the screen; 0 if
## one only ever sits on it, asleep or not.
@export var feet_towards: int = Facing.SE
@export var lift_px := 0.0


func _init() -> void:
	super()
	gesture = &""
	arm_m = 0.5


func _ready() -> void:
	if shelter > 0.0:
		add_to_group(&"shelters")


func get_action() -> String:
	return tr("ACTION_REST" if quality > 0.0 else "ACTION_WAIT")


func get_subject() -> String:
	return tr(name_key)


func interact(by: Node2D) -> void:
	super(by)
	if enabled and by is Player:
		(by as Player).rest_requested.emit(self)


## The edge of the seat that is nearest, or its front.
func get_handle(from: Vector2) -> Vector2:
	var at := Iso.screen_to_tile(from - global_position) * Iso.TILE_SIDE_M
	var edge := at.clamp(seat.position, seat.end)
	if faces == Facing.SW:
		edge = Vector2(edge.x, seat.end.y)
	elif faces == Facing.SE:
		edge = Vector2(seat.end.x, edge.y)
	return global_position + Iso.tile_to_screen(edge / Iso.TILE_SIDE_M)


func get_stand(from: Vector2) -> Vector2:
	var handle := get_handle(from)
	return handle + Iso.to_screen((Facing.to_ground(faces) if faces >= 0 else Iso.direction(handle, from)) * 0.3)


## What an hour in it is worth.
func get_recovery() -> float:
	return quality * (1.0 + extra_comfort)


func is_bed() -> bool:
	return lift_px > 0.0


## Where the feet of a sitting body, or the middle of a lying one, belong for somebody who
## comes from `from`.
func get_seat(from: Vector2, is_lying: bool) -> Vector2:
	if is_lying:
		return global_position + Iso.tile_to_screen(seat.get_center() / Iso.TILE_SIDE_M)
	return get_handle(from) + Iso.to_screen(get_rest_look(from, false) * FEET_M)


## Ground direction in which one looks then.
func get_rest_look(from: Vector2, is_lying: bool) -> Vector2:
	if is_lying:
		return Facing.to_ground(feet_towards)
	return Facing.to_ground(faces) if faces >= 0 else Iso.direction(get_handle(from), from)
