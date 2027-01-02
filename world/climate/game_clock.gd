class_name GameClock
extends Node
## Time in the city, counted in game minutes since the midnight before the first day.
##
## Everything that happens in game time - rooms cooling down, wood burning away, snow
## clouds passing - runs on `ticked`, in steps of TICK_MINUTES. The result therefore does
## not depend on the frame rate or on how long a day is set to last.

signal ticked

const MINUTES_PER_DAY := 1440.0
const TICK_MINUTES := 0.5

@export_range(0, 24) var start_hour := 10.0

var minutes := 0.0

var hour: float:
	get: return fposmod(minutes, MINUTES_PER_DAY) / 60.0
## The first day is day 1.
var day: int:
	get: return floori(minutes / MINUTES_PER_DAY) + 1

var _until_tick := TICK_MINUTES


func _ready() -> void:
	add_to_group(&"clock")
	minutes = start_hour * 60.0


func _physics_process(delta: float) -> void:
	advance(delta * get_speed())


## The running clock, or null, as in small tests.
static func find(node: Node) -> GameClock:
	return node.get_tree().get_first_node_in_group(&"clock") as GameClock


## Game minutes per second.
func get_speed() -> float:
	return MINUTES_PER_DAY / (SandboxSettings.active.day_minutes * 60.0)


func advance(game_minutes: float) -> void:
	while game_minutes >= _until_tick:
		game_minutes -= _until_tick
		minutes += _until_tick
		_until_tick = TICK_MINUTES
		ticked.emit()
	minutes += game_minutes
	_until_tick -= game_minutes


func get_time_text() -> String:
	var total := floori(fposmod(minutes, MINUTES_PER_DAY))
	return "%02d:%02d" % [total / 60, total % 60]


## The time of day in so many game minutes, to the next ten: "14:30".
func write_after(game_minutes: float) -> String:
	var then := roundi((minutes + game_minutes) / 10.0) * 10 % int(MINUTES_PER_DAY)
	return "%02d:%02d" % [then / 60, then % 60]


func save_state() -> Dictionary:
	return {minutes = snappedf(minutes, 0.01)}


## An empty state is the start of a new game.
func load_state(state: Dictionary) -> void:
	minutes = maxf(state.get("minutes", start_hour * 60.0), 0.0)
	_until_tick = TICK_MINUTES
