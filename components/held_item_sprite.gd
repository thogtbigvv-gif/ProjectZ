class_name HeldItemSprite
extends OverlaySprite
## Draws what the survivor holds.

const LOOK := "held/%s"
## Seen from there the right hand is behind the body, and so is what it holds: clothes and the
## bag come on top. Otherwise it is in front of them.
const BEHIND: Array[int] = [Facing.W, Facing.NW, Facing.N]

@export var inventory: InventoryComponent


func _ready() -> void:
	super()
	inventory.equipment_changed.connect(func(slot: ItemDefinition.Slot) -> void:
		if slot == ItemDefinition.Slot.HAND:
			_update_look())
	_update_look()


func follow() -> void:
	super()
	if visible:
		var place := 0 if body.facing in BEHIND else get_parent().get_child_count() - 1
		if get_index() != place:
			get_parent().move_child(self, place)


func _update_look() -> void:
	var stack := inventory.get_equipped(ItemDefinition.Slot.HAND)
	var weapon := stack.item.find(WeaponProperties) as WeaponProperties if stack != null else null
	set_look(LOOK % weapon.look if weapon != null else "")
