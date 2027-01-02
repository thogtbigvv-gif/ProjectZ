class_name WorldEvents
extends Node
## Lets things happen in the settlement that nobody asked for: shots far away, a front, a
## trail in the snow. What there is to happen is in data/events (WorldEvent), what it changes
## is done by EventWork; this only decides when and which.
##
## The time between two draws is a different one every time, most of what is drawn at rare
## moments is nothing, and what has happened makes room for something else.

signal happened(event: WorldEvent)
## A crate has come down.
signal crate_fell(pile: GroundPile)

## Lots in the draw. With fewer among the events that fit, it is as likely as that that nothing
## happens: something rare does not become frequent because nothing else fits.
const LOTS := 40.0
## What has happened before counts less and less, but not less than this.
const OLD_STORY := 0.35
## Of what follows from something else: how often it is tried until it is given up.
const TRIES := 12
## Shorter than this from him, whoever hunts him has his attention.
const DANGER_M := 18.0

@export_group("Game minutes")
@export var gap_min := 40.0
@export var gap_max := 190.0
## A new world begins quietly.
@export var peace_min := 150.0
@export var peace_max := 330.0
## When he is busy, it is tried again after so long.
@export var wait_min := 4.0
@export var wait_max := 14.0

var is_paused := false
var rng := RandomNumberGenerator.new()
var work: EventWork

var _all: Array[WorldEvent] = []
var _until_draw := 0.0
## Event -> game minutes at which it last happened, and how often it has.
var _last: Dictionary[StringName, float] = {}
var _times: Dictionary[StringName, int] = {}
## Kind -> game minutes before which nothing like it happens.
var _quiet_until: Dictionary[StringName, float] = {}
## What follows: [event, game minutes, how often it was tried]
var _to_come: Array[Array] = []


func _ready() -> void:
	add_to_group(&"world_events")
	rng.randomize()
	_all = WorldEvent.get_all()
	work = EventWork.new(self)
	var clock := GameClock.find(self)
	if clock != null:
		clock.ticked.connect(_on_ticked)
	var story := Story.find(self)
	if story != null:                            # lines and objectives can do the same things
		story.effect_wanted.connect(func(word: String, value: String) -> void:
			if word in EventWork.WORDS:
				work.run(word, value))


## Those of the running session, or null, as in small tests.
static func find(node: Node) -> WorldEvents:
	return node.get_tree().get_first_node_in_group(&"world_events") as WorldEvents


func _on_ticked() -> void:
	work.look_around()
	var season := Season.find(self)
	if is_paused or season != null and season.is_shut_in():     # what happens then happens in the house
		return
	_go_on_with()
	_until_draw -= GameClock.TICK_MINUTES
	if _until_draw > 0.0:
		return
	var is_busy := is_he_busy()
	var event := draw(is_busy)
	_until_draw = rng.randf_range(wait_min, wait_max) if event == null and is_busy else rng.randf_range(gap_min, gap_max)


## One draw. Null if nothing came of it.
func draw(is_busy := false) -> WorldEvent:
	var facts := Facts.of(self)
	var fitting := _all.filter(func(event: WorldEvent) -> bool: return not (is_busy and event.wants_attention) and can_happen(event, facts))
	var sum := 0.0
	for event: WorldEvent in fitting:
		sum += get_weight(event)
	if rng.randf() * maxf(sum, LOTS) >= sum:
		return null
	while not fitting.is_empty():
		var index := rng.rand_weighted(PackedFloat32Array(fitting.map(get_weight)))
		if index < 0:
			return null
		var event := fitting[index] as WorldEvent
		if let_happen(event):
			return event
		fitting.remove_at(index)                 # there is no place for it at the moment
	return null


## Lots it has in the draw.
func get_weight(event: WorldEvent) -> float:
	return event.weight * maxf(1.0 / (1.0 + 0.4 * _times.get(event.id, 0)), OLD_STORY)


func can_happen(event: WorldEvent, facts: Facts) -> bool:
	var now := get_minutes()
	if event.weight <= 0.0 or now < _quiet_until.get(event.kind, 0.0):
		return false
	if event.most_times > 0 and _times.get(event.id, 0) >= event.most_times:
		return false
	if _last.has(event.id) and now - _last[event.id] < event.again_hours * 60.0:
		return false
	return Conditions.are_met(event.when, facts)


## Whatever the draw says. False if it cannot be done here and now, and then nothing has changed.
func let_happen(event: WorldEvent) -> bool:
	var story := Story.find(self)
	var is_first := true
	for entry in event.does:
		var word := entry.get_slice(" ", 0)
		var value := entry.trim_prefix(word).strip_edges()
		if word == "later":
			_follow_up(value.split(" ", false))
		elif word in EventWork.WORDS:
			if not work.run(word, value) and is_first:
				return false
		elif story != null:
			story.run([entry] as Array[String])
		is_first = false
	_last[event.id] = get_minutes()
	_times[event.id] = _times.get(event.id, 0) + 1
	_quiet_until[event.kind] = get_minutes() + event.kind_hours * 60.0
	happened.emit(event)
	return true


## Nobody wants to miss what happens, or to be disturbed by it now.
func is_he_busy() -> bool:
	var player := get_tree().get_first_node_in_group(&"player") as Player
	if player == null or not player.is_alive() or player.sleep.is_active() or player.interaction.is_active():
		return true
	if player.interaction.is_reading.is_valid() and player.interaction.is_reading.call():
		return true
	var storeys := Storeys.find(self)
	return storeys != null and storeys.is_climbing() or Shelter.get_threat(player, DANGER_M) == Shelter.Threat.HUNTED


func find_event(id: StringName) -> WorldEvent:
	for event in _all:
		if event.id == id:
			return event
	return null


func count(id: StringName) -> int:
	return _times.get(id, 0)


func get_minutes() -> float:
	var clock := GameClock.find(self)
	return clock.minutes if clock != null else 0.0


# --- what follows ---------------------------------------------------------------------------------

## "later <hours> <hours> <event>"
func _follow_up(words: PackedStringArray) -> void:
	_to_come.append([StringName(words[2]), get_minutes() + rng.randf_range(float(words[0]), float(words[1])) * 60.0, 0])


func _go_on_with() -> void:
	for entry in _to_come.duplicate():
		if get_minutes() < entry[1]:
			continue
		var event := find_event(entry[0])
		if event == null or not (event.wants_attention and is_he_busy()) and Conditions.are_met(event.when, Facts.of(self)) and let_happen(event) or entry[2] >= TRIES:
			_to_come.erase(entry)
		else:
			entry[1] = get_minutes() + rng.randf_range(wait_min, wait_max)
			entry[2] += 1


func is_to_come(id: StringName) -> bool:
	return _to_come.any(func(entry: Array) -> bool: return entry[0] == id)


# --- saved games ------------------------------------------------------------------------------------

func save_state() -> Dictionary:
	return {
		until_draw = snappedf(_until_draw, 0.01), last = _last.duplicate(), times = _times.duplicate(), quiet_until = _quiet_until.duplicate(),
		to_come = _to_come.map(func(entry: Array) -> Array: return [String(entry[0]), snappedf(entry[1], 0.01), entry[2]]), finds = work.save_state(),
	}


## An empty state is a new world, or one from before there were events.
func load_state(state: Dictionary) -> void:
	_until_draw = state.get("until_draw", rng.randf_range(peace_min, peace_max))
	_last.clear()
	_times.clear()
	_quiet_until.clear()
	_to_come.clear()
	for id: String in state.get("last", {}):
		_last[StringName(id)] = float(state.last[id])
	for id: String in state.get("times", {}):
		_times[StringName(id)] = int(state.times[id])
	for kind: String in state.get("quiet_until", {}):
		_quiet_until[StringName(kind)] = float(state.quiet_until[kind])
	for entry: Array in state.get("to_come", []):
		_to_come.append([StringName(entry[0]), float(entry[1]), int(entry[2])])
	work.load_state(state.get("finds", []))
