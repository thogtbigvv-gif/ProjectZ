class_name ItemGridView
extends Control
## Shows an InventoryGrid. Selecting, dragging and dropping work the same with a mouse
## and a finger, because Godot turns touches into mouse events for the interface.

signal stack_selected(stack: ItemStack)
signal stack_activated(stack: ItemStack)
## Something was dropped here; `cell` is where its top left corner should go.
signal dropped(drag: ItemDrag, cell: Vector2i)

## How strongly the kind of a thing shows behind it, and what a mouse or being chosen adds.
const TINT := 0.2
const HOVER := Color(1, 1, 1, 0.05)
const CHOSEN := Color(1, 1, 1, 0.1)
## What is in the hand has only left its shadow here.
const TAKEN := 0.3
## Seconds in which the frame closes around what has just been chosen, and from how far.
const FRAME_SECONDS := 0.12
const FRAME_FROM := 3.0
const GOOD := Color(UiStyle.TEXT, 0.25)
const BAD := Color(UiStyle.DANGER, 0.45)
## Seconds between two things that come to light, and until each is fully there.
const REVEAL_STEP := 0.07
const REVEAL_FADE := 0.18

var grid: InventoryGrid
var selected: ItemStack

var _drop_rect := Rect2i()
var _drop_ok := false
## Seconds since somebody looked in for the first time, or INF.
var _revealing := INF
var _hovered: ItemStack
var _dragged: ItemStack
var _frame_left := 0.0


func _init() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST        # things are drawn in pixels like the world
	mouse_exited.connect(func() -> void:
		_clear_drop()
		_hover(null))


func show_grid(new_grid: InventoryGrid) -> void:
	if grid != null and grid.changed.is_connected(_on_changed):
		grid.changed.disconnect(_on_changed)
	grid = new_grid
	if grid != null:
		grid.changed.connect(_on_changed)
	_on_changed()


## One thing after the other comes to light. Only for the eye: all of it can be taken at once.
func reveal() -> void:
	_revealing = 0.0


func _process(delta: float) -> void:
	if _frame_left > 0.0:
		_frame_left -= delta
		queue_redraw()
	if _revealing == INF:
		return
	_revealing += delta
	if grid == null or _revealing > grid.stacks.size() * REVEAL_STEP + REVEAL_FADE:
		_revealing = INF
	queue_redraw()


## Centre of a cell in local coordinates.
func get_cell_centre(cell: Vector2i) -> Vector2:
	return (Vector2(cell) + Vector2(0.5, 0.5)) * ItemPainter.CELL


func select(stack: ItemStack) -> void:
	if stack != selected and stack != null:
		_frame_left = FRAME_SECONDS
	selected = stack
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and not UiStyle.is_touch and grid != null:
		_hover(grid.stack_at(Vector2i((event as InputEventMouseMotion).position / ItemPainter.CELL)))
	var click := event as InputEventMouseButton
	if click == null or not click.pressed or grid == null:
		return
	if click.button_index not in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
		return
	accept_event()
	var stack := grid.stack_at(Vector2i(click.position / ItemPainter.CELL))
	stack_selected.emit(stack)
	if stack != null and (click.double_click or click.button_index == MOUSE_BUTTON_RIGHT or click.shift_pressed):
		stack_activated.emit(stack)


## What a thing is, without a click. A finger has to touch it anyway.
func _get_tooltip(at: Vector2) -> String:
	var stack := grid.stack_at(Vector2i(at / ItemPainter.CELL)) if grid != null and not UiStyle.is_touch else null
	return ItemPainter.describe(stack) if stack != null and stack != selected else ""


func _get_drag_data(at: Vector2) -> Variant:
	var stack := grid.stack_at(Vector2i(at / ItemPainter.CELL)) if grid != null else null
	if stack == null:
		return null
	_dragged = stack
	queue_redraw()
	return ItemDrag.begin(self, stack, grid, at - ItemPainter.cells_to_px(stack.cell))


## Shows whether it fits. Letting go is allowed either way: whoever listens to `dropped` says
## why not.
func _can_drop_data(at: Vector2, data: Variant) -> bool:
	var drag := data as ItemDrag
	if drag == null or grid == null:
		return false
	var cell := drag.get_cell(at)
	_drop_ok = false
	for turned: bool in [drag.rotated, not drag.rotated]:
		var size := drag.stack.item.grid_size
		_drop_rect = Rect2i(cell, Vector2i(size.y, size.x) if turned else size)
		if grid.units_accepted(drag.stack, cell, turned) > 0:
			_drop_ok = true
			break
	if not _drop_ok:
		var size := drag.stack.item.grid_size
		_drop_rect = Rect2i(cell, Vector2i(size.y, size.x) if drag.rotated else size)
	queue_redraw()
	return true


func _drop_data(at: Vector2, data: Variant) -> void:
	_clear_drop()
	dropped.emit(data as ItemDrag, (data as ItemDrag).get_cell(at))


func _notification(what: int) -> void:
	if what == NOTIFICATION_DRAG_END:
		_clear_drop()
		_dragged = null
		queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), UiStyle.WELL)
	if grid == null:
		return
	for x in range(1, grid.columns):
		draw_rect(Rect2(x * ItemPainter.CELL, 0, 0.5, size.y), UiStyle.LINE)
	for y in range(1, grid.rows):
		draw_rect(Rect2(0, y * ItemPainter.CELL, size.x, 0.5), UiStyle.LINE)
	ItemPainter.draw_frame(self, Rect2(Vector2.ZERO, size), UiStyle.LINE)
	var chosen := Rect2()
	for i in grid.stacks.size():
		var stack := grid.stacks[i]
		var shown := clampf((_revealing - i * REVEAL_STEP) / REVEAL_FADE, 0.0, 1.0)
		if shown <= 0.0:
			continue
		var rect := Rect2(ItemPainter.cells_to_px(stack.cell), ItemPainter.cells_to_px(stack.get_size()))
		if stack == _dragged:
			shown *= TAKEN
		var inside := rect.grow(-1.0)
		ItemPainter.draw_plate(self, inside, Color(UiStyle.get_category_color(stack.item.category), TINT * shown))
		if stack == selected:
			ItemPainter.draw_plate(self, inside, CHOSEN)
		elif stack == _hovered:
			ItemPainter.draw_plate(self, inside, HOVER)
		ItemPainter.draw_stack(self, stack, rect.position, Color(1, 1, 1, shown))
		if stack == selected:
			chosen = rect
	if chosen.has_area():                    # last, or the neighbours would lie over it
		ItemPainter.draw_frame(self, chosen.grow(FRAME_FROM * maxf(_frame_left, 0.0) / FRAME_SECONDS - 0.5), UiStyle.TEXT)
	if _drop_rect.has_area():
		var shown := Rect2i(Vector2i.ZERO, Vector2i(grid.columns, grid.rows)).intersection(_drop_rect)
		ItemPainter.draw_plate(self, Rect2(shown.position * ItemPainter.CELL, shown.size * ItemPainter.CELL).grow(-1.0), GOOD if _drop_ok else BAD)


func _hover(stack: ItemStack) -> void:
	if stack != _hovered:
		_hovered = stack
		queue_redraw()


func _clear_drop() -> void:
	if _drop_rect.has_area():
		_drop_rect = Rect2i()
		queue_redraw()


func _on_changed() -> void:
	custom_minimum_size = Vector2(grid.columns, grid.rows) * ItemPainter.CELL if grid != null else Vector2.ZERO
	queue_redraw()
