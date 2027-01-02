class_name AmbientEvent
extends Resource
## Something that is heard from far away now and then: a dog, a raven, shots.

@export var sound: StringName
## How likely compared to the others that fit.
@export var weight := 1.0
## Hours of the day, e.g. 20 to 6 for the night. Equal numbers mean any time.
@export_range(0, 24) var from_hour := 0.0
@export_range(0, 24) var to_hour := 0.0
## Only while the wind (0 to 1) is within these limits.
@export_range(0, 1) var min_wind := 0.0
@export_range(0, 1) var max_wind := 1.0
## Only from so hard a winter on, see Season.get_severity().
@export_range(0, 1) var min_severity := 0.0
@export var outdoors := true
@export var indoors := true


func fits(hour: float, wind: float, is_indoors: bool, severity := 0.0) -> bool:
	if severity < min_severity:
		return false
	if not (indoors if is_indoors else outdoors) or wind < min_wind or wind > max_wind:
		return false
	if from_hour == to_hour:
		return true
	if from_hour < to_hour:
		return hour >= from_hour and hour < to_hour
	return hour >= from_hour or hour < to_hour
