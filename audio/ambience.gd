class_name Ambience
extends Node
## What the city sounds like when nothing happens: wind, the hum of an empty house, and
## things far away. Wind and hum also go on in the menu.

const FOLDER := "res://data/ambience/"
const FADE_PER_SECOND := 0.7
## The wind outside, heard from indoors.
const INDOOR_CUTOFF_HZ := 420.0
const OUTDOOR_CUTOFF_HZ := 9000.0
const INDOOR_LEVEL := 0.5
## The great cold is never quiet: share of the usual time between two sounds.
const GAP_IN_THE_COLD := 0.45

@export var gap_min := 16.0
@export var gap_max := 45.0

## Tells the hour. Without a clock, `hour` stays as it was set.
@export var clock: GameClock
## Tells how strong the wind is, in the same way.
@export var weather: Weather

var hour := 12.0
## Strength of the wind from 0 to 1.
var wind := 0.25
var is_indoors := false
## How hard the winter is, see Season.
var severity := 0.0

var _rng := RandomNumberGenerator.new()
var _events: Array[AmbientEvent] = []
var _loops: Dictionary[StringName, AudioStreamPlayer] = {}
var _levels: Dictionary[StringName, float] = {}
var _next_event := 10.0
var _filter: AudioEffectLowPassFilter


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for file in ResourceLoader.list_directory(FOLDER):
		_events.append(load(FOLDER + file) as AmbientEvent)
	for id: StringName in [&"wind_loop", &"storm_loop", &"room_loop"]:
		var event := SoundBank.get_event(id)
		var player := AudioStreamPlayer.new()
		player.stream = event.streams[0]
		player.bus = event.bus
		player.volume_db = -80.0
		add_child(player)
		player.play(_rng.randf() * player.stream.get_length())
		_loops[id] = player
		_levels[id] = 0.0
	_filter = AudioServer.get_bus_effect(AudioServer.get_bus_index(&"Ambience"), 0) as AudioEffectLowPassFilter


func _process(delta: float) -> void:
	if clock != null:
		hour = clock.hour
	if weather != null:
		wind = weather.wind
		severity = weather.season.get_severity() if weather.season != null else 0.0
	var ears := Sounds.listener
	is_indoors = is_instance_valid(ears) and District.building_at(ears) != null
	for id in _loops:
		_levels[id] = move_toward(_levels[id], get_target_level(id), FADE_PER_SECOND * delta)
		_loops[id].volume_db = SoundBank.get_event(id).volume_db + linear_to_db(maxf(_levels[id], 0.0001))
	var cutoff := INDOOR_CUTOFF_HZ if is_indoors else OUTDOOR_CUTOFF_HZ
	_filter.cutoff_hz = lerpf(_filter.cutoff_hz, cutoff, 1.0 - exp(-4.0 * delta))
	if get_tree().paused:
		return
	_next_event -= delta
	if _next_event <= 0.0:
		_next_event = _rng.randf_range(gap_min, gap_max) * lerpf(1.0, GAP_IN_THE_COLD, severity)
		var event := pick_event()
		if event != null:
			Sounds.play_around(event.sound, _rng.randf() * TAU, SoundBank.get_event(event.sound).range_m * _rng.randf_range(0.25, 0.6))


func _exit_tree() -> void:
	for player: AudioStreamPlayer in _loops.values():
		player.stop()


## How loud a loop should be, from 0 to 1.
func get_target_level(id: StringName) -> float:
	var through_walls := INDOOR_LEVEL if is_indoors else 1.0
	match id:
		&"wind_loop":
			return lerpf(0.3, 1.0, wind) * through_walls
		&"storm_loop":
			return smoothstep(0.45, 1.0, wind) * through_walls
	return 1.0 if is_indoors else 0.0


## One of the events that fit time, weather and place, or null.
func pick_event() -> AmbientEvent:
	var fitting := _events.filter(func(event: AmbientEvent) -> bool: return event.fits(hour, wind, is_indoors, severity))
	if fitting.is_empty():
		return null
	return fitting[_rng.rand_weighted(PackedFloat32Array(fitting.map(func(event: AmbientEvent) -> float: return event.weight)))]
