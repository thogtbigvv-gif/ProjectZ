class_name SeasonStage
extends Resource
## What the great cold is like at one moment. Between two of them everything glides. A file in
## data/season/ each, see Season.

## Days since it began. Negative: the signs beforehand.
@export var at := 0.0
## Degrees on top of the usual winter.
@export var temperature := 0.0
## There is at least so much wind and snow, whatever weather it is.
@export_range(0, 1) var wind := 0.0
@export_range(0, 1) var snowfall := 0.0
## And nobody sees further than this share of the usual.
@export_range(0, 1) var sight := 1.0
## Share of a noise's radius that is left over the wind.
@export_range(0, 1) var noise_carry := 1.0
## How many times as fast as usual a body cools outdoors: no clothes are made for this.
@export var bite := 1.0
## How deep the snow lies, from 0, the usual, to 1, up to the window sills.
@export_range(0, 1) var depth := 0.0
@export var tint := Color.WHITE
