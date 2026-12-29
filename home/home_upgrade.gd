class_name HomeUpgrade
extends Resource
## Something one can build for the house. A new one is a file in data/home/upgrades/, a place
## for it in the blueprint (see UpgradePart), and what it does in Home.apply().

## Written into save files, so it must never change once released.
@export var id: StringName
@export var name_key := ""
## What it is good for.
@export var text_key := ""
## In the list, 24 x 24.
@export var icon: Texture2D
## Position in the list, by urgency.
@export var order := 0
## How often it can be built, e.g. two snares.
@export var levels := 1
## Item ID -> number, for every level.
@export var costs: Dictionary[StringName, int] = {}
## How long the work takes.
@export var seconds := 5.0
@export var sound: StringName = &"build"
