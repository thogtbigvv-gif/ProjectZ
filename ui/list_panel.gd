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
	## Below the text: what stands in its way, for example. And a number at the right.
	var note := ""
	var note_level := Condition.Level.FINE
	var aside := ""
	## 0..1 on a thin bar below the text, or -1 for none.
	var progress := -1.0
	## What the bar is filled with, and what has come to it today, beside the text.
	var bar_color := UiStyle.BAR
	var gain := ""
	## The heading it stands under. Entries of one section follow each other.
	var section := ""
	## Shown when it is chosen.
	var lines: Array[Condition.Line] = []
	## On the button below the lines. Without one, choosing the entry does it at once, or, if
	## there is nothing to do, only shows the lines.
	var action := ""
	## On the button instead, if it is dim: why it cannot be pressed.
	var refusal := ""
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
const MOST_PC := 232.0
const MOST_TOUCH := 226.0
## The same for what stands beside it.
const WORDS_PC := 256.0
const WORDS_TOUCH := 226.0
const PAGE_PC := 20.0
const PAGE_TOUCH := 32.0

var _entries: Array[Entry] = []
var _rows: Array[ListRow] = []
var _headings: Array[Section] = []
var _chosen := ""
## Where one is, if there are several pages. See _get_pages().
var _tab: StringName = &""

@onready var _left: VBoxContainer = %Left
@onready var _list: VBoxContainer = %List
@onready var _scroll: ScrollContainer = %Scroll
@onready var _page_row: HBoxContainer = %Pages
@onready var _side: VBoxContainer = %Side
@onready var _shown: Control = %Chosen
@onready var _frame: Control = %Frame
@onready var _picture: TextureRect = %Picture
@onready var _name: Label = %Name
@onready var _words: ScrollContainer = %Words
@onready var _lines: ConditionReport = %Lines
@onready var _action: Button = %Action
@onready var _gap: Control = %Gap


func _ready() -> void:
	super()
	_action.pressed.connect(_act)
	_lines.minimum_size_changed.connect(_fit_words)


func set_touch(enabled: bool) -> void:
	# As the rest panel: on a phone at the lower edge, so that the clock stays free.
	_panel.anchor_top = 1.0 if enabled else 0.5
	_panel.anchor_bottom = _panel.anchor_top
	_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN if enabled else Control.GROW_DIRECTION_BOTH
	super(enabled)
	if is_open():
		_refresh()


## How wide the list and what stands beside it are.
func _get_widths() -> Vector2:
	return Vector2(LIST_TOUCH, SIDE_TOUCH) if _touch else Vector2(LIST_PC, SIDE_PC)


func close() -> void:
	_chosen = ""
	super()


func choose(id: String) -> void:
	_chosen = id
	_refresh()
	var place := _entries.find(_find(id))
	if place < 0 or not is_open():
		return
	await get_tree().process_frame               # until the rows know how high they are
	if place < _rows.size() and _rows[place].is_visible_in_tree():
		_scroll.ensure_control_visible(_rows[place])


## Starts `work` and steps aside. Afterwards one is back, with the same thing chosen if there
## is more of it to do: four windows are not four walks to the bench.
func _begin(work: Work, verb_key: String) -> void:
	var thing := _thing
	if not work.begin(_player, verb_key):    # something has been used up a moment ago, or the hands are busy
		Sounds.play_interface(&"ui_refuse")
		return
	close()
	_player.task.ended.connect(func(is_completed: bool) -> void:
		if not is_completed or not await _see_result():
			return
		if not is_instance_valid(thing) or is_open() or _player.task.is_busy() or Condition.get_threat(_player) == Shelter.Threat.HUNTED:
			return
		_open_at(thing)
		var again := _find(work.id)
		if again != null and not again.is_dim:
			choose(work.id), CONNECT_ONE_SHOT)


## Waits until one has seen what has been made. False if one has gone on to something else meanwhile.
func _see_result() -> bool:
	return true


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


## ID -> what is written on it, in their order. None if everything is on one page.
func _get_pages() -> Dictionary[StringName, String]:
	return {}


func turn_to(page: StringName) -> void:
	_tab = page
	_chosen = ""
	_scroll.scroll_vertical = 0
	if is_open():
		_refresh()


func get_page() -> StringName:
	return _tab


func _show_pages() -> void:
	var pages := _get_pages()
	_page_row.visible = pages.size() > 1
	if not pages.is_empty() and not pages.has(_tab):
		_tab = pages.keys()[0]
	while _page_row.get_child_count() < pages.size():
		var button := Button.new()
		button.toggle_mode = true
		button.focus_mode = Control.FOCUS_NONE
		button.theme_type_variation = &"PageButton"
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.pressed.connect(func() -> void: turn_to(button.get_meta(&"page")))
		button.pressed.connect(Sounds.play_interface.bind(&"ui_click"))
		_page_row.add_child(button)
	for i in _page_row.get_child_count():
		var button := _page_row.get_child(i) as Button
		button.visible = i < pages.size()
		if button.visible:
			button.set_meta(&"page", pages.keys()[i])
			button.text = pages.values()[i]
			button.custom_minimum_size.y = PAGE_TOUCH if _touch else PAGE_PC
			button.set_pressed_no_signal(pages.keys()[i] == _tab)


## What stands beside the list as long as nothing is chosen.
func _get_summary() -> Array[Condition.Line]:
	return []


func _get_entries() -> Array[Entry]:
	return []


func _refresh() -> void:
	if not is_instance_valid(_thing):
		return
	_show_pages()
	_side.custom_minimum_size.x = _get_widths().y
	_lines.custom_minimum_size.x = _get_widths().y - 8.0    # room for the scroll bar
	_head.title = _get_title()
	_entries = _get_entries()
	while _rows.size() < _entries.size():
		_add_row()
	for i in _rows.size():
		_rows[i].visible = i < _entries.size()
		_headings[i].visible = _rows[i].visible and not _entries[i].section.is_empty() and (i == 0 or _entries[i - 1].section != _entries[i].section)
		if _rows[i].visible:
			_headings[i].text = _entries[i].section
			_rows[i].show_entry(_entries[i])
			_rows[i].set_pressed_no_signal(_entries[i].id == _chosen)
	_show_side()
	_shrink()


func _show_side() -> void:
	_words.scroll_vertical = 0
	var entry := _find(_chosen)
	_words.show()
	_shown.visible = entry != null
	_action.visible = entry != null and not entry.action.is_empty()
	if entry == null:
		_chosen = ""
		_lines.show_lines(_get_summary())
		return
	_name.text = entry.text
	UiStyle.show_picture(_picture, entry.icon, 2.4)
	_frame.visible = entry.icon != null
	_lines.show_lines(entry.lines)
	_action.text = entry.refusal if entry.is_dim and not entry.refusal.is_empty() else entry.action
	_action.disabled = entry.is_dim


func _find(id: String) -> Entry:
	for entry in _entries:
		if entry.id == id:
			return entry
	return null


func _add_row() -> void:
	var heading := Section.new()
	_list.add_child(heading)
	_headings.append(heading)
	var row := ListRow.new()
	_list.add_child(row)
	row.pressed.connect(_on_pressed.bind(_rows.size()))
	row.pressed.connect(Sounds.play_interface.bind(&"ui_click"))
	_rows.append(row)


func _on_pressed(index: int) -> void:
	var entry := _entries[index]
	if entry.action.is_empty() and entry.does.is_valid():
		_chosen = ""                         # what it changes stands beside the list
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
	var most := MOST_TOUCH if _touch else MOST_PC
	if _page_row.visible:
		most -= (PAGE_TOUCH if _touch else PAGE_PC) + 6.0
		height = most                        # so that nothing jumps when one turns a page
	for child: Control in _left.get_children():
		if child != _scroll and child.visible:
			most -= child.get_combined_minimum_size().y + _left.get_theme_constant(&"separation")
	_fit_words()
	_scroll.custom_minimum_size = Vector2(_get_widths().x, minf(height, most))
	super()


## What stands beside the list scrolls as well, if it is more than the screen can hold.
func _fit_words() -> void:
	var most := WORDS_TOUCH if _touch else WORDS_PC
	if _page_row.visible:
		most -= (PAGE_TOUCH if _touch else PAGE_PC) + 6.0
	for child: Control in _side.get_children():
		if child != _words and child.visible:
			most -= child.get_combined_minimum_size().y + _side.get_theme_constant(&"separation")
	_words.custom_minimum_size.y = minf(_lines.get_combined_minimum_size().y, maxf(most, 40.0))


## What something costs, with what there is of it.
static func get_cost_lines(costs: Dictionary[StringName, int], stores: Stores) -> Array[Condition.Line]:
	var lines: Array[Condition.Line] = []
	for id in costs:
		var there := stores.count(id)
		var is_enough := there >= costs[id]
		lines.append(Condition.Line.new("%d x %s" % [costs[id], _get_item_name(id)], Condition.Level.FINE if is_enough else Condition.Level.WARN,
				&"check" if is_enough else &"missing", TranslationServer.translate("COST_THERE") % there))
		var item := ItemDatabase.get_item(id)
		if not is_enough and item != null and not item.where_key.is_empty():
			lines.append(Condition.Line.new(TranslationServer.translate("COST_WHERE") % TranslationServer.translate(item.where_key)))
	return lines


## What there is too little of, in one line. Empty if there is enough of everything.
static func get_missing(costs: Dictionary[StringName, int], stores: Stores) -> String:
	var names := PackedStringArray()
	for id in costs:
		if stores.count(id) < costs[id]:
			names.append(_get_item_name(id))
	return TranslationServer.translate("COST_MISSING") % ", ".join(names) if not names.is_empty() else ""


## An entry for `work`: what can be done now stands first and bright, and what cannot says why.
func _make_entry(work: Work, stores: Stores, verb_key: String) -> Entry:
	var entry := Entry.new(work.id, work.title, _begin.bind(work, verb_key))
	entry.icon = work.icon
	entry.aside = work.aside
	entry.is_dim = not work.is_possible(stores)
	entry.action = tr(work.action_key)
	entry.lines = [Condition.Line.new(work.text)]
	if work.is_done:
		entry.action = tr("WORK_DONE")
		entry.section = tr("LIST_DONE")
		return entry
	var missing := get_missing(work.costs, stores)
	entry.lines.append(Condition.Line.new(tr("COST_TIME"), Condition.Level.FINE, &"", tr("TIME_MINUTES") % work.get_minutes(_player)))
	entry.lines.append_array(_get_need_lines(work))
	entry.lines.append_array(get_cost_lines(work.costs, stores))
	if not work.tool.is_empty():
		var has_tool := Tools.find(_player, work.tool, stores) != null
		entry.lines.append(Condition.Line.new(Tools.get_names(work.tool), Condition.Level.FINE if has_tool else Condition.Level.WARN, &"check" if has_tool else &"missing", tr("COST_TOOL")))
	if work.fuel_minutes > 0.0:
		entry.lines.append(Condition.Line.new(tr("COST_FIRE") % roundi(work.fuel_minutes)))
	if not work.is_unknown and work.needs.all(func(need: Work.Need) -> bool: return need.is_met) and not work.problem.is_empty() and (work.tool.is_empty() or work.problem != tr("NEEDS_TOOL") % Tools.get_names(work.tool)):
		entry.lines.append(Condition.Line.new(work.problem, Condition.Level.WARN, &"missing"))
	entry.section = tr("LIST_MISSING" if entry.is_dim else "LIST_POSSIBLE")
	if work.is_unknown:
		entry.section = tr("LIST_UNKNOWN")
		missing = ""
	entry.note = missing if not missing.is_empty() else work.problem
	if work.is_out_of_reach:
		entry.note = work.problem
		missing = ""
	entry.refusal = tr("LIST_MISSING") if not missing.is_empty() else tr("LIST_UNKNOWN") if work.is_unknown else work.problem
	return entry


## What he has to know, to be able to do and to have built for it, and where to look for a book he has not got.
func _get_need_lines(work: Work) -> Array[Condition.Line]:
	var lines: Array[Condition.Line] = []
	for need in work.needs:
		lines.append(Condition.Line.new(need.text, Condition.Level.FINE if need.is_met else Condition.Level.WARN, &"check" if need.is_met else &"missing", tr("NEED_" + String(need.icon).to_upper())))
		if not need.is_met and need.icon == &"book" and not work.hint.is_empty():
			lines.append(Condition.Line.new(work.hint))
	return lines


## What is possible first, then the rest, each in the order it came in.
static func _in_sections(entries: Array[Entry]) -> Array[Entry]:
	var numbers := {}
	for entry in entries.filter(func(one: Entry) -> bool: return not one.is_dim) + entries.filter(func(one: Entry) -> bool: return one.is_dim):
		numbers[entry.section] = numbers.get(entry.section, 0) + 1
	var sections := numbers.keys()
	for key: String in ["LIST_UNKNOWN", "LIST_DONE"]:     # what cannot be done yet, and then what need not
		var last := String(TranslationServer.translate(key))
		if last in sections:
			sections.erase(last)
			sections.append(last)
	var result: Array[Entry] = []
	for section: String in sections:
		result.append_array(entries.filter(func(entry: Entry) -> bool: return entry.section == section))
	for entry in result:
		entry.section += "  %d" % numbers[entry.section]
	return result


static func _get_item_name(id: StringName) -> String:
	return TranslationServer.translate(ItemDatabase.get_item(id).name_key)
