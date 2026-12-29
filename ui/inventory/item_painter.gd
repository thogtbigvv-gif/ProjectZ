class_name ItemPainter
extends RefCounted
## Draws an item stack the same way everywhere: in grids, slots and under the cursor.

const CELL := 32
const SHADOW := Color(0.03, 0.035, 0.05, 0.95)


static func cells_to_px(cells: Vector2i) -> Vector2:
	return Vector2(cells * CELL)


## `at` is the top left corner of the item's cells.
static func draw_stack(canvas: Control, stack: ItemStack, at: Vector2, tint := Color.WHITE) -> void:
	var size := cells_to_px(stack.get_size())
	if stack.rotated:
		canvas.draw_set_transform(at + Vector2(size.x, 0), PI / 2)
		canvas.draw_texture(stack.item.icon, Vector2.ZERO, tint)
		canvas.draw_set_transform(Vector2.ZERO)
	else:
		canvas.draw_texture(stack.item.icon, at, tint)
	if stack.count > 1:
		var font := canvas.get_theme_font(&"font", &"Label")
		var text := str(stack.count)
		var text_size := UiStyle.get_text_size()
		var where := at + size - Vector2(font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, text_size).x + 2.0, 3.0)
		for shift: Vector2 in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
			canvas.draw_string(font, where + shift, text, HORIZONTAL_ALIGNMENT_LEFT, -1, text_size, SHADOW)
		canvas.draw_string(font, where, text, HORIZONTAL_ALIGNMENT_LEFT, -1, text_size, UiStyle.TEXT * tint)
	if stack.item.has_durability():
		draw_condition(canvas, stack, Rect2(at + Vector2(3, size.y - 4), Vector2(size.x - 6, 2)))


## In two lines what it is, for a mouse that rests on it.
static func describe(stack: ItemStack) -> String:
	var name := TranslationServer.translate(stack.item.name_key) + ("  x%d" % stack.count if stack.count > 1 else "")
	return "%s\n%s" % [name, ItemDetails.get_facts(stack, true)]


static func draw_condition(canvas: Control, stack: ItemStack, rect: Rect2) -> void:
	var level := Condition.of_item(stack)
	canvas.draw_rect(rect, SHADOW)
	canvas.draw_rect(Rect2(rect.position, Vector2(maxf(roundf(rect.size.x * stack.get_condition()), 1.0), rect.size.y)),
			UiStyle.BAR if level == Condition.Level.FINE else UiStyle.color_of(level))
