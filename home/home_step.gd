class_name HomeStep
extends Resource
## One step of a HomeUpgrade: what it takes, and what the house has of it afterwards.

## Item ID -> number.
@export var costs: Dictionary[StringName, int] = {}
## How long the work takes.
@export var seconds := 5.0
## In the list, 24 x 24.
@export var icon: Texture2D
## What the house gains, see Home.get_value(). Not on top of the step before, but all of it.
@export var effects: Dictionary[StringName, float] = {}
## What the stove becomes, if it is about the stove.
@export var stove: HeatSourceType
## Item ID of the book one has to have read first. Empty: anybody can do it.
@export var book: StringName
## Can only be seen from the street: while he looks at it the house is shown from outside.
@export var is_outside := false
