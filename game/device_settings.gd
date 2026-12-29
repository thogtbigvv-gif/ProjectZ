class_name DeviceSettings
extends RefCounted
## What belongs to this device and not to a playthrough: the volumes, the language and the window.
## Kept in a file of its own, so that loading an old save does not change how loud the game is.

## Bus -> volume from 0 to 1.
const DEFAULT_VOLUMES: Dictionary[StringName, float] = {&"Master": 1.0, &"Effects": 1.0, &"Ambience": 1.0, &"Interface": 1.0}
const LANGUAGES: Array[String] = ["en", "mn"]
const SECTION := "volume"
const SECTION_SCREEN := "screen"

## Tests point this somewhere else.
static var path := "user://settings.cfg"
## One of LANGUAGES, or "" for that of the device.
static var language := ""
static var is_full_screen := false

static var _volumes: Dictionary[StringName, float] = DEFAULT_VOLUMES.duplicate()
## What the engine had chosen before the player did.
static var _device_locale := ""


## Reads the file and applies it. Without one, or with a broken one, the defaults hold.
static func load_file() -> void:
	var file := ConfigFile.new()
	if FileAccess.file_exists(path):
		file.load(path)
	for bus in DEFAULT_VOLUMES:
		var value: Variant = file.get_value(SECTION, String(bus).to_lower(), DEFAULT_VOLUMES[bus])
		_set_volume(bus, float(value) if value is float or value is int else DEFAULT_VOLUMES[bus])
	var chosen: Variant = file.get_value(SECTION_SCREEN, "language", "")
	_set_language(chosen if chosen is String and chosen in LANGUAGES else "")
	var is_full: Variant = file.get_value(SECTION_SCREEN, "full", false)
	_set_full_screen(is_full if is_full is bool else false)


static func save_file() -> Error:
	var file := ConfigFile.new()
	for bus in _volumes:
		file.set_value(SECTION, String(bus).to_lower(), _volumes[bus])
	file.set_value(SECTION_SCREEN, "language", language)
	file.set_value(SECTION_SCREEN, "full", is_full_screen)
	return file.save(path)


static func get_volume(bus: StringName) -> float:
	return _volumes[bus]


static func set_volume(bus: StringName, value: float) -> void:
	_set_volume(bus, value)
	save_file()


static func set_language(code: String) -> void:
	_set_language(code)
	save_file()


static func set_full_screen(is_full: bool) -> void:
	_set_full_screen(is_full)
	save_file()


## The ear judges loudness by ratios, so the middle of the scale is a quarter of the power.
static func _set_volume(bus: StringName, value: float) -> void:
	_volumes[bus] = snappedf(clampf(value, 0.0, 1.0), 0.01)
	var index := AudioServer.get_bus_index(bus)
	AudioServer.set_bus_volume_db(index, linear_to_db(maxf(pow(_volumes[bus], 2.0), 0.0001)))
	AudioServer.set_bus_mute(index, _volumes[bus] <= 0.0)


static func _set_language(code: String) -> void:
	if code == language:
		return
	if language.is_empty():
		_device_locale = TranslationServer.get_locale()
	language = code
	TranslationServer.set_locale(code if not code.is_empty() else _device_locale)


static func _set_full_screen(is_full: bool) -> void:
	if is_full == is_full_screen:
		return                                    # the window stays as whoever started the game wants it
	is_full_screen = is_full
	if not OS.has_feature("mobile"):              # there it always is
		(Engine.get_main_loop() as SceneTree).root.mode = Window.MODE_FULLSCREEN if is_full else Window.MODE_WINDOWED
