class_name Recipe
extends Resource
## Something to cook on a burning stove. A new one is a file in data/home/recipes/.

@export var id: StringName
@export var name_key := ""
@export var order := 0
## Item ID -> number.
@export var costs: Dictionary[StringName, int] = {}
@export var makes: StringName
@export var count := 1
## What is left over, such as an empty bottle.
@export var leaves: StringName
## Game minutes of fuel it takes out of the fire.
@export var fuel_minutes := 20.0
@export var seconds := 4.0
