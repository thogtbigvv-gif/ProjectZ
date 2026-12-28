class_name EntityId
extends RefCounted
## IDs that stay the same between sessions. The bakers write an `entity_id` onto every
## building, door and piece of furniture; the full ID joins those of all ancestors, so
## two copies of one building never clash:
##
##   apartment_block@3.00,4.00/fridge@0.35,0.35


static func of(node: Node) -> String:
	var parts := PackedStringArray()
	while node != null:
		var part: Variant = node.get(&"entity_id")
		if part is StringName and not (part as StringName).is_empty():
			parts.insert(0, part)
		node = node.get_parent()
	return "/".join(parts)


## Local part for something placed by a blueprint, in tiles.
static func at(kind: String, tile: Vector2) -> StringName:
	return StringName("%s@%.2f,%.2f" % [kind, tile.x, tile.y])
