class_name ListPanel
extends WorldPanel
## A list of what can be done on the left, and beside it how things stand or, once something
## is chosen, what it brings, what it costs and the button that does it. Used for the stove,
## the tools and the sister; each only says what is in the list.

## One line of the list.
class Entry:
	var id: String
	var text: String
	var icon: Texture2D
	## Grey, because it cannot be done now. One can still look at why.
	var is_dim := false
	## Shown when it is chosen.
	var lines: Array[Condition.Line] = []
	## On the button below the lines. Without one, choosing the entry does it at once.
	var action := ""
	var does: Callable

	func _init(new_id: String, new_text: String, new_does := Callable()) -> void:
		id = new_id
		text = new_text
		does = new_does


const LIST_PC := 150.0
const LIST_TOUCH := 236.0
const SIDE_PC := 190.0
const SIDE_TOUCH := 300.0
## So much of the screen may the list take before it scrolls.
const MOST_PC := 210.0
const MOST_TOUCH := 232.0

var _entries: Array[Entry] = []
var _chosen := ""

@onready var _title: Label = %Title
@onready var _list: VBoxContainer = %List
@onready var _scroll: ScrollContainer = %Scroll
@onready var _side: VBoxContainer = %Side
@onready var _name: Label = %Name
@onready var _lines: ConditionReport = %Lines
@onready var _action: Button = %Action


func _ready() -> void:
	super()
	_action.pressed.connect(_act)


func set_touch(enabled: bool) -> void:
	_side.custom_minimum_size.x = SIDE_TOUCH if enabled else SIDE_PC
	_lines.custom_minimum_size.x = _side.custom_minimum_size.x
	# As the rest panel: on a phone at the lower edge, so that the clock stays free.
	_panel.anchor_top = 1.0 if enabled else 0.5
	_panel.anchor_bottom = _panel.anchor_top
	_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN if enabled else Control.GROW_DIRECTION_BOTH
	super(enabled)
	if is_open():
		_refresh()


func close() -> void:
	_chosen = ""
	super()


func choose(id: String) -> void:
	_chosen = id
	_refresh()


## Starts `work` and steps aside. Afterwards one is back, with the same thing chosen if there
## is more of it to do: four windows are not four walks to the bench.
func _begin(work: Work, verb_key: String) -> void:
	var thing := _thing
	if not work.begin(_player, verb_key):
		return
	close()
	_player.task.ended.connect(func(is_completed: bool) -> void:
		if not is_completed or not is_instance_valid(thing) or is_open() or Condition.get_threat(_player) == Shelter.Threat.HUNTED:
			return
		_open_at(thing)
		var again := _find(work.id)
		if again != null and not again.is_dim:
			choose(work.id), CONNECT_ONE_SHOT)


## As if somebody had pressed the entry.
func press(id: String) -> void:
	var entry := _find(id)
	if entry != null:
		_on_pressed(_entries.find(entry))


func get_entry_ids() -> Array:
	return _entries.map(func(entry: Entry) -> String: return entry.id)


## What stands beside the list. For the tests.
func get_state_text() -> String:
	return "\n".join(PackedStringArray(_get_summary().map(func(line: Condition.Line) -> String: return line.text)))


func _get_title() -> String:
	return ""


## What stands beside the list as long as nothing is chosen.
func _get_summary() -> Array[Condition.Line]:
	return []


func _get_entries() -> Array[Entry]:
	return []


func _refresh() -> void:
	if not is_instance_valid(_thing):
		return
	_title.text = _get_title()
	_entries = _get_entries()
	while _list.get_child_count() < _entries.size():
		_add_button()
	for i in _list.get_child_count():
		var button := _list.get_child(i) as Button
		button.visible = i < _entries.size()
		if button.visible:
			var entry := _entries[i]
			button.text = entry.text
			button.icon = entry.icon
			button.modulate = Color(1, 1, 1, 0.55) if entry.is_dim else Color.WHITE
			button.set_pressed_no_signal(entry.id == _chosen)
	_show_side()
	_shrink()


func _show_side() -> void:
	var entry := _find(_chosen)
	_name.visible = entry != null
	_action.visible = entry != null and not entry.action.is_empty()
	if entry == null:
		_chosen = ""
		_lines.show_lines(_get_summary())
		return
	_name.text = entry.text
	_lines.show_lines(entry.lines)
	_action.text = entry.action
	_action.disabled = entry.is_dim


func _find(id: String) -> Entry:
	for entry in _entries:
		if entry.id == id:
			return entry
	return null


func _add_button() -> void:
	var button := Button.new()
	button.theme_type_variation = &"ListButton"
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.focus_mode = Control.FOCUS_NONE
	button.toggle_mode = true
	button.expand_icon = false
	button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	button.mouse_filter = Control.MOUSE_FILTER_PASS           # a finger may scroll the list from here
	_list.add_child(button)
	button.pressed.connect(_on_pressed.bind(button.get_index()))
	button.pressed.connect(Sounds.play_interface.bind(&"ui_click"))


func _on_pressed(index: int) -> void:
	var entry := _entries[index]
	if entry.action.is_empty():
		entry.does.call()
		if is_open():
			_refresh()
	else:
		choose(entry.id if _chosen != entry.id else "")


func _act() -> void:
	var entry := _find(_chosen)
	if entry != null and not entry.is_dim:
		entry.does.call()
		if is_open():
			_refresh()


## As high as the list, but never higher than the screen.
func _shrink() -> void:
	var height := 0.0
	for child: Control in _list.get_children():
		if child.visible:
			height += child.get_combined_minimum_size().y + _list.get_theme_constant(&"separation")
	_scroll.custom_minimum_size = Vector2(LIST_TOUCH if _touch else LIST_PC, minf(height, MOST_TOUCH if _touch else MOST_PC))
	super()


## What something costs, with what there is of it.
static func get_cost_lines(costs: Dictionary[StringName, int], stores: Stores) -> Array[Condition.Line]:
	var lines: Array[Condition.Line] = []
	for id in costs:
		var there := stores.count(id)
		var item_name := TranslationServer.translate(ItemDatabase.get_item(id).name_key)
		lines.append(Condition.Line.new("%s  %d / %d" % [item_name, there, costs[id]], Condition.Level.FINE if there >= costs[id] else Condition.Level.WARN))
	return lines
