class_name ItemGridView
extends Control
## Shows an InventoryGrid. Selecting, dragging and dropping work the same with a mouse
## and a finger, because Godot turns touches into mouse events for the interface.

signal stack_selected(stack: ItemStack)
signal stack_activated(stack: ItemStack)
## Something was dropped here; `cell` is where its top left corner should go.
signal dropped(drag: ItemDrag, cell: Vector2i)

const HELD := Color(1, 1, 1, 0.07)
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


func _init() -> void:
	mouse_exited.connect(_clear_drop)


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
	selected = stack
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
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


func _get_drag_data(at: Vector2) -> Variant:
	var stack := grid.stack_at(Vector2i(at / ItemPainter.CELL)) if grid != null else null
	if stack == null:
		return null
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


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), UiStyle.WELL)
	if grid == null:
		return
	for x in grid.columns + 1:
		draw_rect(Rect2(minf(x * ItemPainter.CELL, size.x - 1), 0, 1, size.y), UiStyle.LINE)
	for y in grid.rows + 1:
		draw_rect(Rect2(0, minf(y * ItemPainter.CELL, size.y - 1), size.x, 1), UiStyle.LINE)
	for i in grid.stacks.size():
		var stack := grid.stacks[i]
		var shown := clampf((_revealing - i * REVEAL_STEP) / REVEAL_FADE, 0.0, 1.0)
		if shown <= 0.0:
			continue
		var rect := Rect2(ItemPainter.cells_to_px(stack.cell), ItemPainter.cells_to_px(stack.get_size()))
		draw_rect(rect.grow(-1), Color(HELD, HELD.a * shown))
		ItemPainter.draw_stack(self, stack, rect.position, Color(1, 1, 1, shown))
		if stack == selected:
			draw_rect(rect.grow(-0.5), UiStyle.TEXT, false, 1.0)
	if _drop_rect.has_area():
		var shown := Rect2i(Vector2i.ZERO, Vector2i(grid.columns, grid.rows)).intersection(_drop_rect)
		draw_rect(Rect2(shown.position * ItemPainter.CELL, shown.size * ItemPainter.CELL), GOOD if _drop_ok else BAD)


func _clear_drop() -> void:
	if _drop_rect.has_area():
		_drop_rect = Rect2i()
		queue_redraw()


func _on_changed() -> void:
	custom_minimum_size = Vector2(grid.columns, grid.rows) * ItemPainter.CELL if grid != null else Vector2.ZERO
	queue_redraw()
