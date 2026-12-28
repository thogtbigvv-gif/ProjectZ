class_name RestSpot
extends Interactable
## Somewhere to lie or sit down: beds, mattresses, armchairs, benches, the bus shelter.
## What happens then is up to SleepComponent.

@export var name_key := "REST_BED"
## How well one sleeps in it. 0 = only good for sitting and waiting.
@export_range(0, 1) var quality := 1.0
## What blankets or upholstery are worth, in degrees.
@export var bedding := 7.0
## Blankets that somebody added.
var extra_bedding := 0.0
@export_group("Shelter")
## Share of the wind that it keeps off whoever is within `shelter_m`.
@export_range(0, 1) var shelter := 0.0
@export var shelter_m := 1.3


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
