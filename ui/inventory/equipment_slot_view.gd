class_name EquipmentSlotView
extends Control
## One place for worn equipment.

signal slot_selected(slot: ItemDefinition.Slot)
signal slot_activated(slot: ItemDefinition.Slot)
signal dropped(drag: ItemDrag)

@export var slot := ItemDefinition.Slot.HAND
@export var cells := Vector2i(2, 3)
@export var label_key := ""

var inventory: InventoryComponent
var is_selected := false

var _hover := false
var _dragged: ItemStack


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST        # things are drawn in pixels like the world
	custom_minimum_size = ItemPainter.cells_to_px(cells)
	mouse_exited.connect(_set_hover.bind(false))


func get_worn() -> ItemStack:
	return inventory.get_equipped(slot) if inventory != null else null


func _gui_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click == null or not click.pressed or click.button_index not in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
		return
	accept_event()
	slot_selected.emit(slot)
	if get_worn() != null and (click.double_click or click.button_index == MOUSE_BUTTON_RIGHT or click.shift_pressed):
		slot_activated.emit(slot)


func _get_tooltip(_at: Vector2) -> String:
	return ItemPainter.describe(get_worn()) if get_worn() != null and not is_selected and not UiStyle.is_touch else ""


func _get_drag_data(at: Vector2) -> Variant:
	var stack := get_worn()
	if stack == null:
		return null
	_dragged = stack
	queue_redraw()
	var size_px := ItemPainter.cells_to_px(stack.item.grid_size)
	return ItemDrag.begin(self, stack, null, (at - _place(stack)).clamp(Vector2.ZERO, size_px))


func _can_drop_data(_at: Vector2, data: Variant) -> bool:
	var fits := data is ItemDrag and (data as ItemDrag).stack.item.slot == slot and (data as ItemDrag).grid != null
	_set_hover(fits)
	return fits


func _drop_data(_at: Vector2, data: Variant) -> void:
	_set_hover(false)
	dropped.emit(data as ItemDrag)


func _notification(what: int) -> void:
	if what == NOTIFICATION_DRAG_END:
		_set_hover(false)
		_dragged = null
		queue_redraw()


func _draw() -> void:
	var place := Rect2(Vector2.ZERO, size).grow(-1.0)
	ItemPainter.draw_plate(self, place, UiStyle.WELL)
	if is_selected:
		ItemPainter.draw_plate(self, place, ItemGridView.CHOSEN)
	ItemPainter.draw_frame(self, place, UiStyle.TEXT if is_selected else UiStyle.LINE)
	if _hover:
		ItemPainter.draw_plate(self, place, ItemGridView.GOOD)
	var stack := get_worn()
	if stack != null:
		var was := stack.rotated
		stack.rotated = false           # worn things are always shown upright
		ItemPainter.draw_stack(self, stack, _place(stack), Color(1, 1, 1, ItemGridView.TAKEN if stack == _dragged else 1.0))
		stack.rotated = was
		return
	var font := get_theme_font(&"font", &"Label")
	var font_size := UiStyle.get_text_size()
	if font.get_string_size(tr(label_key), HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x > size.x:
		font_size = get_theme_default_font_size()          # the small slots on a phone
	draw_string(font, Vector2(0, roundf(size.y * 0.5) + 3), tr(label_key), HORIZONTAL_ALIGNMENT_CENTER, size.x, font_size, UiStyle.FAINT)


func _place(stack: ItemStack) -> Vector2:
	return ((size - ItemPainter.cells_to_px(stack.item.grid_size)) * 0.5).round()


func _set_hover(value: bool) -> void:
	if value != _hover:
		_hover = value
		queue_redraw()
