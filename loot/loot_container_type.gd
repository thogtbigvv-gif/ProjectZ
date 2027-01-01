class_name LootContainerType
extends Resource
## A kind of container: how much fits in and what is in it.

@export var id: StringName
@export var name_key := ""
## Heard when it is opened.
@export var open_sound: StringName = &"container_wood"
@export var columns := 6
@export var rows := 4
@export var capacity_kg := 40.0
## Null for containers that start empty, such as things lying on the ground.
@export var loot: LootTable

@export_group("Hands")
## Seconds until somebody who does not know it yet has seen all of it.
@export var search_seconds := 2.2
## One has to get down on a knee.
@export var is_low := false
## Has doors, drawers or a lid on one side. Otherwise one can get at it from all around.
@export var has_front := true
