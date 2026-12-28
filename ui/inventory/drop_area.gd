class_name DropArea
extends ColorRect
## Everything beside the panels: items dropped here fall to the ground.

signal dropped(drag: ItemDrag)


func _can_drop_data(_at: Vector2, data: Variant) -> bool:
	return data is ItemDrag


func _drop_data(_at: Vector2, data: Variant) -> void:
	dropped.emit(data as ItemDrag)
