class_name WornItemSprite
extends OverlaySprite
## Draws what the survivor wears in one slot: over his own clothes, which are part of the body.

const LOOK := "worn/%s"

@export var inventory: InventoryComponent
@export var slot := ItemDefinition.Slot.BACK


func _ready() -> void:
	super()
	inventory.equipment_changed.connect(func(changed: ItemDefinition.Slot) -> void:
		if changed == slot:
			_update_look())
	_update_look()


func _update_look() -> void:
	var stack := inventory.get_equipped(slot)
	var worn := stack.item.find(WearableProperties) as WearableProperties if stack != null else null
	set_look(LOOK % worn.look if worn != null and not worn.look.is_empty() else "")
