class_name Snare
extends Interactable
## A loop of wire on a hare's path. Most nights it stays empty.

const CHANCE := 0.45
## When it is decided whether something went in.
const DAWN_HOUR := 5.0

var has_catch := false

var _hours := -1.0


func _init() -> void:
	super()
	gesture = &"take"


func _ready() -> void:
	add_to_group(&"snares")
	var clock := GameClock.find(self)
	if clock != null:
		_hours = clock.minutes / 60.0
		clock.ticked.connect(func() -> void: _look(clock))
	_apply()


func get_action() -> String:
	return tr("ACTION_TAKE_HARE") if has_catch else ""


func get_subject() -> String:
	return tr("SNARE_FULL" if has_catch else "SNARE_EMPTY")


func interact(by: Node2D) -> void:
	super(by)
	if not enabled or not has_catch or not by is Player:
		return
	has_catch = false
	_apply()
	(by as Player).deeds.add(&"hare")
	var hare := ItemDatabase.make(&"raw_hare")
	if not (by as Player).inventory.grid.add(hare):
		(by as Player).item_use.left_over.emit(hare)
	Sounds.play(&"pickup", global_position, by)


func save_state() -> Dictionary:
	return {catch = has_catch}


func load_state(state: Dictionary) -> void:
	has_catch = state.get("catch", false)
	_apply()


func _look(clock: GameClock) -> void:
	var before := _hours
	_hours = clock.minutes / 60.0
	if floori((before - DAWN_HOUR) / 24.0) == floori((_hours - DAWN_HOUR) / 24.0) or has_catch:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = SandboxSettings.active.seed_for("%s/%d" % [EntityId.of(self), clock.day])
	has_catch = rng.randf() < CHANCE
	_apply()


func _apply() -> void:
	var catch := get_node_or_null(^"../Catch") as CanvasItem
	if catch != null:
		catch.visible = has_catch
