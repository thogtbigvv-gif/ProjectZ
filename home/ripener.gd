class_name Ripener
extends Interactable
## Something that needs nothing but time: meat on the drying rack, onions in a jar. One puts in
## what it wants and comes back the next day.

@export var wants: StringName
## What is left over of that at once, such as an empty bottle.
@export var leaves: StringName
@export var gives: StringName
@export var count := 3
## Game hours.
@export var hours := 24.0
## "Hang up", "Water": what one does to begin.
@export var action_key := ""

## When it is ready, in the clock's minutes, or below zero if there is nothing in it.
var _ready_at := -1.0
var _clock: GameClock


func _init() -> void:
	super()
	gesture = &"take"


func _ready() -> void:
	add_to_group(&"ripeners")
	_clock = GameClock.find(self)
	if _clock != null:
		_clock.ticked.connect(_show)
	_show()


func is_empty() -> bool:
	return _ready_at < 0.0


func is_ripe() -> bool:
	return not is_empty() and (_clock == null or _clock.minutes >= _ready_at)


func get_action() -> String:
	if is_ripe():
		return tr("ACTION_TAKE_RIPE") % [tr(ItemDatabase.get_item(gives).name_key), count]
	var player := get_tree().get_first_node_in_group(&"player") as Player
	return tr(action_key) if is_empty() and player != null and Stores.around(player).count(wants) > 0 else ""


func get_subject() -> String:
	var item_name := tr(ItemDatabase.get_item(gives).name_key)
	if is_empty():
		return tr("RIPE_NEEDS") % [item_name, tr(ItemDatabase.get_item(wants).name_key)]
	return item_name if is_ripe() else tr("RIPE_IN") % [item_name, maxi(ceili((_ready_at - _clock.minutes) / 60.0), 1)]


func get_refusal() -> String:
	return "NOTICE_NOT_RIPE" if not is_empty() else "NOTICE_NOTHING_FOR_IT"


func interact(by: Node2D) -> void:
	super(by)
	var player := by as Player
	if not enabled or player == null:
		return
	if is_ripe():
		_ready_at = -1.0
		_hand_over(gives, count, player)
		player.deeds.add(&"make")
	elif is_empty() and Stores.around(player).take(wants):
		_ready_at = (_clock.minutes if _clock != null else 0.0) + hours * 60.0
		if not leaves.is_empty():
			_hand_over(leaves, 1, player)
	else:
		return
	Sounds.play(&"pickup", global_position, by)
	_show()


func save_state() -> Dictionary:
	return {ready_at = _ready_at}


func load_state(state: Dictionary) -> void:
	_ready_at = float(state.get("ready_at", -1.0))
	_show()


func _hand_over(id: StringName, number: int, player: Player) -> void:
	var stack := ItemDatabase.make(id, number)
	if not Stores.around(player).put(stack):
		player.item_use.left_over.emit(stack)


func _show() -> void:
	var full := get_node_or_null(^"../Full") as CanvasItem
	if full != null:
		full.visible = not is_empty()
