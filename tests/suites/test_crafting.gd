extends TestSuite
## What he makes, mends and takes apart, what that needs, and what the house grows into.

var _main: Main


func _begin() -> void:
	_main = await start_story()
	_main.story.is_paused = true
	_main.sister.set_physics_process(false)
	_empty()


## Nothing on him and nothing in the house.
func _empty() -> void:
	_main.player.inventory.load_dict({})
	for grid in _home().get_stores().grids:
		grid.restore([])


func _home() -> Home:
	return _main.sister.home


func _give(id: StringName, count := 1, condition := 1.0) -> ItemStack:
	var item := ItemDatabase.get_item(id)
	var stack: ItemStack = null
	while count > 0:
		stack = ItemDatabase.make(id, mini(count, item.max_stack), condition)
		count -= stack.count
		check(_main.player.inventory.grid.add(stack), "room for %s" % id)
	return stack


func _count(id: StringName) -> int:
	return Stores.around(_main.player).count(id)


func _at(node: Node2D) -> void:
	_main.player.global_position = node.global_position + Iso.tile_to_screen(Vector2(0.0, 0.5))


func _out() -> void:
	_main.player.global_position = Iso.tile_to_screen(Vector2(20.0, 20.0))


func _teach(skill: StringName, level: int) -> void:
	if level > 0:
		_main.player.deeds.add(StringName("taught_" + skill), Skill.POINTS[level - 1])


func _find(works: Array[Work], id: String) -> Work:
	for work in works:
		if work.id == id:
			return work
	return null


func _do(work: Work) -> bool:
	if work == null or not work.begin(_main.player, "TASK_MAKE"):
		return false
	await wait_for(func() -> bool: return not _main.player.task.is_busy(), work.seconds + 2.0)
	return true


# --- data -------------------------------------------------------------------------------------

func test_every_recipe_makes_sense() -> void:
	var ids := {}
	for recipe in Recipe.get_all([Recipe.Place.STOVE, Recipe.Place.BENCH, Recipe.Place.ANYWHERE]):
		check(not recipe.id.is_empty() and not ids.has(recipe.id), "%s once" % recipe.id)
		ids[recipe.id] = true
		check(ItemDatabase.get_item(recipe.makes) != null and recipe.count > 0, "%s makes something" % recipe.id)
		check(not recipe.costs.is_empty(), "%s is not free" % recipe.id)
		for id: StringName in recipe.costs.keys() + recipe.leaves.keys():
			check(ItemDatabase.get_item(id) != null, "%s: no item %s" % [recipe.id, id])
		check(not recipe.costs.has(recipe.makes), "%s does not make itself" % recipe.id)
		check(recipe.tool.is_empty() or Tools.KINDS.has(recipe.tool), "%s: tool %s" % [recipe.id, recipe.tool])
		check(Skill.find(recipe.skill) != null and recipe.level <= Skill.POINTS.size(), "%s: skill" % recipe.id)
		check(recipe.upgrade.is_empty() or Home.find_upgrade(recipe.upgrade) != null, "%s: upgrade %s" % [recipe.id, recipe.upgrade])
		check(recipe.seconds >= 2.0 and recipe.seconds <= 12.0, "%s takes %.0f s" % [recipe.id, recipe.seconds])


func test_mending_and_parts_make_sense() -> void:
	var mended := 0
	var in_parts := 0
	for item: ItemDefinition in ItemDatabase.get_all().values():
		for id: StringName in item.mended_with.keys() + item.parts.keys():
			check(ItemDatabase.get_item(id) != null, "%s: no item %s" % [item.id, id])
		mended += int(not item.mended_with.is_empty())
		in_parts += int(not item.parts.is_empty())
		check(item.mended_with.is_empty() or item.has_durability(), "%s wears out" % item.id)
		check(item.mending_tool.is_empty() or Tools.KINDS.has(item.mending_tool), "%s: tool %s" % [item.id, item.mending_tool])
		check(item.parts_tool.is_empty() or Tools.KINDS.has(item.parts_tool), "%s: tool %s" % [item.id, item.parts_tool])
	check(mended >= 8 and in_parts >= 8, "%d can be mended, %d taken apart" % [mended, in_parts])


## Nobody gets rich by making something and taking it apart again.
func test_nothing_comes_out_of_nothing() -> void:
	for recipe in Recipe.get_all([Recipe.Place.BENCH, Recipe.Place.ANYWHERE]):
		var parts := ItemDatabase.get_item(recipe.makes).parts
		for id in parts:
			check(parts[id] * recipe.count <= recipe.costs.get(id, 0), "%s: %d %s out of %d" % [recipe.id, parts[id], id, recipe.costs.get(id, 0)])
		var less := false
		for id in recipe.costs:
			less = less or parts.get(id, 0) < recipe.costs[id]
		check(less, "%s: something is lost on the way" % recipe.id)


# --- making -----------------------------------------------------------------------------------

func test_every_recipe_can_be_made() -> void:
	await _begin()
	_at(_home().building.find_children("*", "Toolbox", true, false)[0] as Node2D)
	for recipe in Recipe.get_all([Recipe.Place.BENCH, Recipe.Place.ANYWHERE]):
		_empty()
		_main.player.task.cancel()
		if not recipe.upgrade.is_empty():
			var before := _find(Crafting.get_making(_main.player, true), "make_" + recipe.id)
			check(not before.problem.is_empty(), "%s: says what is missing" % recipe.id)
			_home().levels[recipe.upgrade] = 1
		_teach(recipe.skill, recipe.level)
		if not recipe.book.is_empty():
			check(_find(Crafting.get_making(_main.player, true), "make_" + recipe.id).is_unknown, "%s: stands in a book" % recipe.id)
			if recipe.book not in _main.player.deeds.lessons:
				_main.player.deeds.lessons.append(recipe.book)
		if not recipe.tool.is_empty():
			var work := _find(Crafting.get_making(_main.player, true), "make_" + recipe.id)
			check(not work.problem.is_empty(), "%s: needs a tool" % recipe.id)
			_give(Tools.KINDS[recipe.tool][0])
		for id in recipe.costs:
			_give(id, recipe.costs[id])
		var tool := Tools.find(_main.player, recipe.tool, Stores.around(_main.player)) if not recipe.tool.is_empty() else null
		var worn := tool.durability if tool != null else 0.0
		var made := _count(recipe.makes)
		var deeds := _main.player.deeds.get_total(&"make")
		check(await _do(_find(Crafting.get_making(_main.player, true), "make_" + recipe.id)), "%s: he can" % recipe.id)
		check(_count(recipe.makes) == made + recipe.count, "%s: there it is" % recipe.id)
		check(_main.player.deeds.get_total(&"make") == deeds + 1.0, "%s: he learns by it" % recipe.id)
		check(tool == null or tool.durability < worn, "%s: the tool wears" % recipe.id)
		for id in recipe.costs:
			check(_count(id) == 0, "%s: %s is used up" % [recipe.id, id])


func test_what_he_makes_gets_better() -> void:
	await _begin()
	_give(&"hammer")
	_give(&"wooden_plank", 2)
	_give(&"nails", 4)
	check(await _do(_find(Crafting.get_making(_main.player, false), "make_nailed_club")), "the first")
	var first := Stores.around(_main.player).find_all(func(item: ItemDefinition) -> bool: return item.id == &"nailed_club", func(_item: ItemDefinition) -> float: return 0.0)[0].get_condition()
	check_near(first, Crafting.FIRST_CONDITION, 0.03, "a beginner's")
	_teach(&"craft", 5)
	_home().levels[&"bench"] = 1
	check(Crafting.get_quality(_main.player) > first + 0.25 and Crafting.get_quality(_main.player) <= 1.0, "a master's: %.2f" % Crafting.get_quality(_main.player))


## Away from the house there is no bench, and a locked recipe says what one has to learn.
func test_elsewhere_there_is_less_to_choose() -> void:
	await _begin()
	_out()
	var here := Crafting.get_making(_main.player, false)
	check(here.size() >= 3 and here.size() < Crafting.get_making(_main.player, true).size(), "%d things" % here.size())
	check(_find(here, "make_felt_boots") == null, "no boots in the street")
	var spear := _find(here, "make_spear")
	check(spear.problem.contains(tr(Skill.find(&"craft").name_key)), "has to be learned: %s" % spear.problem)
	_give(&"rag", 2)
	_main.work_panel.open_in_hand()
	check(_main.work_panel.is_open() and _main.work_panel.get_page() == WorkPanel.MAKE, "opens anywhere")
	_main.work_panel.choose("make_bandage")
	(_main.work_panel.get_node(^"%Action") as Button).pressed.emit()
	await wait_for(func() -> bool: return _count(&"bandage") == 1, 6.0)
	check(_count(&"bandage") == 1 and _count(&"rag") == 0, "a bandage out of rags")


func test_pages_can_be_turned() -> void:
	await _begin()
	var toolbox := _home().building.find_children("*", "Toolbox", true, false)[0] as Toolbox
	_at(toolbox)
	toolbox.interact(_main.player)
	await seconds(0.05 * 2)
	check(_main.work_panel.is_open() and _main.work_panel.get_page() == WorkPanel.HOUSE, "the house first")
	for locale in ["en", "mn"]:
		TranslationServer.set_locale(locale)
		for page: StringName in [WorkPanel.MAKE, WorkPanel.MEND, WorkPanel.APART, WorkPanel.HOUSE]:
			_main.work_panel.turn_to(page)
			await seconds(0.05 * 2)
			check(_main.work_panel.get_page() == page, "%s in %s" % [page, locale])
	TranslationServer.set_locale("en")
	_main.work_panel.close()
	await tap_key(KEY_B)
	await seconds(0.05 * 2)
	check(_main.work_panel.is_open() and _main.work_panel.get_page() == WorkPanel.MAKE, "B opens it anywhere")
	await tap_key(KEY_B)
	await seconds(0.05 * 2)
	check(not _main.work_panel.is_open(), "and closes it")


# --- mending ----------------------------------------------------------------------------------

func test_mending() -> void:
	await _begin()
	var knife := _give(&"kitchen_knife", 1, 0.4)
	_give(&"kitchen_knife", 1, 1.0)
	check(Crafting.get_mending(_main.player).size() == 1, "only what is worn")
	check(not await _do(Crafting.get_mending(_main.player)[0]), "not without a rag")
	_give(&"rag", 1)
	check(await _do(Crafting.get_mending(_main.player)[0]), "with one")
	check_near(knife.get_condition(), 0.4 + Crafting.MEND_BY, 0.01, "better")
	check(_count(&"rag") == 0 and _main.player.deeds.get_total(&"mend") == 1.0, "used up")


## What he carries in the hand is mended there.
func test_mending_what_is_in_the_hand() -> void:
	await _begin()
	var axe := _give(&"axe", 1, 0.2)
	_give(&"hammer")
	_give(&"nails")
	_give(&"firewood")
	_main.player.inventory.equip(axe, _main.player.inventory.grid)
	var works := Crafting.get_mending(_main.player)
	check(works.size() == 1 and await _do(works[0]), "mended")
	check(_main.player.inventory.get_equipped(ItemDefinition.Slot.HAND) == axe and axe.get_condition() > 0.5, "still in the hand: %.2f" % axe.get_condition())


# --- taking apart -----------------------------------------------------------------------------

func test_taking_apart() -> void:
	await _begin()
	_give(&"kitchen_knife")
	for item: ItemDefinition in ItemDatabase.get_all().values():
		if item.parts.is_empty():
			continue
		_empty()
		if not item.parts_tool.is_empty():
			check(Crafting.get_taking_apart(_main.player).is_empty(), "nothing there")
			_give(Tools.KINDS[item.parts_tool][0])
		_give(item.id)
		check(await _do(_find(Crafting.get_taking_apart(_main.player), "apart_" + item.id)), "%s comes apart" % item.id)
		check(_count(item.id) == 0, "%s is gone" % item.id)
		for id in item.parts:
			check(_count(id) == item.parts[id], "%s: %d %s" % [item.id, _count(id), id])


## The worst of them goes, and never what he wears.
func test_the_worst_goes_first() -> void:
	await _begin()
	var good := _give(&"flashlight", 1, 0.9)
	_give(&"flashlight", 1, 0.2)
	check(await _do(_find(Crafting.get_taking_apart(_main.player), "apart_flashlight")), "one of them")
	check(_count(&"flashlight") == 1 and good in _main.player.inventory.grid.stacks, "the good one is left")
	_empty()
	var jacket := _give(&"leather_jacket")
	_give(&"kitchen_knife")
	_main.player.inventory.equip(jacket, _main.player.inventory.grid)
	check(_find(Crafting.get_taking_apart(_main.player), "apart_leather_jacket") == null, "not off his back")


# --- books ------------------------------------------------------------------------------------

func test_a_book_teaches_once() -> void:
	await _begin()
	var books := ItemDatabase.get_all().values().filter(func(item: ItemDefinition) -> bool: return item.find(LessonProperties) != null)
	check(books.size() >= 5, "%d books" % books.size())
	_main.sister.needs.is_paused = true        # two days of books: she would call him
	for item: ItemDefinition in books:
		var lesson := item.find(LessonProperties) as LessonProperties
		var book := _give(item.id)
		var points := _main.player.skills.get_points(Skill.find(lesson.skill))
		check(_main.player.item_use.start(book, _main.player.inventory.grid), "%s: reads" % item.id)
		for chapter in lesson.chapters:
			check(_main.player.sleep.is_active() or _main.player.sleep.read(book.item), "%s: chapter %d" % [item.id, chapter + 1])
			await wait_for(func() -> bool: return not _main.player.sleep.is_active(), lesson.chapter_minutes / SleepComponent.WAIT_SPEED + 1.0)
			check(not _main.player.sleep.is_active() and _main.player.deeds.get_chapters(item) == chapter + 1, "%s: one is enough at a time" % item.id)
			_main.clock.minutes = 11.0 * 60.0        # always by daylight, and never cold
			_main.player.body_temperature.set_value(BodyTemperatureComponent.NORMAL)
		check(_main.player.skills.get_points(Skill.find(lesson.skill)) > points + 10.0, "%s teaches %s" % [item.id, lesson.skill])
		check(_count(item.id) == 1, "%s is still there" % item.id)
		_main.player.needs.satiety = 90.0
		_main.player.needs.hydration = 90.0
		check(not _main.player.item_use.start(book, _main.player.inventory.grid), "%s: nothing new" % item.id)
		_empty()
	var state: Dictionary = JSON.parse_string(JSON.stringify(_main.player.deeds.save_state()))
	_main.player.deeds.load_state({})
	check(_main.player.deeds.lessons.is_empty(), "a new one knows nothing")
	_main.player.deeds.load_state(state)
	check(_main.player.deeds.lessons.size() == books.size(), "remembered in the save")


# --- gloves and boots -------------------------------------------------------------------------

func test_gloves_and_boots_are_worn() -> void:
	await _begin()
	var before := _main.player.inventory.get_insulation()
	for id: StringName in [&"mittens", &"felt_boots", &"plated_jacket"]:
		var stack := _give(id)
		check(_main.player.inventory.equip(stack, _main.player.inventory.grid), "%s fits" % id)
		check(_main.player.inventory.get_equipped(stack.item.slot) == stack, "%s is on" % id)
	await seconds(0.05 * 3)
	var shown := _main.player.find_children("*", "WornItemSprite", true, false).filter(func(sprite: WornItemSprite) -> bool: return sprite.visible and sprite.sprite_frames != null)
	check(shown.size() == 3, "all three can be seen: %d" % shown.size())
	check(_main.player.inventory.get_insulation() > before + 8.0, "warmer")
	var state: Dictionary = JSON.parse_string(JSON.stringify(_main.player.inventory.to_dict()))
	_main.player.inventory.load_dict({})
	_main.player.inventory.load_dict(state)
	check(_main.player.inventory.get_equipped(ItemDefinition.Slot.FEET) != null, "still on after loading")


# --- the house goes on ------------------------------------------------------------------------

func _build(id: StringName) -> void:
	_home().build(Home.find_upgrade(id))
	await seconds(0.05 * 2)


func test_rack_and_jars() -> void:
	await _begin()
	await _build(&"rack")
	await _build(&"jars")
	var ripeners := get_tree().get_nodes_in_group(&"ripeners")
	check(ripeners.size() == 2, "both are there: %d" % ripeners.size())
	for ripener: Ripener in ripeners:
		_empty()
		_at(ripener)
		check(ripener.is_empty() and ripener.get_action().is_empty(), "%s: nothing to put in" % ripener.gives)
		_give(ripener.wants)
		check(not ripener.get_action().is_empty(), "%s: now there is" % ripener.gives)
		ripener.interact(_main.player)
		check(not ripener.is_empty() and _count(ripener.wants) == 0 and _count(ripener.leaves) == 1, "%s: put in" % ripener.gives)
		check((ripener.get_node(^"../Full") as CanvasItem).visible, "%s: one sees it" % ripener.gives)
		ripener.interact(_main.player)
		check(_count(ripener.gives) == 0, "%s: patience" % ripener.gives)
		var state := ripener.save_state()
		_main.clock.advance(ripener.hours * 60.0 + 5.0)
		check(ripener.is_ripe(), "%s: ready" % ripener.gives)
		ripener.load_state(JSON.parse_string(JSON.stringify(state)))
		check(ripener.is_ripe(), "%s: also after loading" % ripener.gives)
		ripener.interact(_main.player)
		check(_count(ripener.gives) == ripener.count and ripener.is_empty(), "%s: %d" % [ripener.gives, _count(ripener.gives)])


func test_stakes_hurt_and_have_to_be_mended() -> void:
	await _begin()
	await _build(&"spikes")
	var traps := get_tree().get_nodes_in_group(&"traps").filter(func(trap: Trap) -> bool: return trap.kind == &"spikes")
	check(traps.size() == 1, "one row before the gate")
	var trap := traps[0] as Trap
	check(trap.damage > 30.0 and trap.uses > 0, "they hurt")
	trap.uses_left = 0
	var work := _find(_home().get_work(), "trap")
	check(work != null and work.costs.has(&"firewood") and work.title.contains(tr("UPGRADE_SPIKES")), "to be mended with wood")
	_give(&"firewood", 2)
	check(await _do(work) and trap.uses_left == trap.uses, "mended")


func test_the_flue_has_to_be_swept() -> void:
	await _begin()
	var stove := _home().get_stove()
	stove.load_state({fuel = 4000.0, is_burning = true})
	var clean := stove.get_warmth()
	check(not stove.needs_sweeping() and _find(_home().get_work(), "flue") == null, "clean at first")
	stove.soot = 1.0
	check(stove.get_warmth() < clean * 0.7 and stove.get_warmth() > clean * 0.5, "it draws badly")
	_give(&"rag")
	check(not _find(_home().get_work(), "flue").problem.is_empty(), "not while it burns")
	var state: Dictionary = JSON.parse_string(JSON.stringify(stove.save_state()))
	stove.load_state({fuel = 0.0})
	check(stove.soot == 0.0, "an old save has a clean one")
	stove.load_state(state)
	check(stove.soot == 1.0, "remembered")
	stove.load_state({soot = 0.8})
	check(await _do(_find(_home().get_work(), "flue")), "swept")
	check(stove.soot == 0.0 and _count(&"rag") == 0, "clean again")
	stove.load_state({fuel = 9000.0, is_burning = true})
	stove.pass_time(HomeStove.SOOTY_AFTER * HomeStove.MATTERS_FROM + 1.0)
	check(stove.needs_sweeping(), "after two and a half days of fire")


## What hangs on the rack and how sooty the flue is belong to the house, whoever starts the game again.
func test_what_takes_time_is_saved() -> void:
	await _begin()
	for id: StringName in [&"rack", &"jars"]:
		_main.sister.home.build(Home.find_upgrade(id))
	var ready_at := {}
	for ripener: Ripener in get_tree().get_nodes_in_group(&"ripeners"):
		ripener.load_state({ready_at = _main.clock.minutes + 90.0 + ready_at.size() * 60.0})
		ready_at[ripener.gives] = ripener.save_state().ready_at
	var stove := _main.sister.home.get_stove() as HomeStove
	stove.load_state({fuel = 0.0, is_burning = false, soot = 0.77})
	var data: Dictionary = JSON.parse_string(JSON.stringify(SessionState.capture(_main)))
	_main.start_session(SandboxSettings.new(), data)
	await seconds(0.2)
	var found := get_tree().get_nodes_in_group(&"ripeners")
	check(found.size() == 2, "both are there: %d" % found.size())
	for ripener: Ripener in found:
		check(not ripener.is_empty() and absf(ripener.save_state().ready_at - ready_at[ripener.gives]) < 0.1, "%s: %s" % [ripener.gives, ripener.save_state()])
	check(absf((_main.sister.home.get_stove() as HomeStove).soot - 0.77) < 0.01, "a cold stove remembers its soot: %s" % (_main.sister.home.get_stove() as HomeStove).soot)
