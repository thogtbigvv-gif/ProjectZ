class_name FloorType
extends Resource
## What the ground is like under one's feet. Tiles name theirs in the custom data layer
## "floor" of the ground tile set.

const FOLDER := "res://data/floors/%s.tres"

@export var id: StringName
@export var step_sound: StringName
## Multiplies the noise radius of footsteps.
@export var noise_factor := 1.0
## Everybody moves at this share of their speed on it, and running costs that much more.
@export_range(0.1, 1) var speed_factor := 1.0
## How much deeper than in ordinary snow footprints get, see Footprints.
@export_range(0, 1) var print_depth := 0

static var _known: Dictionary[StringName, FloorType] = {}


static func find(floor_id: StringName) -> FloorType:
	if not _known.has(floor_id):
		_known[floor_id] = load(FOLDER % floor_id) as FloorType
	return _known[floor_id]
