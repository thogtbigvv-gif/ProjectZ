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

## He wants to make something out of what he has.
signal craft_requested
## He wants to know how he is doing.
signal hero_requested

## Walking further away than this from an opened container closes it.
const CLOSE_DISTANCE_M := 2.3

## Height of the buttons in the header, and those beside an item.
const HEADER_PC := 20.0
## Larger letters, and no more room than for the other column.
const CLOTHES_APART_TOUCH := -4
const HEADER_TOUCH := 30.0
const CLOSE_TOUCH := 36.0
const ACTION_PC := Vector2(72, 22)
const ACTION_TOUCH := Vector2(76, 34)
## Between the gauges. A phone needs every pixel beside a wide chest.
const GAUGES_APART_PC := 6
const EDGE_TOUCH := 8.0
## So far below the middle, for the message above it.
const LOWER_PC := 8.0
const GAUGES_APART_TOUCH := 2
## More than this holds the ground: there is no point in counting.
const NO_LIMIT_KG := 1000.0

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
@onready var _gauges: NeedGauges = %Gauges
@onready var _load: StatBar = %Load
@onready var _load_box: BoxContainer = %LoadBox
@onready var _heavy: Label = %Heavy
@onready var _nothing: Label = %Nothing
@onready var _details: ItemDetails = %Details
@onready var _use: Button = %Use
@onready var _transfer: Button = %Transfer
@onready var _split: Button = %Split
@onready var _drop: Button = %Drop
@onready var _backdrop: DropArea = %Backdrop
@onready var _slots: Array[EquipmentSlotView] = [%Head, %Body, %Hands, %Feet, %Hand, %Back]


func _ready() -> void:
	hide()
	get_viewport().size_changed.connect(_fit)
	UiStyle.add_sounds(self)
	%Close.pressed.connect(close)
	%Sort.pressed.connect(func() -> void: player.inventory.grid.sort())
	%OtherSort.pressed.connect(func() -> void: other.sort())
	%Craft.pressed.connect(func() -> void: craft_requested.emit())
	%Self.pressed.connect(func() -> void: hero_requested.emit())
	%TakeAll.pressed.connect(_take_all)
	%StackSame.pressed.connect(_stack_same)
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
	for part: Control in [%Title, %Ornament, %OtherOrnament]:      # a phone needs the height for the bag itself
		part.visible = not enabled
	_place_load()
	for button: Control in [%Self, %Craft]:
		button.visible = other == null or not enabled
	(%Left/Clothes as Control).add_theme_constant_override(&"v_separation", CLOTHES_APART_TOUCH if enabled else 0)
	(%Header as Control).custom_minimum_size.y = HEADER_TOUCH if enabled else HEADER_PC
	(%OtherHeader as Control).custom_minimum_size.y = HEADER_TOUCH if enabled else HEADER_PC
	for button: Control in [%Self, %Craft, %Sort, %OtherSort, %Close]:
		button.custom_minimum_size.x = CLOSE_TOUCH if enabled else HEADER_PC
	_gauges.add_theme_constant_override(&"separation", GAUGES_APART_TOUCH if enabled else GAUGES_APART_PC)
	_details.set_touch(enabled)
	for panel: Control in $Safe/Panels.get_children():           # the bag beside a big chest needs every pixel
		panel.remove_theme_stylebox_override(&"panel")
		if enabled:
			var box := panel.get_theme_stylebox(&"panel").duplicate() as StyleBox
			box.content_margin_left = EDGE_TOUCH
			box.content_margin_right = EDGE_TOUCH
			panel.add_theme_stylebox_override(&"panel", box)
	for button: Button in [%TakeAll, %StackSame]:
		button.custom_minimum_size = ACTION_TOUCH if enabled else ACTION_PC
	# Every button has a place of its own and keeps it, or one would drop what one wants to put in.
	for button: Button in [_use, _transfer, _split, _drop]:
		(button.get_parent() as Control).custom_minimum_size = ACTION_TOUCH if enabled else ACTION_PC
	# With fingers it stands at the lower edge, which leaves room for a message above it.
	var panels := $Safe/Panels as Control
	panels.anchor_top = 1.0 if enabled else 0.5
	panels.anchor_bottom = panels.anchor_top
	panels.grow_vertical = Control.GROW_DIRECTION_BEGIN if enabled else Control.GROW_DIRECTION_BOTH
	panels.offset_top = 0.0 if enabled else LOWER_PC
	panels.offset_bottom = panels.offset_top
	_fit()


## With a mouse there is room for it below the bag, as for a chest. On a phone the bag may fill the
## whole height, but the head has no title.
func _place_load() -> void:
	var home := (%Header if _touch else %Bag) as Control
	if _load_box.get_parent() != home:
		_load_box.reparent(home, false)
	if _touch:
		home.move_child(_load_box, %Self.get_index())
	_load_box.vertical = _touch
	_load_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER if _touch else Control.SIZE_FILL
	_load_box.add_theme_constant_override(&"separation", 1 if _touch else 6)


func open_container(container: LootContainer) -> void:
	var is_new := not container.is_opened()
	open(container.get_grid(), container.type.name_key)
	if is_new:
		_other_view.reveal()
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
	for button: Control in [%Self, %Craft]:
		button.visible = other == null or not _touch      # beside a chest a phone has no room for it
	_select(null, null)
	_gauges.reset(player)
	if not visible:
		show()
		UiStyle.rise(self, _safe)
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
		_gauges.show_state(player)
		_details.show_state(player)
		_insulation.modulate = UiStyle.COLD if player.body_temperature.deficit > 0.0 else Color.WHITE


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
			_refuse(refusal)
		player.item_use.start(_selected, _selected_grid)


func _put_on(stack: ItemStack, from: InventoryGrid) -> void:
	if player.inventory.equip(stack, from):
		_sound(&"equip")
		_select(stack, null)
	else:
		_refuse("NOTICE_NO_ROOM")


func _take_off(slot: ItemDefinition.Slot) -> void:
	var stack := player.inventory.get_equipped(slot)
	if player.inventory.unequip(slot):
		_sound(&"equip")
		_select(stack, player.inventory.grid)
	else:
		_refuse("NOTICE_NO_ROOM")


func _transfer_selected() -> void:
	if _selected == null or other == null:
		return
	var stack := _selected
	var from := _selected_grid
	var to := player.inventory.grid if from == other else other
	var moved := player.inventory.unequip(stack.item.slot, other) if from == null else from.transfer(stack, to)
	if not moved:
		_refuse("NOTICE_TOO_HEAVY" if _is_too_heavy(stack, to) else "NOTICE_NO_ROOM")
		return
	_sound(&"pickup")
	if from != null and stack in from.stacks:           # only a part of it found room
		_refuse("NOTICE_NOT_EVERYTHING")
		_select(stack, from)
	else:
		_select(null, null)


func _take_all() -> void:
	if other == null or other.is_empty():
		return
	_sound(&"pickup")
	if not other.transfer_all(player.inventory.grid):
		_refuse("NOTICE_NOT_EVERYTHING")


func _stack_same() -> void:
	if other == null:
		return
	_sound(&"pickup")
	if not player.inventory.grid.transfer_known(other):
		_refuse("NOTICE_NOT_EVERYTHING")


func _split_selected() -> void:
	if _selected != null and _selected_grid != null and not _selected_grid.split(_selected):
		_refuse("NOTICE_NO_ROOM")


func _on_dropped(drag: ItemDrag, cell: Vector2i, onto_own: bool) -> void:
	var target := player.inventory.grid if onto_own else other
	if drag.stack not in (drag.grid.stacks if drag.grid != null else player.inventory.equipment.values()):
		return                               # used up, or broken, while it was in the air
	var is_where_it_was := drag.grid == target and drag.stack.cell == cell and drag.stack.rotated == drag.rotated
	if drag.grid == null and player.inventory.unequip(drag.stack.item.slot, target, cell, drag.rotated):
		_sound(&"equip")
	elif not is_where_it_was and drag.grid != null and drag.grid.move(drag.stack, target, cell, drag.rotated):
		_sound(&"pickup")
	elif not is_where_it_was:
		_refuse("NOTICE_TOO_HEAVY" if drag.grid != target and _is_too_heavy(drag.stack, target) else "NOTICE_NO_ROOM")
		_select(drag.stack, drag.grid)
		return
	if drag.grid != null and drag.grid != target and drag.stack in drag.grid.stacks:
		_refuse("NOTICE_NOT_EVERYTHING")
	_select(drag.stack if drag.stack in target.stacks else null, target)


func _refuse(why: String) -> void:
	Sounds.play_interface(&"ui_refuse")
	notice.emit(tr(why))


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
	_show_load()
	_protection.text = "%d%%" % roundi(inventory.get_protection() * 100.0)
	_insulation.text = "+%d°" % roundi(inventory.get_insulation())
	_nothing.visible = other != null and other.is_empty()
	(%TakeAll as Button).disabled = _nothing.visible
	(%OtherSort as Button).disabled = _nothing.visible
	(%OtherSort.get_node(^"Mark") as Mark).color = UiStyle.FAINT if _nothing.visible else UiStyle.TEXT
	if other != null:
		(%StackSame as Button).disabled = inventory.grid.get_known_to(other).is_empty()
		(%OtherWeight as Label).text = "%.1f kg" % other.get_weight() if other.capacity_kg >= NO_LIMIT_KG else "%.1f / %d kg" % [other.get_weight(), roundi(other.capacity_kg)]
	_show_details()


## What the bag weighs, from where on that slows down, and what taking the selected thing adds.
func _show_load() -> void:
	var grid := player.inventory.grid
	var is_heavy := player.inventory.get_load_ratio() > player.config.light_load
	_weight.text = "%.1f / %d kg" % [grid.get_weight(), roundi(grid.capacity_kg)]
	_weight.modulate = UiStyle.WARN if is_heavy else UiStyle.DIM
	_heavy.visible = is_heavy and not _touch
	_load.level = Condition.Level.WARN if is_heavy else Condition.Level.FINE
	_load.mark = player.config.light_load
	_load.reset(player.inventory.get_load_ratio())
	var is_offered := _selected != null and other != null and _selected_grid == other
	_load.preview = minf((grid.get_weight() + _selected.get_weight()) / grid.capacity_kg, 1.0) if is_offered else -1.0


## With nothing selected: how the survivor is doing, and what is left of food and daylight.
func _show_details() -> void:
	var stack := _selected
	var is_loose := stack != null and _selected_grid != null and stack.item.slot != ItemDefinition.Slot.NONE
	_details.show_stack(stack, _selected_grid, player.inventory.get_equipped(stack.item.slot) if is_loose else null)
	_details.show_state(player)
	_gauges.preview(player, stack.item.find(ConsumableProperties) as ConsumableProperties if stack != null and _selected_grid != null else null)
	(%Actions as Control).visible = stack != null
	_use.visible = stack != null and (stack.item.slot != ItemDefinition.Slot.NONE or stack.item.find(UsableProperties) != null)
	_transfer.visible = stack != null and other != null
	_drop.visible = stack != null
	_split.visible = stack != null and stack.count > 1 and _selected_grid != null
	if stack == null:
		return
	_use.disabled = player.item_use.is_busy()
	_use.text = tr(_use_key(stack))
	# One of them is what a double click does, and looks like it.
	_use.theme_type_variation = &"SmallMain" if other == null else &"SmallButton"
	_transfer.theme_type_variation = &"SmallMain"
	_transfer.text = tr("ACTION_TAKE" if _selected_grid == other else "ACTION_STORE")


func _use_key(stack: ItemStack) -> String:
	if _selected_grid == null:
		return "ACTION_TAKE_OFF"
	if stack.item.slot != ItemDefinition.Slot.NONE:
		return "ACTION_WIELD" if stack.item.slot == ItemDefinition.Slot.HAND else "ACTION_EQUIP"
	var usable := stack.item.find(UsableProperties) as UsableProperties
	return usable.action_key if usable != null else "ACTION_USE"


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
	# As wide as it can get, so that nothing has to make room when the bag fills.
	_weight.custom_minimum_size.x = _weight.get_theme_font(&"font").get_string_size("88.8 / 88 kg", HORIZONTAL_ALIGNMENT_LEFT, -1, UiStyle.get_text_size()).x
	# Beside something wide there is no room for what is worn. It can still be put on.
	var optional: Array[Control] = [%Left, _gauges]
	for part in optional:
		part.show()
	for part in optional:
		part.visible = ($Safe/Panels as Control).get_combined_minimum_size().x <= _safe.size.x
		if part.visible:
			break
