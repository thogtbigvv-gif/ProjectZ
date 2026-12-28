class_name DeviceSettings
extends RefCounted
## What belongs to this device and not to a playthrough: for now, the volumes. Kept in a
## file of its own, so that loading an old save does not change how loud the game is.

## Bus -> volume from 0 to 1.
const DEFAULT_VOLUMES: Dictionary[StringName, float] = {&"Master": 1.0, &"Effects": 1.0, &"Ambience": 1.0, &"Interface": 1.0}
const SECTION := "volume"

## Tests point this somewhere else.
static var path := "user://settings.cfg"

static var _volumes: Dictionary[StringName, float] = DEFAULT_VOLUMES.duplicate()


## Reads the file and applies it. Without one, or with a broken one, the defaults hold.
static func load_file() -> void:
	var file := ConfigFile.new()
	if FileAccess.file_exists(path):
		file.load(path)
	for bus in DEFAULT_VOLUMES:
		var value: Variant = file.get_value(SECTION, String(bus).to_lower(), DEFAULT_VOLUMES[bus])
		_set_volume(bus, float(value) if value is float or value is int else DEFAULT_VOLUMES[bus])


static func save_file() -> Error:
	var file := ConfigFile.new()
	for bus in _volumes:
		file.set_value(SECTION, String(bus).to_lower(), _volumes[bus])
	return file.save(path)


static func get_volume(bus: StringName) -> float:
	return _volumes[bus]


static func set_volume(bus: StringName, value: float) -> void:
	_set_volume(bus, value)
	save_file()


## The ear judges loudness by ratios, so the middle of the scale is a quarter of the power.
static func _set_volume(bus: StringName, value: float) -> void:
	_volumes[bus] = snappedf(clampf(value, 0.0, 1.0), 0.01)
	var index := AudioServer.get_bus_index(bus)
	AudioServer.set_bus_volume_db(index, linear_to_db(maxf(pow(_volumes[bus], 2.0), 0.0001)))
	AudioServer.set_bus_mute(index, _volumes[bus] <= 0.0)
