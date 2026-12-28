class_name InventoryScreen
extends CanvasLayer
## Backpack, worn equipment and, while looting, the opened container. The world keeps
## running behind it. Changes go through InventoryGrid and InventoryComponent; this
## class only decides which of their operations a click or a drop means.

signal visibility_toggled(is_open: bool)
## A short text for the player, e.g. why something did not work.
signal notice(text: String)
## The player wants to put `stack` on the ground. It lies in `grid`, or is worn if that is null.
signal drop_requested(stack: ItemStack, grid: InventoryGrid)

## Walking further away than this from an opened container closes it.
const CLOSE_DISTANCE_M := 2.3

## By ItemDefinition.Rarity.
const RARITY_COLORS: Array[Color] = [Color.WHITE, Color.WHITE, Color("8fb7d6"), Color("e0b64f")]

## Font sizes for mouse and finger. Phone pixels are much smaller.
const TEXT_PC := 8
const TEXT_TOUCH := 16

var player: Player
## The other side, or null when only looking into the backpack.
var other: InventoryGrid

var _touch := false
var _container: LootContainer
## Tells "opened without a container" from "the container is gone": both look like null.
var _has_container := false
var _selected: ItemStack
var _selected_grid: InventoryGrid    ## Null if the selected stack is worn.

@onready var _safe: Control = $Safe
@onready var _own_view: ItemGridView = %OwnGrid
@onready var _other_view: ItemGridView = %OtherGrid
@onready var _other_panel: Control = %Other
@onready var _other_title: Label = %OtherTitle
@onready var _weight: Label = %Weight
@onready var _protection: Label = %Protection
@onready var _insulation: Label = %Insulation
@onready var _item_name: Label = %ItemName
@onready var _item_facts: Label = %ItemFacts
@onready var _item_text: Label = %ItemText
@onready var _progress: StatBar = %Progress
@onready var _use: Button = %Use
@onready var _transfer: Button = %Transfer
@onready var _split: Button = %Split
@onready var _drop: Button = %Drop
@onready var _backdrop: DropArea = %Backdrop
@onready var _slots: Array[EquipmentSlotView] = [%Head, %Body, %Hand, %Back]


func _ready() -> void:
	hide()
	get_viewport().size_changed.connect(_fit)
	%Close.pressed.connect(close)
	%Sort.pressed.connect(func() -> void: player.inventory.grid.sort())
	%TakeAll.pressed.connect(_take_all)
	_use.pressed.connect(_use_selected)
	_transfer.pressed.connect(_transfer_selected)
	_split.pressed.connect(_split_selected)
	_drop.pressed.connect(func() -> void: drop_requested.emit(_selected, _selected_grid))
	_backdrop.dropped.connect(func(drag: ItemDrag) -> void: drop_requested.emit(drag.stack, drag.grid))
	for view: ItemGridView in [_own_view, _other_view]:
		view.stack_selected.connect(func(stack: ItemStack) -> void: _select(stack, view.grid))
		view.stack_activated.connect(_activate)
		view.dropped.connect(_on_dropped.bind(view.name == &"OwnGrid"))
	for slot_view in _slots:
		slot_view.slot_selected.connect(func(slot: ItemDefinition.Slot) -> void: _select(player.inventory.get_equipped(slot), null))
		slot_view.slot_activated.connect(func(slot: ItemDefinition.Slot) -> void: _take_off(slot))
		slot_view.dropped.connect(func(drag: ItemDrag) -> void: _put_on(drag.stack, drag.grid))


func bind(new_player: Player) -> void:
	close()
	player = new_player
	_own_view.show_grid(player.inventory.grid)
	for slot_view in _slots:
		slot_view.inventory = player.inventory
	player.inventory.grid.changed.connect(_refresh)
	player.inventory.equipment_changed.connect(func(_slot: ItemDefinition.Slot) -> void: _refresh())
	player.health.damaged.connect(_on_player_damaged)
	player.item_use.ended.connect(func(_completed: bool) -> void: _refresh())
	player.item_use.started.connect(func(_stack: ItemStack) -> void: _refresh())
	_refresh()


func set_touch(enabled: bool) -> void:
	_touch = enabled
	ItemPainter.text_size = TEXT_TOUCH if enabled else TEXT_PC
	for node: Control in find_children("*", "Label", true, false) + find_children("*", "Button", true, false):
		node.add_theme_font_size_override(&"font_size", TEXT_TOUCH if enabled else TEXT_PC)
	_fit()


func open_container(container: LootContainer) -> void:
	open(container.get_grid(), container.type.name_key)
	_container = container
	_has_container = true


## Shows the backpack and, if given, `container` beside it.
func open(container: InventoryGrid = null, title_key := "") -> void:
	_container = null
	_has_container = false
	if other != null and other.changed.is_connected(_refresh):
		other.changed.disconnect(_refresh)
	other = container
	if other != null:
		other.changed.connect(_refresh)
		_other_title.text = tr(title_key)
	_other_view.show_grid(other)
	_other_panel.visible = other != null
	_select(null, null)
	if not visible:
		show()
		visibility_toggled.emit(true)
	_fit()


func close() -> void:
	if not visible:
		return
	hide()
	_container = null
	_has_container = false
	get_viewport().gui_cancel_drag()
	if other != null:
		other.changed.disconnect(_refresh)
		other = null
	_other_view.show_grid(null)
	_selected = null
	visibility_toggled.emit(false)


func _process(_delta: float) -> void:
	if visible and player != null:
		if _has_container and not is_instance_valid(_container):
			open()                      # a pile that has been picked up completely
		elif _has_container and Iso.distance(_container.global_position, player.global_position) > CLOSE_DISTANCE_M:
			close()
		_progress.visible = player.item_use.is_busy()
		_progress.reset(player.item_use.progress)


func _unhandled_input(event: InputEvent) -> void:
	if player == null or not player.is_alive() or get_tree().paused:
		return
	if event.is_action_pressed(&"inventory") and not event.is_echo():
		if visible:
			close()
		else:
			open()
		get_viewport().set_input_as_handled()
	elif visible and (event.is_action_pressed(&"pause") or event.is_action_pressed(&"interact")) and not event.is_echo():
		close()
		get_viewport().set_input_as_handled()


func _input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if visible and key != null and key.pressed and key.physical_keycode == KEY_R and get_viewport().gui_is_dragging():
		var drag := get_viewport().gui_get_drag_data() as ItemDrag
		if drag != null:
			drag.turn()
			get_viewport().set_input_as_handled()


# --- actions --------------------------------------------------------------------------------

func _select(stack: ItemStack, grid: InventoryGrid) -> void:
	_selected = stack
	_selected_grid = grid
	_refresh()


## Double click, right click or Shift+click: the most likely wish.
func _activate(stack: ItemStack) -> void:
	_select(stack, _selected_grid)
	if other != null:
		_transfer_selected()
	else:
		_use_selected()


func _use_selected() -> void:
	if _selected == null:
		return
	if _selected_grid == null:
		_take_off(_selected.item.slot)
	elif _selected.item.slot != ItemDefinition.Slot.NONE:
		_put_on(_selected, _selected_grid)
	else:
		var refusal := player.item_use.refusal(_selected)
		if not refusal.is_empty():
			notice.emit(tr(refusal))
		player.item_use.start(_selected, _selected_grid)


func _put_on(stack: ItemStack, from: InventoryGrid) -> void:
	if player.inventory.equip(stack, from):
		_sound(&"equip")
		_select(stack, null)
	else:
		notice.emit(tr("NOTICE_NO_ROOM"))


func _take_off(slot: ItemDefinition.Slot) -> void:
	var stack := player.inventory.get_equipped(slot)
	if player.inventory.unequip(slot):
		_sound(&"equip")
		_select(stack, player.inventory.grid)
	else:
		notice.emit(tr("NOTICE_NO_ROOM"))


func _transfer_selected() -> void:
	if _selected == null or other == null:
		return
	var own := player.inventory.grid
	var moved := false
	if _selected_grid == null:
		moved = player.inventory.unequip(_selected.item.slot, other)
	else:
		moved = _selected_grid.transfer(_selected, own if _selected_grid == other else other)
	if moved:
		_sound(&"pickup")
		_select(null, null)
	else:
		notice.emit(tr("NOTICE_TOO_HEAVY" if _is_too_heavy(_selected, own if _selected_grid == other else other) else "NOTICE_NO_ROOM"))


func _take_all() -> void:
	if other == null:
		return
	_sound(&"pickup")
	if not other.transfer_all(player.inventory.grid):
		notice.emit(tr("NOTICE_NOT_EVERYTHING"))


func _split_selected() -> void:
	if _selected != null and _selected_grid != null and not _selected_grid.split(_selected):
		notice.emit(tr("NOTICE_NO_ROOM"))


func _on_dropped(drag: ItemDrag, cell: Vector2i, onto_own: bool) -> void:
	var target := player.inventory.grid if onto_own else other
	if drag.grid == null:
		if not player.inventory.unequip(drag.stack.item.slot, target, cell, drag.rotated):
			notice.emit(tr("NOTICE_NO_ROOM"))
	else:
		drag.grid.move(drag.stack, target, cell, drag.rotated)
	_sound(&"pickup")
	_select(drag.stack if drag.stack in target.stacks else null, target)


## Handling things is a real, if quiet, noise at the player's place.
func _sound(id: StringName) -> void:
	Sounds.play(id, player.global_position, player)


func _is_too_heavy(stack: ItemStack, target: InventoryGrid) -> bool:
	return target.units_that_fit_by_weight(stack.item) < 1


## Being hit hides the screen: on a phone it covers the controls needed to get away.
func _on_player_damaged(_amount: float, source: Node2D) -> void:
	if source != null:
		close()


# --- display ----------------------------------------------------------------------------------

func _refresh() -> void:
	if player == null:
		return
	var inventory := player.inventory
	if _selected != null:
		var still_there := _selected in _selected_grid.stacks if _selected_grid != null else _selected in inventory.equipment.values()
		if not still_there:
			_selected = null
	_own_view.select(_selected)
	_other_view.select(_selected)
	for slot_view in _slots:
		slot_view.is_selected = _selected != null and slot_view.get_worn() == _selected
		slot_view.queue_redraw()
	_weight.text = "%.1f / %d kg" % [inventory.grid.get_weight(), roundi(inventory.grid.capacity_kg)]
	_weight.modulate = Color.WHITE if inventory.get_load_ratio() <= player.config.light_load else Color("d6a072")
	_protection.text = "%d%%" % roundi(inventory.get_protection() * 100.0)
	_insulation.text = "+%d°" % roundi(inventory.get_insulation())
	_show_details()


func _show_details() -> void:
	var stack := _selected
	_item_name.text = tr(stack.item.name_key) if stack != null else tr("HINT_SELECT_ITEM")
	_item_name.modulate = RARITY_COLORS[stack.item.rarity] if stack != null else Color.WHITE
	_item_facts.text = _facts(stack) if stack != null else ""
	_item_text.text = tr(stack.item.description_key if stack != null else "HINT_ITEMS_TOUCH" if _touch else "HINT_ITEMS_KEYS")
	_use.visible = stack != null
	_transfer.visible = stack != null and other != null
	_drop.visible = stack != null
	_split.visible = stack != null and stack.count > 1 and _selected_grid != null
	if stack == null:
		return
	_use.disabled = player.item_use.is_busy()
	_use.text = tr(_use_key(stack))
	_transfer.text = tr("ACTION_TAKE" if _selected_grid == other else "ACTION_STORE")


func _use_key(stack: ItemStack) -> String:
	if _selected_grid == null:
		return "ACTION_TAKE_OFF"
	if stack.item.slot != ItemDefinition.Slot.NONE:
		return "ACTION_WIELD" if stack.item.slot == ItemDefinition.Slot.HAND else "ACTION_EQUIP"
	var usable := stack.item.find(UsableProperties) as UsableProperties
	return usable.action_key if usable != null else "ACTION_USE"


func _facts(stack: ItemStack) -> String:
	var parts := PackedStringArray([tr("CATEGORY_" + ItemDefinition.Category.find_key(stack.item.category)), "%.2f kg" % stack.get_weight()])
	if stack.item.rarity >= ItemDefinition.Rarity.RARE:
		parts.append(tr("RARITY_" + ItemDefinition.Rarity.find_key(stack.item.rarity)))
	if stack.item.has_durability():
		parts.append("%s %d%%" % [tr("STAT_CONDITION"), ceili(stack.get_condition() * 100.0)])
	for block in stack.item.properties:
		parts.append_array(block.describe())
	return "   ".join(parts)


func _fit() -> void:
	if not is_node_ready():
		return
	# With a mouse the screen can be smaller, so that more of the street stays visible.
	# Whole device pixels per art pixel, or the icons would turn uneven.
	var pixels := maxf(roundf(get_viewport().get_stretch_transform().get_scale().x), 1.0)
	var factor := 1.0 if _touch or pixels < 3.0 else roundf(pixels * 0.67) / pixels
	scale = Vector2.ONE * factor
	ScreenArea.apply(_safe, factor)
	_backdrop.size = get_viewport().get_visible_rect().size / factor
