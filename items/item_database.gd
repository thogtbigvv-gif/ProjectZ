class_name ItemDatabase
extends RefCounted
## All items by ID. Reads every resource in data/items/ on first use, so adding a file
## there is all it takes to register an item.

const FOLDER := "res://data/items/"
## Old ID -> new ID, so saves made before a rename still load.
const RENAMED: Dictionary[StringName, StringName] = {}

static var _items: Dictionary[StringName, ItemDefinition] = {}


## Null for an unknown ID.
static func get_item(id: StringName) -> ItemDefinition:
	return get_all().get(RENAMED.get(id, id))


static func get_all() -> Dictionary[StringName, ItemDefinition]:
	if _items.is_empty():
		for file in ResourceLoader.list_directory(FOLDER):
			var item := load(FOLDER + file) as ItemDefinition
			if item == null:
				push_error("Not an item: " + file)
			elif _items.has(item.id):
				push_error("Two items share the ID " + item.id)
			else:
				_items[item.id] = item
	return _items


## Shortcut for `ItemStack.create(get_item(id), ...)`.
static func make(id: StringName, count := 1, condition := 1.0) -> ItemStack:
	var item := get_item(id)
	return ItemStack.create(item, count, condition) if item != null else null
