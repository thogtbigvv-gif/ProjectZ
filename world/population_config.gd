class_name PopulationConfig
extends Resource
## How the settlement fills up again after somebody cleared a part of it. See Population.

@export_group("How many")
## Every day there are more of them than at the start by this share ...
@export var growth_per_day := 0.06
## ... but never more than this many times as many. SandboxSettings.zombie_maximum is the last word.
@export var most_growth := 2.0

@export_group("When")
## Game hours until one that is missing has been replaced, on average.
@export var return_hours := 10.0
## Between two arrivals, whatever is missing.
@export var least_gap_hours := 0.5
## Nobody joins in while somebody within this distance is after the player.
@export var hunt_m := 40.0
## Nobody stays in the same street for ever: game hours until somebody who has nothing better to do
## moves on to another part of the settlement, on average.
@export var move_on_hours := 5.0

@export_group("Where nobody turns up")
## The screen shows less than this, however far one zooms out.
@export var keep_away_m := 26.0
## Up to here a wall or a fence has to be in between.
@export var sight_m := 38.0
## Around the middle of the home. The house and its yard are out of bounds anyway.
@export var home_m := 16.0
## With so many already within that distance it is full.
@export var crowd := 3
@export var crowd_m := 12.0
## How much rather they come from the edge of the map than from within.
@export var edge_share := 2.0

@export_group("Where some of them fell")
## Not at the edge of the map: whoever comes along the road knows nothing about it.
@export var quiet_m := 11.0
## Nobody new comes there for so long ...
@export var quiet_hours := 14.0
## ... and it takes so much longer until it is a place like any other.
@export var fading_hours := 24.0

@export_group("Bodies")
## An emptied one stays as long as he is so close to it.
@export var stand_over_m := 3.0
## The snow covers them after so many hours.
@export var lie_hours := 60.0
## With more of them than this, the oldest go sooner.
@export var most_corpses := 30
@export var least_lie_hours := 12.0
