extends TestSuite
## The item database: every definition is sound and its ID never changes.


func test_every_item_is_valid() -> void:
	var items := ItemDatabase.get_all()
	check(items.size() >= 30, "found %d items" % items.size())
	for id in items:
		var item := items[id]
		check(item.validate().is_empty(), "%s: %s" % [id, ", ".join(item.validate())])
		check(item.resource_path.get_file().get_basename() == id, "%s is in the wrong file: %s" % [id, item.resource_path])
		check(item.icon != null and item.icon.get_size() == Vector2(item.grid_size * 32), "%s: icon is not 32 px per cell" % id)
		check(item.properties.size() > 0 or id in _needed_somewhere(), "%s does nothing" % id)


## Saves refer to these IDs. If this fails, do not edit the list: restore the ID or add
## the old one to ItemDatabase.RENAMED.
func test_released_ids_still_exist() -> void:
	var file := FileAccess.open("res://tests/data/item_ids.txt", FileAccess.READ)
	check(file != null, "list of released IDs is missing")
	var listed: Array[StringName] = []
	while file != null and not file.eof_reached():
		var id := file.get_line().strip_edges()
		if not id.is_empty():
			listed.append(StringName(id))
			check(ItemDatabase.get_item(StringName(id)) != null, "released item is gone: " + id)
	for id in ItemDatabase.get_all():
		check(id in listed, "add %s to item_ids.txt, so that it is kept from now on" % id)


## What is only good for making something else of it.
func _needed_somewhere() -> Array[StringName]:
	var result: Array[StringName] = [&"battery"]             # for the radio
	for upgrade in Home.get_upgrades():
		for step in upgrade.steps:
			result.append_array(step.costs.keys())
	for recipe in Recipe.get_all([Recipe.Place.STOVE, Recipe.Place.BENCH, Recipe.Place.ANYWHERE]):
		result.append_array(recipe.costs.keys())
	for number in range(2, 6):                                # behind some doors of the block
		var storey := (load("res://world/buildings/baked/apartment_floor_%d.tscn" % number) as PackedScene).instantiate()
		for door: Door in storey.find_children("*", "Door", true, false):
			if not door.key.is_empty():
				result.append(door.key)
		storey.free()
	return result


func test_names_are_translated() -> void:
	for locale: String in ["en", "mn"]:
		TranslationServer.set_locale(locale)
		for item: ItemDefinition in ItemDatabase.get_all().values():
			check(tr(item.name_key) != item.name_key, "%s has no name in %s" % [item.id, locale])
			check(tr(item.description_key) != item.description_key, "%s has no description in %s" % [item.id, locale])
			for block in item.properties:
				var lines := block.describe()
				check(not lines.is_empty(), "%s: nothing to show for %s" % [item.id, block.get_script().get_global_name()])
				for line in lines:
					check("STAT_" not in line, "untranslated text for %s: %s" % [item.id, line])
	TranslationServer.set_locale("en")


func test_numbers_make_sense() -> void:
	for item: ItemDefinition in ItemDatabase.get_all().values():
		var weapon := item.find(WeaponProperties) as WeaponProperties
		var is_weapon := item.category == ItemDefinition.Category.WEAPON
		check((weapon != null) == (is_weapon or item.slot == ItemDefinition.Slot.HAND), "%s: category, slot and weapon block disagree" % item.id)
		if weapon != null:
			check(item.slot == ItemDefinition.Slot.HAND and item.has_durability(), "%s: weapons go in the hand and wear out" % item.id)
			check(weapon.damage_min > 0.0 and weapon.damage_max >= weapon.damage_min, "%s: damage range" % item.id)
			check(weapon.hit_time > 0.0 and weapon.hit_time < weapon.total_time, "%s: swing timing" % item.id)
		var food := item.find(ConsumableProperties) as ConsumableProperties
		if food != null:
			check(food.satiety > 0.0 or food.hydration > 0.0 or food.health > 0.0, "%s: using it helps nothing" % item.id)
			check(food.use_seconds > 0.0, "%s: takes no time" % item.id)


func test_unknown_items_are_refused() -> void:
	check(ItemDatabase.get_item(&"no_such_item") == null, "unknown ID returns nothing")
	check(ItemDatabase.make(&"no_such_item") == null, "no stack of nothing")
	check(ItemStack.from_dict({id = "no_such_item", count = 3}) == null, "saved item that is gone")


func test_stack_survives_saving() -> void:
	var stack := ItemDatabase.make(&"crowbar", 1, 0.5)
	stack.cell = Vector2i(3, 1)
	stack.rotated = true
	var text := JSON.stringify(stack.to_dict())
	var copy := ItemStack.from_dict(JSON.parse_string(text))
	check(copy.item == stack.item and copy.cell == stack.cell and copy.rotated, "place and kind: " + text)
	check_near(copy.get_condition(), 0.5, 0.001, "condition")
	check(ItemDatabase.make(&"aaruul", 500).count == ItemDatabase.get_item(&"aaruul").max_stack, "a stack never exceeds its limit")


# --- things that turn into others ----------------------------------------------------------

func test_what_it_turns_into_exists() -> void:
	for item: ItemDefinition in ItemDatabase.get_all().values():
		var change := item.find(TransformProperties) as TransformProperties
		if change != null:
			check(ItemDatabase.get_item(change.becomes) != null and change.becomes != item.id, "%s turns into nothing" % item.id)
			check(change.fuel_minutes >= 5.0, "%s: heat is not free" % item.id)
		var food := item.find(ConsumableProperties) as ConsumableProperties
		if food != null and not food.leaves.is_empty():
			check(ItemDatabase.get_item(food.leaves) != null, "%s leaves nothing" % item.id)
