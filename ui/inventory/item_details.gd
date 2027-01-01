class_name ItemDetails
extends HBoxContainer
## The lower part of the bag: what the selected thing is, what it does and what it is good for.
## With nothing selected: how the survivor is doing. Keeps its height, whatever there is to say,
## so that nothing moves under a finger.

const HEIGHT_PC := 69.0
const HEIGHT_TOUCH := 72.0
## So many rows of text have room below the name.
const ROWS_PC := 4
const ROWS_TOUCH := 3
## A name and its number stay on one line, unless the text is a whole sentence.
const NO_BREAK := "\u00a0"
const LONGEST_UNBROKEN := 24
## So many things something is good for get named.
const MOST_USES := 4
const MOST_USES_TOUCH := 3
## Below this share of what it promises, food or medicine is as good as wasted.
const HARDLY_USEFUL := 0.2

var _touch := false
var _stack: ItemStack
var _is_worn := false
## The rest of the text instead of the numbers: a tap switches between them.
var _shows_text := false

@onready var _text_side: Control = %Text
@onready var _summary: ConditionReport = %Summary
@onready var _name_row: Control = %NameRow
@onready var _mark: Mark = %CategoryMark
@onready var _name: Label = %ItemName
@onready var _facts: Label = %ItemFacts
@onready var _compared_row: Control = %ComparedRow
@onready var _compared_mark: Mark = %ComparedMark
@onready var _compared: Label = %Compared
@onready var _text: Label = %ItemText
@onready var _obstacle: Label = %Obstacle
@onready var _progress: StatBar = %Progress


func _ready() -> void:
	_text_side.gui_input.connect(_on_text_input)
	_text_side.resized.connect(_share_rows)


func set_touch(enabled: bool) -> void:
	_touch = enabled
	custom_minimum_size.y = HEIGHT_TOUCH if enabled else HEIGHT_PC
	_summary.most_rows = ROWS_TOUCH + 1 if enabled else ROWS_PC
	_share_rows()


## `stack` may be null. `grid` is where it lies, null if it is worn. `now` is what is worn or held in
## its place, or null.
func show_stack(stack: ItemStack, grid: InventoryGrid, now: ItemStack = null) -> void:
	if stack != _stack:
		_shows_text = false
	_stack = stack
	_is_worn = grid == null
	_text.modulate = UiStyle.DIM if stack != null else UiStyle.FAINT
	var changes := _compare(stack, now) if stack != null and now != null and stack != now else PackedStringArray()
	_compared.text = _describe_changes(changes, now)
	if not changes.is_empty():
		_compared_mark.icon = &"worse" if "-" in changes[0] else &"better"       # the first is the one that counts
	if stack == null:
		_text.text = tr("HINT_ITEMS_KEYS")
	else:
		_mark.icon = UiStyle.get_category_icon(stack.item.category)
		_mark.color = UiStyle.get_category_color(stack.item.category).lightened(0.25)
		_name.text = tr(stack.item.name_key) + ("  x%d" % stack.count if stack.count > 1 else "")
		_facts.text = get_facts(stack, _touch)
		_text.text = _describe(stack.item)
	_share_rows()


## What changes by itself while the bag is open: the air, the time, the fire one stands at.
func show_state(player: Player) -> void:
	_summary.visible = _stack == null
	if _summary.visible:
		_summary.show_summary(player)
	var note := _get_note(player)
	if note != _obstacle.text:
		_obstacle.text = note
		_share_rows()
	_progress.visible = player.item_use.is_busy()
	_progress.reset(player.item_use.progress)


## What speaks against using it now, or empty.
func _get_note(player: Player) -> String:
	if _stack == null:
		return ""
	if _stack.item.find(WeaponProperties) != null and _stack.get_condition() < Damage.WORN_BELOW:
		return tr("ITEM_WORN") % roundi((1.0 - Damage.condition_factor(_stack.get_condition())) * 100.0)
	if _is_worn or _stack.item.slot != ItemDefinition.Slot.NONE or _stack.item.find(UsableProperties) == null or player.item_use.is_busy():
		return ""
	var refusal := player.item_use.refusal(_stack)
	if not refusal.is_empty():
		return tr(refusal)
	return tr("ITEM_WASTED") if player.item_use.get_benefit(_stack) < HARDLY_USEFUL else ""


## What it is, and what the house still needs it for or what is cooked from it. A phone has
## room for one of the two.
func _describe(item: ItemDefinition) -> String:
	var home := Home.find(self)
	var uses := home.get_uses(item.id) if home != null else PackedStringArray()
	if uses.is_empty():
		return tr(item.description_key)
	var most := MOST_USES_TOUCH if _touch else MOST_USES
	var line := tr("ITEM_GOOD_FOR") % ", ".join(uses.slice(0, most)) + ("…" if uses.size() > most else "")
	return line if _touch else tr(item.description_key) + "\n" + line


## Whether it is better than what he has already, so that nobody has to remember numbers.
func _compare(stack: ItemStack, now: ItemStack) -> PackedStringArray:
	var changes := PackedStringArray()
	for block in stack.item.properties:
		var other := now.item.find(block.get_script())
		if other != null:
			changes.append_array(block.compare(other))
	return changes


## A phone has room for the one that counts.
func _describe_changes(changes: PackedStringArray, now: ItemStack) -> String:
	if changes.is_empty():
		return ""
	return changes[0] if _touch else tr("ITEM_COMPARED") % [tr(now.item.name_key), _keep_together(changes)]


## Kind, weight, condition and what it does. `is_short` leaves out what one can do without.
static func get_facts(stack: ItemStack, is_short := false) -> String:
	var parts := PackedStringArray([_tr("CATEGORY_" + ItemDefinition.Category.find_key(stack.item.category)), "%.2f kg" % stack.get_weight()])
	if stack.count > 1 and not is_short:
		parts[-1] += " (%s)" % (_tr("STAT_EACH") % ("%.2f kg" % stack.item.weight_kg))
	if stack.item.has_durability():
		parts.append("%s %d%%" % [_tr("STAT_CONDITION"), ceili(stack.get_condition() * 100.0)])
	for block in stack.item.properties:
		parts.append_array(block.describe())
	if stack.item.rarity >= ItemDefinition.Rarity.RARE and not is_short:
		parts.append(_tr("RARITY_" + ItemDefinition.Rarity.find_key(stack.item.rarity)))
	return _keep_together(parts)


static func _keep_together(parts: PackedStringArray) -> String:
	for i in parts.size():
		if parts[i].length() <= LONGEST_UNBROKEN:
			parts[i] = parts[i].replace(" ", NO_BREAK)
	return "   ".join(parts)


static func _tr(key: String) -> String:
	return TranslationServer.translate(key)


## What is in the way comes first, then the numbers, then how they compare; the description gets
## what is left. Or the description alone, after a tap.
func _share_rows() -> void:
	_name_row.visible = _stack != null
	_obstacle.visible = _stack != null and not _shows_text and not _obstacle.text.is_empty()
	_compared_row.hide()
	if _stack == null:
		_facts.hide()
		_text.visible = not _touch
		_text.max_lines_visible = -1
		_text.custom_minimum_size.y = 0.0
		return
	var left := ROWS_TOUCH if _touch else ROWS_PC
	if _shows_text and _limit(_text, left + 1) > left:
		_name_row.hide()
		left += 1
	left -= _limit(_obstacle, left) if _obstacle.visible else 0
	_facts.visible = not _shows_text and left > 0
	var is_compared := not _shows_text and left > 1 and not _compared.text.is_empty()
	left -= _limit(_facts, left - (1 if is_compared else 0)) if _facts.visible else 0
	_compared_row.visible = is_compared
	_compared_mark.row_height = _compared.get_line_height()
	left -= _limit(_compared, left, _compared_mark.custom_minimum_size.x + 4.0) if is_compared else 0
	_text.visible = left > 0
	if left > 0:
		_limit(_text, left)


## Shows no more than `rows` lines of `label`, which has `less` pixels less than the whole width.
## Returns how many it needs of them.
func _limit(label: Label, rows: int, less := 0.0) -> int:
	label.size.x = _text_side.size.x - less        # it may still be hidden, and then has no width yet
	var lines := clampi(label.get_line_count(), 1, rows)
	label.max_lines_visible = lines
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_WORD_ELLIPSIS
	label.custom_minimum_size.y = lines * label.get_line_height() + (lines - 1) * label.get_theme_constant(&"line_spacing")
	return lines


## Where there is no room for everything, a tap shows the rest.
func _on_text_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click == null or not click.pressed or click.button_index != MOUSE_BUTTON_LEFT or _stack == null:
		return
	if _shows_text or not _text.visible or _text.get_line_count() > _text.max_lines_visible:
		_shows_text = not _shows_text
		_share_rows()
		accept_event()
