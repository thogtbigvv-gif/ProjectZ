class_name ItemDefinition
extends Resource
## One kind of item. A new item is a new .tres file in data/items/, not new code.
##
## What an item can do is a list of property blocks (weapon, food, clothing ...).
## An item may have several: a frying pan could be both a weapon and a cooking tool.

enum Category { FOOD, DRINK, MEDICAL, WEAPON, TOOL, CLOTHING, BAG, MATERIAL, TOY }
enum Slot { NONE, HAND, BACK, HEAD, BODY, HANDS, FEET }
## How often it turns up, compared to other things that belong in the same place.
enum Rarity { COMMON, UNCOMMON, RARE, EXCEPTIONAL }

## Written into save files, so it must never change once released. If it has to, add
## the old name to ItemDatabase.RENAMED.
@export var id: StringName
@export var name_key := ""
@export var description_key := ""
## Where one has the best chance to find it, for somebody who needs it. May be empty.
@export var where_key := ""
@export var category := Category.FOOD
@export var rarity := Rarity.COMMON
@export var icon: Texture2D
@export var weight_kg := 0.1
@export_range(1, 99) var max_stack := 1
## Space it takes in a grid, in cells.
@export var grid_size := Vector2i.ONE
## 0 means it does not wear out.
@export var max_durability := 0
@export var slot := Slot.NONE
@export var properties: Array[ItemProperties] = []

@export_group("Craft")
## What it takes to mend it when it is worn. Item ID -> number. Empty: it cannot be mended.
@export var mended_with: Dictionary[StringName, int] = {}
## One of Tools.KINDS, or empty.
@export var mending_tool: StringName
## What is left of it when it is taken apart. Item ID -> number. Empty: it cannot be.
@export var parts: Dictionary[StringName, int] = {}
@export var parts_tool: StringName


## For a row in a list: what takes several cells in the bag has a smaller picture there.
func get_small_icon() -> Texture2D:
	if icon == null or grid_size == Vector2i.ONE:
		return icon
	var path := "%s/small/%s" % [icon.resource_path.get_base_dir(), icon.resource_path.get_file()]
	return load(path) as Texture2D if ResourceLoader.exists(path) else icon


## The property block of the given type, or null.
##   var weapon := item.find(WeaponProperties) as WeaponProperties
func find(type: Script) -> ItemProperties:
	for block in properties:
		if is_instance_of(block, type):
			return block
	return null


func has_durability() -> bool:
	return max_durability > 0


## Problems that would break the game, empty if the definition is sound.
func validate() -> PackedStringArray:
	var problems := PackedStringArray()
	if id.is_empty():
		problems.append("no id")
	if name_key.is_empty() or description_key.is_empty():
		problems.append("no name or description")
	if icon == null:
		problems.append("no icon")
	if weight_kg <= 0.0:
		problems.append("weight must be positive")
	if grid_size.x < 1 or grid_size.y < 1:
		problems.append("grid size must be at least 1x1")
	if has_durability() and max_stack > 1:
		problems.append("items that wear out cannot stack")
	if slot == Slot.HAND and find(WeaponProperties) == null:
		problems.append("goes in the hand but is no weapon")
	for block in properties:
		if block == null:
			problems.append("empty property block")
	return problems
