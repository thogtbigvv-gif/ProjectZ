class_name ItemDrag
extends RefCounted
## What is being dragged and where it came from.

var stack: ItemStack
## Null if the stack was worn.
var grid: InventoryGrid
var rotated := false
## Where inside the item it was grabbed, in UI pixels.
var grab := Vector2.ZERO
var preview: Control


static func begin(from: Control, dragged: ItemStack, source: InventoryGrid, grab_point: Vector2) -> ItemDrag:
	var drag := ItemDrag.new()
	drag.stack = dragged
	drag.grid = source
	drag.rotated = dragged.rotated
	drag.grab = grab_point
	drag.preview = Control.new()
	drag.preview.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	drag.preview.draw.connect(drag._draw_preview)
	from.set_drag_preview(drag.preview)
	return drag


func turn() -> void:
	if stack.item.grid_size.x == stack.item.grid_size.y:
		return
	rotated = not rotated
	grab = Vector2(grab.y, grab.x)
	preview.queue_redraw()


## Cell under the top left corner of the dragged item.
func get_cell(pointer: Vector2) -> Vector2i:
	return Vector2i(((pointer - grab) / ItemPainter.CELL).round())


func _draw_preview() -> void:
	var was := stack.rotated
	stack.rotated = rotated
	ItemPainter.draw_stack(preview, stack, -grab, Color(1, 1, 1, 0.8))
	stack.rotated = was
