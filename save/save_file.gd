class_name SaveFile
extends RefCounted
## The one saved game on disk: JSON with a version number.
##
## Writing never leaves a broken file behind: the new text goes to a temporary file
## first, and the previous save is kept as a backup that reading falls back to.
## Older versions are brought up to date step by step; newer ones are left alone.

## Raise this whenever the meaning of saved data changes, and add a step to _steps().
const VERSION := 3
const NAME := "session.json"
const SECTIONS: Array[String] = ["settings", "player", "zombies", "corpses", "piles", "doors", "windows", "containers", "world", "rooms", "fires", "furniture"]

## Tests and tools point this somewhere else, so that they never touch a real save.
static var directory := "user://saves"

## A file that could not be used is moved aside before a new one is written over it.
static var _keep_old_as := ""


class Result:
	## Empty if there is nothing to load.
	var data := {}
	## "" = fine, "damaged" = the save or its backup could not be read, "newer" = written
	## by a later version of the game.
	var problem := ""


## Not called get_path(): every script already has a built-in method of that name, and
## from outside that one would win and name this source file.
static func file_path() -> String:
	return directory.path_join(NAME)


static func exists() -> bool:
	return FileAccess.file_exists(file_path()) or FileAccess.file_exists(file_path() + ".bak")


static func write(session: Dictionary) -> Error:
	var data := session.duplicate()
	data.version = VERSION
	data.game = str(ProjectSettings.get_setting("application/config/version", ""))
	data.saved_at = int(Time.get_unix_time_from_system())
	var error := DirAccess.make_dir_recursive_absolute(directory)
	if error != OK:
		return error
	var path := file_path()
	var file := FileAccess.open(path + ".tmp", FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_string(JSON.stringify(data, "\t"))
	file.flush()
	error = file.get_error()
	file.close()
	if error != OK:
		return error                    # disk full: the old save is still in place
	if FileAccess.file_exists(path):
		error = DirAccess.rename_absolute(path, path + ".bak" if _keep_old_as.is_empty() else directory.path_join(_keep_old_as))
		if error != OK:
			return error
		_keep_old_as = ""
	return DirAccess.rename_absolute(path + ".tmp", path)


static func read() -> Result:
	var result := Result.new()
	_keep_old_as = ""
	var path := file_path()
	if FileAccess.file_exists(path):
		result = _read_one(path)
		if not result.problem.is_empty():
			_keep_old_as = "session.%s.%d.json" % [result.problem, int(Time.get_unix_time_from_system())]
		if result.problem != "damaged":
			return result
	if FileAccess.file_exists(path + ".bak"):
		var backup := _read_one(path + ".bak")
		if backup.problem.is_empty():
			result.data = backup.data
	return result


static func delete() -> void:
	for suffix: String in ["", ".bak", ".tmp"]:
		if FileAccess.file_exists(file_path() + suffix):
			DirAccess.remove_absolute(file_path() + suffix)


## Applies the steps from the data's own version up to `target`. `steps[n]` turns
## version n into n + 1. False if one is missing.
static func migrate(data: Dictionary, target: int, steps: Dictionary[int, Callable]) -> bool:
	while int(data.version) < target:
		var from := int(data.version)
		if not steps.has(from):
			return false
		steps[from].call(data)
		data.version = from + 1
	return true


## Points are saved in tiles, which mean the same whatever the size of the artwork.
static func pack_point(point: Vector2) -> Array:
	var tile := Iso.screen_to_tile(point)
	return [snappedf(tile.x, 0.001), snappedf(tile.y, 0.001)]


static func unpack_point(value: Variant, fallback := Vector2.ZERO) -> Vector2:
	if value is Array and (value as Array).size() == 2:
		return Iso.tile_to_screen(Vector2(float(value[0]), float(value[1])))
	return fallback


## Version n -> n + 1.
static func _steps() -> Dictionary[int, Callable]:
	return {1: _from_1_to_2, 2: _from_2_to_3}


## 2 (game 0.3) added windows that can break, time and weather, room temperatures and fires.
## An old game goes on in the morning of the first day, with a warm survivor.
static func _from_1_to_2(data: Dictionary) -> void:
	data.windows = {}
	data.world = {}
	data.rooms = {}
	data.fires = {}


## 3 (game 0.4) added tiredness, furniture that can be broken up and doors that are locked. Doors from before stay unlocked:
## nobody shall find themselves locked in.
static func _from_2_to_3(data: Dictionary) -> void:
	data.furniture = {}
	if data.get("player") is Dictionary:
		data.player.rest = RestComponent.MAXIMUM


static func _read_one(path: String) -> Result:
	var result := Result.new()
	result.problem = "damaged"
	var json := JSON.new()              # unlike parse_string() this reports no engine error
	if json.parse(FileAccess.get_file_as_string(path)) != OK or json.data is not Dictionary:
		return result
	var data: Dictionary = json.data
	if data.get("version") is not float:
		return result
	if int(data.version) > VERSION:
		result.problem = "newer"
		return result
	if not migrate(data, VERSION, _steps()):
		return result
	for section in SECTIONS:
		if data.get(section) is not Dictionary:
			return result
	result.data = data
	result.problem = ""
	return result
