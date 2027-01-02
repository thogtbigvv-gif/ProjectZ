class_name Weather
extends Node
## Weather and the temperature outside. One spell of weather follows the other; which
## ones and for how long is decided by the world seed, so a world has its own winter.
##
## Wind, snow and sight glide from one spell to the next. Use the values here, not those
## of `type`.

signal changed(type: WeatherType)
## Something else begins, and this is over.
signal passed(type: WeatherType)

## Game minutes until a new spell has fully arrived.
const BLEND_MINUTES := 25.0
const WARMEST_HOUR := 15.0

@export var clock: GameClock
## How bad this winter is by now. May be missing, as in small tests.
@export var season: Season
@export_group("Season (°C)")
@export var mean_temperature := -21.0
## Difference between the mean and the warmest and coldest hour.
@export var daily_swing := 6.0
@export_group("")
## How a new world begins, to give a survivor some hours to get ready.
@export var first_type: WeatherType
@export var first_hours := 9.0

var type: WeatherType
var minutes_left := 0.0

var wind := 0.0
var snowfall := 0.0
var sight := 1.0
var noise_carry := 1.0
var tint := Color.WHITE
var outdoor_temperature := 0.0

var _spell := 0
var _offset := 0.0
var _all: Array[WeatherType] = []


func _ready() -> void:
	add_to_group(&"weather")
	_all = WeatherType.get_all()
	clock.ticked.connect(_on_ticked)
	load_state({})


func _exit_tree() -> void:
	NoiseBus.carry = 1.0


## The weather of the running game, or null, as in small tests.
static func find(node: Node) -> Weather:
	return node.get_tree().get_first_node_in_group(&"weather") as Weather


func set_type(new_type: WeatherType, hours: float, at_once := false) -> void:
	if new_type != type:
		passed.emit(type)
	type = new_type
	minutes_left = hours * 60.0
	_blend(1.0 if at_once else 0.0)
	changed.emit(type)


func save_state() -> Dictionary:
	return {type = String(type.id), minutes_left = snappedf(minutes_left, 0.01), spell = _spell,
		now = [wind, snowfall, sight, noise_carry, _offset].map(func(value: float) -> float: return snappedf(value, 0.001)), tint = tint.to_html(false)}


## An empty state is the start of a new game.
func load_state(state: Dictionary) -> void:
	_spell = int(state.get("spell", 0))
	type = WeatherType.find(StringName(state.get("type", first_type.id)))
	minutes_left = state.get("minutes_left", first_hours * 60.0)
	_blend(1.0)
	var now: Array = state.get("now", [])                # not in saves from before 0.6.4
	if now.size() == 5:
		wind = now[0]
		snowfall = now[1]
		sight = now[2]
		noise_carry = now[3]
		_offset = now[4]
		tint = Color.from_string(state.get("tint", ""), type.tint)
		_blend(0.0)


func _on_ticked() -> void:
	minutes_left -= GameClock.TICK_MINUTES
	if minutes_left <= 0.0:
		_next_spell()
	_blend(GameClock.TICK_MINUTES / BLEND_MINUTES * 2.5)


func _next_spell() -> void:
	_spell += 1
	var rng := RandomNumberGenerator.new()
	rng.seed = SandboxSettings.active.seed_for("weather/%d" % _spell)
	var others := _all.filter(func(other: WeatherType) -> bool: return other != type)
	var next := others[rng.rand_weighted(PackedFloat32Array(others.map(func(other: WeatherType) -> float: return other.weight)))] as WeatherType
	set_type(next, rng.randf_range(next.hours_min, next.hours_max))


## Moves everything a share of the way towards the current spell.
func _blend(share: float) -> void:
	var limits := season != null and season.get_severity() > 0.0
	wind = lerpf(wind, maxf(type.wind, season.wind) if limits else type.wind, share)
	snowfall = lerpf(snowfall, maxf(type.snowfall, season.snowfall) if limits else type.snowfall, share)
	sight = lerpf(sight, minf(type.sight, season.sight) if limits else type.sight, share)
	noise_carry = lerpf(noise_carry, minf(type.noise_carry, season.noise_carry) if limits else type.noise_carry, share)
	tint = tint.lerp(type.tint * season.tint if limits else type.tint, share)
	# In the great cold it makes less and less difference what weather it is.
	_offset = lerpf(_offset, type.temperature_offset * (1.0 - 0.8 * season.get_severity()) if limits else type.temperature_offset, share)
	outdoor_temperature = mean_temperature + daily_swing * cos((clock.hour - WARMEST_HOUR) / 24.0 * TAU) + _offset + (season.temperature if season != null else 0.0)
	NoiseBus.carry = noise_carry
