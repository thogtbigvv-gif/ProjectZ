class_name LootPlaceKind
extends Resource
## A sort of place: what may have become of it since people left, and how much of the same
## there can be in it.

@export var id: StringName

## How likely each is, compared to the others. See LootPlace.State.
@export_group("What became of it")
@export var untouched := 1.0
@export var searched := 2.0
@export var plundered := 1.0
## Whoever goes through a flat goes through all of it. Cars in a street have a fate each.
@export var is_shared := true
## The amount in each container differs by up to this share, up or down.
@export_range(0, 0.9) var spread := 0.3

@export_group("More of the same")
## Left of the chance of an item for each time it has turned up in the place.
@export_range(0, 1) var repeat := 0.5
## Not more than this many of the same tool, weapon, garment, bag or toy.
@export var most_lasting := 1
## Not more than this many of the same rare thing.
@export var most_rare := 1
