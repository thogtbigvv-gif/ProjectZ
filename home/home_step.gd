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
## Which chapter of it that is about. 0: the whole book.
@export var chapter := 0
## How good at working with his hands he has to be, see Skill.
@export_range(0, 5) var craft := 0
## Can only be seen from the street: while he looks at it the house is shown from outside.
@export var is_outside := false
## The work is done in the yard or on the roof: not while the door is snowed in.
@export var is_outdoors := false
