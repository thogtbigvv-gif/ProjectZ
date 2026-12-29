class_name WeatherType
extends Resource
## One kind of weather. A new kind is a new .tres file in data/weather/, not new code.

const FOLDER := "res://data/weather/"

@export var id: StringName
## How often it comes up, relative to the others.
@export var weight := 1.0
@export var hours_min := 4.0
@export var hours_max := 10.0
## Degrees on top of season and hour.
@export var temperature_offset := 0.0
@export_range(0, 1) var wind := 0.2
@export_range(0, 1) var snowfall := 0.0
## Share of its range that anybody sees through the falling snow.
@export_range(0, 1) var sight := 1.0
## Share of a noise's radius that is left over the wind.
@export_range(0, 1) var noise_carry := 1.0
@export var tint := Color.WHITE
## Shown when it begins. Empty = nothing is said.
@export var notice_key := ""
## The same for when it is over.
@export var over_key := ""


static func find(type: StringName) -> WeatherType:
	var path := FOLDER + type + ".tres"
	return load(path if ResourceLoader.exists(path) else FOLDER + "clear.tres") as WeatherType


static func get_all() -> Array[WeatherType]:
	var result: Array[WeatherType] = []
	for file in ResourceLoader.list_directory(FOLDER):
		result.append(load(FOLDER + file) as WeatherType)
	return result
