extends TestSuite
## The inventory screen with real mouse, key and touch events, and what using items does.

const DEVICES := {
	"PC 720p": [Vector2i(1280, 720), Rect2i(), false], "PC 1080p": [Vector2i(1920, 1080), Rect2i(), false],
	"PC 1440p": [Vector2i(2560, 1440), Rect2i(), false], "PC 1366x768": [Vector2i(1366, 768), Rect2i(), false],
	"16:9 phone": [Vector2i(1280, 720), Rect2i(), true], "20:9 with notch": [Vector2i(2400, 1080), Rect2i(110, 0, 2180, 1080), true],
	"16:10 tablet": [Vector2i(2000, 1200), Rect2i(), true], "4:3 tablet": [Vector2i(2048, 1536), Rect2i(), true],
}

var main: Main
var screen: InventoryScreen
var carried: InventoryComponent
var box: InventoryGrid


func before_each() -> void:
	main = await start_game()
	await remove_zombies(main)
	put(main.player, Vector2(20, 20.6))
	main.player.inventory.load_dict({})
	screen = main.inventory_screen
	carried = main.player.inventory
	box = InventoryGrid.new(6, 5, 50.0)
	await get_tree().physics_frame


func after_each() -> void:
	ScreenArea.override_safe_px = Rect2i()
	get_window().size = Vector2i(1280, 720)
	TranslationServer.set_locale("en")
	await super()


# --- helpers ---------------------------------------------------------------------------------

func _to_window(control: Control, at: Vector2) -> Vector2:
	return get_viewport().get_stretch_transform() * (control.get_global_transform_with_canvas() * at)


func _mouse_button(at: Vector2, down: bool, button := MOUSE_BUTTON_LEFT, double := false) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = button
	event.position = at
	event.global_position = at
	event.pressed = down
	event.double_click = double
	event.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _mouse_move(from: Vector2, to: Vector2) -> void:
	for i in 5:
		var event := InputEventMouseMotion.new()
		event.position = from.lerp(to, (i + 1) / 5.0)
		event.global_position = event.position
		event.relative = (to - from) / 5.0
		event.button_mask = MOUSE_BUTTON_MASK_LEFT
		Input.parse_input_event(event)
		Input.flush_buffered_events()


func _click(control: Control, at := Vector2.INF, button := MOUSE_BUTTON_LEFT, double := false) -> void:
	var where := _to_window(control, control.size * 0.5 if at == Vector2.INF else at)
	_mouse_button(where, true, button, double)
	_mouse_button(where, false, button)
	await get_tree().process_frame


func _drag_mouse(from: Control, from_at: Vector2, to: Control, to_at: Vector2) -> void:
	var a := _to_window(from, from_at)
	var b := _to_window(to, to_at)
	_mouse_button(a, true)
	_mouse_move(a, b)
	await get_tree().process_frame
	_mouse_button(b, false)
	await get_tree().process_frame


func _drag_finger(from: Control, from_at: Vector2, to: Control, to_at: Vector2) -> void:
	var to_ui := get_viewport().get_stretch_transform().affine_inverse()
	var a := to_ui * _to_window(from, from_at)
	var b := to_ui * _to_window(to, to_at)
	touch(0, a, true)
	for i in 5:
		drag(0, a.lerp(b, (i + 1) / 5.0))
	await get_tree().process_frame
	touch(0, b, false)
	await get_tree().process_frame


func _tap(control: Control, at := Vector2.INF) -> void:
	var where := get_viewport().get_stretch_transform().affine_inverse() * _to_window(control, control.size * 0.5 if at == Vector2.INF else at)
	touch(0, where, true)
	touch(0, where, false)
	await get_tree().process_frame


func _part(node_name: String) -> Control:
	return screen.get_node("%" + node_name) as Control


func _own() -> ItemGridView:
	return _part("OwnGrid") as ItemGridView


func _box() -> ItemGridView:
	return _part("OtherGrid") as ItemGridView


# --- opening and closing -------------------------------------------------------------------------

func test_keys_open_and_close() -> void:
	check(not screen.visible, "closed at the start")
	for code: Key in [KEY_I, KEY_TAB]:
		await tap_key(code)
		check(screen.visible and not _part("Other").visible, "%s opens it, without a container" % OS.get_keycode_string(code))
		await tap_key(code)
		check(not screen.visible, "the same key closes it")
	await tap_key(KEY_I)
	await tap_key(KEY_ESCAPE)
	check(not screen.visible and not get_tree().paused, "Esc closes it instead of pausing")
	await tap_key(KEY_ESCAPE)
	check(get_tree().paused, "the next Esc pauses")
	await tap_key(KEY_I)
	check(not screen.visible, "not while paused")
	await tap_key(KEY_ESCAPE)


func test_the_world_keeps_running_and_a_hit_closes_it() -> void:
	await tap_key(KEY_I)
	var from := main.player.global_position
	key(KEY_D, true)
	await seconds(0.4)
	key(KEY_D, false)
	check(main.player.global_position != from, "one can walk with the bag open")
	await _click(_part("Backdrop"), Vector2(4, 4))
	check(main.player.state == Player.State.MOVE, "clicks beside the panels do not attack")
	main.player.receive_hit(5.0, main.player)
	check(not screen.visible, "a hit closes it")


func test_death_closes_it() -> void:
	await tap_key(KEY_I)
	main.player.health.take_damage(500.0)
	check(not screen.visible, "closed")
	await tap_key(KEY_I)
	check(not screen.visible, "the dead have no pockets")


# --- mouse -----------------------------------------------------------------------------------------

func test_dragging_with_the_mouse() -> void:
	box.add(ItemDatabase.make(&"crowbar"))
	screen.open(box, "INVENTORY_TITLE")
	await get_tree().process_frame
	await _drag_mouse(_box(), Vector2(10, 40), _own(), Vector2(234, 40))      # pockets are two high
	check(carried.grid.count_of(&"crowbar") == 0, "a 1x3 fits neither upright nor turned at the right edge")
	await _drag_mouse(_box(), Vector2(10, 10), _own(), Vector2(74, 42))
	check(carried.grid.count_of(&"crowbar") == 1 and box.is_empty(), "moved over")
	check(carried.grid.stacks[0].cell == Vector2i(2, 1) and carried.grid.stacks[0].rotated, "lies where it was dropped, turned to fit")
	await _drag_mouse(_own(), Vector2(74, 42), _part("Hand"), _part("Hand").size * 0.5)
	check(carried.get_equipped(ItemDefinition.Slot.HAND) != null and carried.grid.is_empty(), "dragged into the hand")
	await _drag_mouse(_part("Hand"), _part("Hand").size * 0.5, _box(), Vector2(48, 60))
	check(box.count_of(&"crowbar") == 1 and carried.equipment.is_empty(), "and back into the box")


func test_turning_while_dragging() -> void:
	box.add(ItemDatabase.make(&"steel_pipe"))
	screen.open(box, "INVENTORY_TITLE")
	await get_tree().process_frame
	var a := _to_window(_box(), Vector2(10, 10))
	var b := _to_window(_box(), Vector2(74, 74))
	_mouse_button(a, true)
	_mouse_move(a, b)
	await tap_key(KEY_R)
	_mouse_move(b - Vector2(4, 4), b)
	_mouse_button(b, false)
	await get_tree().process_frame
	check(box.stacks[0].rotated and box.stacks[0].cell == Vector2i(2, 2), "R turned it (at %s, turned %s)" % [box.stacks[0].cell, box.stacks[0].rotated])
	check(not get_viewport().gui_is_dragging(), "drag is over")


func test_a_failed_drop_changes_nothing() -> void:
	carried.grid.add(ItemDatabase.make(&"axe"))
	carried.grid.add(ItemDatabase.make(&"canned_beef", 2))
	screen.open(box, "INVENTORY_TITLE")
	await get_tree().process_frame
	var before := JSON.stringify(carried.to_dict())
	await _drag_mouse(_own(), get_centre(&"canned_beef"), _part("Head"), Vector2(20, 10))
	check(JSON.stringify(carried.to_dict()) == before, "a can is not a hat")
	await _drag_mouse(_own(), get_centre(&"canned_beef"), _part("Weight"), Vector2(4, 4))
	check(JSON.stringify(carried.to_dict()) == before, "let go over the panel's title")
	check(get_tree().get_node_count_in_group(&"ground_piles") == 0, "nothing fell down")
	main.notices.clear()
	box.capacity_kg = 0.1
	await _drag_mouse(_own(), get_centre(&"canned_beef"), _box(), Vector2(20, 20))
	check(JSON.stringify(carried.to_dict()) == before and box.is_empty(), "too much for this box")
	check(main.notices.get_toast() == tr("NOTICE_TOO_HEAVY"), "and one is told: " + main.notices.get_toast())
	box.capacity_kg = 50.0
	box.add(ItemDatabase.make(&"hammer"))
	main.notices.clear()
	await _drag_mouse(_own(), get_centre(&"canned_beef"), _box(), Vector2(10, 10))
	check(JSON.stringify(carried.to_dict()) == before and main.notices.get_toast() == tr("NOTICE_NO_ROOM"), "something lies there: " + main.notices.get_toast())
	main.notices.clear()
	await _drag_mouse(_own(), get_centre(&"canned_beef"), _own(), get_centre(&"canned_beef") + Vector2(6, 4))
	check(JSON.stringify(carried.to_dict()) == before and main.notices.get_toast().is_empty(), "put back where it was: not a word")


func test_dragging_out_of_the_panel_drops_it() -> void:
	carried.grid.add(ItemDatabase.make(&"canned_beef", 2))
	carried.grid.add(ItemDatabase.make(&"hammer"))
	screen.open()
	await get_tree().process_frame
	await _drag_mouse(_own(), get_centre(&"canned_beef"), _part("Backdrop"), Vector2(6, 100))
	check(carried.grid.count_of(&"canned_beef") == 0 and get_tree().get_node_count_in_group(&"ground_piles") == 1, "lies on the ground")
	await _click(_own(), get_centre(&"hammer"))
	await _click(_part("Drop"))
	check(carried.grid.is_empty() and get_tree().get_node_count_in_group(&"ground_piles") == 1, "the button does the same")


func get_centre(id: StringName) -> Vector2:
	for stack in carried.grid.stacks:
		if stack.item.id == id:
			return _own().get_cell_centre(stack.cell)
	return Vector2.ZERO


func test_quick_transfer_and_take_all() -> void:
	for id: StringName in [&"canned_beef", &"bandage", &"soda_can"]:
		box.add(ItemDatabase.make(id, 2))
	screen.open(box, "INVENTORY_TITLE")
	await get_tree().process_frame
	await _click(_box(), _box().get_cell_centre(Vector2i.ZERO), MOUSE_BUTTON_LEFT, true)
	check(carried.grid.count_of(&"canned_beef") == 2, "double click hands it over")
	await _click(_own(), get_centre(&"canned_beef"), MOUSE_BUTTON_RIGHT)
	check(box.count_of(&"canned_beef") == 2, "right click hands it back")
	await _click(_part("TakeAll"))
	check(box.is_empty() and carried.grid.count_of(&"bandage") == 2 and carried.grid.count_of(&"soda_can") == 2, "everything taken")


## Two of four tins fit. The other two stay, and it says so.
func test_a_part_of_a_stack() -> void:
	carried.grid.add(ItemDatabase.make(&"canned_beef", 4))
	box = InventoryGrid.new(6, 5, ItemDatabase.get_item(&"canned_beef").weight_kg * 2.0)
	screen.open(box, "INVENTORY_TITLE")
	await get_tree().process_frame
	await _click(_own(), get_centre(&"canned_beef"))
	await _click(_part("Transfer"))
	check(carried.grid.count_of(&"canned_beef") == 2 and box.count_of(&"canned_beef") == 2, "as many as fit")
	check(main.notices.get_toast() == tr("NOTICE_NOT_EVERYTHING"), "says so")
	check((_part("ItemName") as Label).text == "Canned beef  x2" and _part("Transfer").visible, "the rest is still chosen")
	box.capacity_kg *= 1.5
	main.notices.clear()
	await _drag_mouse(_own(), get_centre(&"canned_beef"), _box(), _box().get_cell_centre(Vector2i(4, 4)))
	check(carried.grid.count_of(&"canned_beef") == 1 and box.count_of(&"canned_beef") == 3, "the same by dragging")
	check(main.notices.get_toast() == tr("NOTICE_NOT_EVERYTHING"), "and it is said there too")


## Eaten, or broken, while it was in the air: it falls nowhere, and nothing is made of it.
func test_what_is_gone_while_it_is_dragged() -> void:
	carried.grid.add(ItemDatabase.make(&"hammer"))
	carried.equip(carried.grid.stacks[0])
	carried.grid.add(ItemDatabase.make(&"aaruul"))
	screen.open(box, "INVENTORY_TITLE")
	await get_tree().process_frame
	var out := _to_window(_part("Backdrop"), Vector2(4, 4))
	for from: Control in [_part("Hand"), _own()]:
		var at := _to_window(from, from.size * 0.5 if from != _own() else get_centre(&"aaruul"))
		for to: Vector2 in [out, _to_window(_box(), Vector2(40, 40))]:
			var before := carried.to_dict()
			_mouse_button(at, true)
			_mouse_move(at, to)
			check(get_viewport().gui_is_dragging(), "in the air")
			if from == _own():
				carried.grid.consume(carried.grid.stacks[0])
			else:
				carried.destroy_equipped(ItemDefinition.Slot.HAND)
			main.notices.clear()
			_mouse_button(to, false)
			await get_tree().process_frame
			check(main.notices.get_toast().is_empty(), "nothing to complain about: " + main.notices.get_toast())
			check(box.is_empty() and get_tree().get_nodes_in_group(&"ground_piles").is_empty(), "nothing came out of nothing")
			carried.load_dict(before)
			await get_tree().process_frame


func test_a_container_too_heavy_to_empty() -> void:
	carried.base_capacity_kg = 2.0
	carried.load_dict({})
	for _i in 4:
		box.add(ItemDatabase.make(&"water_bottle"))
	screen.open(box, "INVENTORY_TITLE")
	await get_tree().process_frame
	await _click(_part("TakeAll"))
	check(carried.grid.count_of(&"water_bottle") == 2 and box.count_of(&"water_bottle") == 2, "two litres and no more")
	check(main.notices.get_toast() == tr("NOTICE_NOT_EVERYTHING"), "says so")
	await _click(_box(), _box().get_cell_centre(box.stacks[0].cell), MOUSE_BUTTON_LEFT, true)
	check(main.notices.get_toast() == tr("NOTICE_TOO_HEAVY"), "says why")


func test_unpacking_at_home() -> void:
	for id: StringName in [&"canned_beef", &"nails", &"hammer"]:
		box.add(ItemDatabase.make(id))
	carried.grid.add(ItemDatabase.make(&"canned_beef", 2))
	carried.grid.add(ItemDatabase.make(&"nails", 3))
	carried.grid.add(ItemDatabase.make(&"bandage", 2))
	screen.open(box, "INVENTORY_TITLE")
	await get_tree().process_frame
	check((_part("OtherWeight") as Label).text == "%.1f / 50 kg" % box.get_weight(), "how full it is: " + (_part("OtherWeight") as Label).text)
	await _click(_part("StackSame"))
	check(box.count_of(&"canned_beef") == 3 and box.count_of(&"nails") == 4, "each to its kind")
	check(carried.grid.count_of(&"bandage") == 2 and carried.grid.stacks.size() == 1, "the rest stays in the bag")
	check((_part("StackSame") as Button).disabled, "nothing left of that kind")
	box.move(box.stacks.filter(func(stack: ItemStack) -> bool: return stack.item.id == &"canned_beef")[0], box, Vector2i(4, 4), false)
	await _click(_part("OtherSort"))
	check(box.stacks.all(func(stack: ItemStack) -> bool: return stack.cell.y < 3), "tidied up")
	carried.grid.add(ItemDatabase.make(&"canned_beef", 3))
	box.capacity_kg = box.get_weight() + 0.5
	await _click(_part("StackSame"))
	check(box.count_of(&"canned_beef") == 4 and carried.grid.count_of(&"canned_beef") == 2, "as much as it holds: %d" % box.count_of(&"canned_beef"))
	check(main.notices.get_toast() == tr("NOTICE_NOT_EVERYTHING"), "says so")
	screen.open(InventoryGrid.new(6, 6, 1000.0), "INVENTORY_TITLE")
	check((_part("OtherWeight") as Label).text == "0.0 kg", "the ground has no limit")


# --- inspecting and using ------------------------------------------------------------------------------

func test_inspecting_an_item() -> void:
	carried.grid.add(ItemDatabase.make(&"kitchen_knife", 1, 0.5))
	screen.open()
	await get_tree().process_frame
	await _click(_own(), get_centre(&"kitchen_knife"))
	var facts := (_part("ItemFacts") as Label).text.replace("\u00a0", " ")
	check((_part("ItemName") as Label).text == "Kitchen knife", "name")
	check((_part("ItemText") as Label).text.begins_with("Fast and quiet"), "description")
	check("50%" in facts and "17-27" in facts and "0.20 kg" in facts, "condition, damage and weight: " + facts)
	check(_part("Use").visible and not _part("Transfer").visible and not _part("Split").visible, "only the buttons that make sense")
	await _click(_part("Use"))
	check(carried.get_equipped(ItemDefinition.Slot.HAND) != null, "taken in hand")
	check((_part("Use") as Button).text == tr("ACTION_TAKE_OFF"), "now offers to put it away")
	await _click(_own(), Vector2(250, 50))
	check(not _part("Use").visible, "clicking an empty cell deselects")


func test_what_kind_a_thing_is() -> void:
	screen.open()
	var warnings := [UiStyle.WARN, UiStyle.DANGER, UiStyle.COLD]
	for id: StringName in ItemDatabase.get_all():
		var item := ItemDatabase.get_item(id)
		check(UiStyle.CATEGORIES.has(item.category) and Mark.get_texture(UiStyle.get_category_icon(item.category)) != null, "%s has an icon for its kind" % id)
		check(not UiStyle.get_category_color(item.category) in warnings, "which is no warning")
	carried.grid.add(ItemDatabase.make(&"bandage"))
	carried.grid.add(ItemDatabase.make(&"canned_beef"))
	await get_tree().process_frame
	for pair: Array in [[&"bandage", &"medical", "CATEGORY_MEDICAL"], [&"canned_beef", &"food", "CATEGORY_FOOD"]]:
		await _click(_own(), get_centre(pair[0]))
		check((_part("CategoryMark") as Mark).icon == pair[1] and (_part("ItemFacts") as Label).text.begins_with(tr(pair[2])), "%s: icon and word" % pair[0])


## What is carried, from where on it slows down, and what taking something would add.
func test_the_load() -> void:
	box.add(ItemDatabase.make(&"canned_beef", 4))
	screen.open(box, "INVENTORY_TITLE")
	await get_tree().process_frame
	var bar := _part("Load") as StatBar
	check_near(bar.mark, main.player.config.light_load, 0.001, "a notch where it begins to slow down")
	check(bar.preview < 0.0 and bar.level == Condition.Level.FINE, "nothing chosen, nothing carried")
	await _click(_box(), _box().get_cell_centre(box.stacks[0].cell))
	check_near(bar.preview, box.stacks[0].get_weight() / carried.grid.capacity_kg, 0.001, "what taking it would add")
	await _click(_part("Transfer"))
	check_near(bar.get_ratio(), carried.get_load_ratio(), 0.001, "taken")
	check(bar.preview < 0.0, "nothing more to add")
	while carried.get_load_ratio() <= main.player.config.light_load:
		carried.grid.add(ItemDatabase.make(&"canned_beef", 4))
	check(bar.level == Condition.Level.WARN and bar.get_ratio() > bar.mark, "and too much of it")


## A bandage without a wound: allowed, but not without a word.
func test_what_would_be_wasted() -> void:
	main.player.needs.set_values(100.0, 100.0)
	carried.grid.add(ItemDatabase.make(&"bandage"))
	carried.grid.add(ItemDatabase.make(&"canned_beef"))
	carried.grid.add(ItemDatabase.make(&"canned_peas"))
	screen.open()
	await get_tree().process_frame
	for id: StringName in [&"bandage", &"canned_beef", &"canned_peas"]:
		await _click(_own(), get_centre(id))
		check((_part("Obstacle") as Label).text == tr("ITEM_WASTED") and not (_part("Use") as Button).disabled, "%s: not now, but it can be done" % id)
	main.player.needs.set_values(100.0, 80.0)
	await get_tree().process_frame
	check(not _part("Obstacle").visible, "peas are good against thirst as well")
	main.player.health.take_damage(30.0)
	await _click(_own(), get_centre(&"bandage"))
	check(not _part("Obstacle").visible, "a wound is a reason")


## Food out of a cupboard: whoever leaves has stopped eating.
func test_nobody_eats_from_afar() -> void:
	main.player.needs.set_values(40.0, 40.0)
	box.add(ItemDatabase.make(&"canned_beef", 2))
	carried.grid.add(ItemDatabase.make(&"canned_beef", 2))
	for grid: InventoryGrid in [box, carried.grid]:
		put(main.player, Vector2(20, 20.6))
		check(main.player.item_use.start(grid.stacks[0], grid), "begins")
		await seconds(0.1)
		put(main.player, Vector2(20, 24.6))
		await seconds(0.1)
		check(main.player.item_use.is_busy() == (grid == carried.grid), "only what is carried comes along")
	main.player.item_use.cancel()
	check(box.count_of(&"canned_beef") == 2 and main.player.needs.satiety < 41.0, "nothing eaten")


func test_eating_takes_time_and_uses_one() -> void:
	main.player.needs.set_values(40.0, 50.0)
	carried.grid.add(ItemDatabase.make(&"canned_beef", 3))
	screen.open()
	await get_tree().process_frame
	await _click(_own(), get_centre(&"canned_beef"))
	await _click(_part("Use"))
	check(main.player.item_use.is_busy() and carried.grid.count_of(&"canned_beef") == 3, "started, nothing used yet")
	await get_tree().process_frame
	check(_part("Progress").visible and not (main.notices.get_node(^"%Progress") as Control).visible, "progress is shown in the panel")
	screen.close()
	await get_tree().process_frame
	await get_tree().process_frame
	check((main.notices.get_node(^"%Progress") as Control).visible, "and on the HUD once the panel is closed")
	await seconds(1.7)
	check(carried.grid.count_of(&"canned_beef") == 2, "one can gone")
	check_near(main.player.needs.satiety, 75.0, 0.3, "satiety")
	check_near(main.player.needs.hydration, 52.0, 0.3, "hydration")


func test_the_gauges_say_what_an_item_would_do() -> void:
	main.player.needs.set_values(40.0, 50.0)
	carried.grid.add(ItemDatabase.make(&"canned_beef"))
	carried.grid.add(ItemDatabase.make(&"kitchen_knife"))
	screen.open()
	await get_tree().process_frame
	await get_tree().process_frame
	var satiety := _part("Gauges").get_node(^"Satiety") as StatBar
	check_near(satiety.get_ratio(), 0.4, 0.01, "as hungry as one is")
	await _click(_own(), get_centre(&"canned_beef"))
	check_near(satiety.preview, 0.75, 0.01, "and after the can")
	await _click(_own(), get_centre(&"kitchen_knife"))
	check(satiety.preview < 0.0, "a knife is no meal")
	await _click(_own(), Vector2(250, 50))
	var lines := _part("Summary").get_children().filter(func(row: ReportLine) -> bool: return row.visible).map(func(row: ReportLine) -> String: return row.text)
	check(_part("Summary").visible and lines.size() == 4, "with nothing selected it says how things stand: %s" % [lines])
	check(not main.hud.get_node(^"Safe").visible, "the HUD does not show it a second time")
	screen.close()
	check(main.hud.get_node(^"Safe").visible, "and is back afterwards")


func test_what_cannot_be_used_says_why() -> void:
	carried.grid.add(ItemDatabase.make(&"duct_tape"))
	carried.grid.add(ItemDatabase.make(&"firewood"))
	screen.open()
	await get_tree().process_frame
	await _click(_own(), get_centre(&"duct_tape"))
	check(_part("Obstacle").visible and (_part("Obstacle") as Label).text == tr("NOTICE_NOTHING_TO_REPAIR"), "nothing in hand: " + (_part("Obstacle") as Label).text)
	carried.grid.add(ItemDatabase.make(&"hammer", 1, 0.2))
	carried.equip(carried.grid.stacks[-1])
	await get_tree().process_frame
	await get_tree().process_frame
	check(not _part("Obstacle").visible, "with a worn hammer it can")
	await _click(_part("Hand"))
	check(_part("Obstacle").visible and "%" in (_part("Obstacle") as Label).text, "and the hammer says what wear does: " + (_part("Obstacle") as Label).text)
	await _click(_own(), get_centre(&"firewood"))
	check(not _part("Use").visible and _part("Drop").visible, "wood is only good for a fire")


func test_an_empty_container_says_so() -> void:
	screen.open(box, "INVENTORY_TITLE")
	check(_part("Nothing").visible and (_part("TakeAll") as Button).disabled, "empty")
	box.add(ItemDatabase.make(&"bandage"))
	check(not _part("Nothing").visible and not (_part("TakeAll") as Button).disabled, "not any more")


func test_danger_is_told_with_the_bag_open() -> void:
	screen.open()
	await seconds(0.5)
	check(main.notices.get_toast() == "", "all is quiet")
	var zombie := main.spawn_zombie(main.player.global_position + Iso.to_screen(Vector2(6.0, 0.0)), ZombieConfig.find(&"walker"))
	zombie.change_state(&"chase")
	zombie.set_physics_process(false)
	await seconds(0.5)
	check(main.notices.get_toast() == tr("NOTICE_HUNTED"), "somebody is coming: " + main.notices.get_toast())


func test_a_hit_interrupts_bandaging() -> void:
	main.player.health.take_damage(50.0)
	carried.grid.add(ItemDatabase.make(&"first_aid_kit"))
	main.player.item_use.start(carried.grid.stacks[0], carried.grid)
	await seconds(1.0)
	main.player.receive_hit(1.0, null)
	await seconds(5.0)
	check(carried.grid.count_of(&"first_aid_kit") == 1, "the kit is still there")
	check(main.player.health.current < 52.0, "nothing healed")
	main.player.item_use.start(carried.grid.stacks[0], carried.grid)
	await seconds(5.1)
	check(carried.grid.is_empty() and main.player.health.current > 99.0, "undisturbed it works")


func test_running_interrupts_but_walking_does_not() -> void:
	carried.grid.add(ItemDatabase.make(&"bandage", 2))
	main.player.item_use.start(carried.grid.stacks[0], carried.grid)
	key(KEY_D, true)
	await seconds(0.5)
	check(main.player.item_use.is_busy(), "walking is fine")
	key(KEY_SHIFT, true)
	await seconds(0.2)
	key(KEY_SHIFT, false)
	key(KEY_D, false)
	check(not main.player.item_use.is_busy() and carried.grid.count_of(&"bandage") == 2, "running is not")


func test_an_item_that_disappears_is_not_used() -> void:
	main.player.needs.set_values(50.0, 50.0)
	box.add(ItemDatabase.make(&"chocolate"))
	main.player.item_use.start(box.stacks[0], box)
	await seconds(0.2)
	box.remove(box.stacks[0])
	await seconds(1.0)
	check(main.player.needs.satiety < 50.1 and not main.player.item_use.is_busy(), "no meal out of thin air")


func test_repairing_the_weapon_in_hand() -> void:
	carried.grid.add(ItemDatabase.make(&"duct_tape", 2))
	var tape := carried.grid.stacks[0]
	check(main.player.item_use.refusal(tape) == "NOTICE_NOTHING_TO_REPAIR", "needs something in hand")
	carried.grid.add(ItemDatabase.make(&"hammer", 1, 0.2))
	carried.equip(carried.grid.stacks[1])
	check(main.player.item_use.start(tape, carried.grid), "starts")
	await seconds(2.7)
	check_near(carried.get_equipped(ItemDefinition.Slot.HAND).get_condition(), 0.55, 0.02, "condition")
	check(carried.grid.count_of(&"duct_tape") == 1, "one roll used")


# --- needs ------------------------------------------------------------------------------------------------

func test_needs_run_down_and_hurt() -> void:
	var needs := main.player.needs
	main.player.body_temperature.set_physics_process(false)
	needs.hunger_factor = 1.0            # the cold may have raised it while the map was loading
	needs.set_values(100.0, 100.0)
	for _i in 60:
		needs.advance(1.0)
	check_near(needs.satiety, 97.5, 0.1, "satiety after a minute")
	check_near(needs.hydration, 96.0, 0.1, "hydration after a minute")
	check_near(main.player.stamina.regen_multiplier, 1.0, 0.001, "fine while well fed")
	needs.set_values(100.0, 10.0)
	check(main.player.stamina.regen_multiplier < 0.6, "thirst slows recovery")
	needs.set_values(50.0, 0.0)
	main.player.health.current = 100.0
	for _i in 60:
		needs.advance(1.0)
	check_near(main.player.health.current, 84.0, 1.1, "dying of thirst")
	check(main.notices.get_toast() == tr("NOTICE_PARCHED"), "and told so")
	needs.rate = 0.0
	needs.set_values(80.0, 80.0)
	main.player.health.current = 50.0
	for _i in 60:
		needs.advance(1.0)
	check_near(needs.hydration, 80.0, 0.01, "needs can be switched off")
	check_near(main.player.health.current, 56.0, 0.1, "well fed people heal slowly")


func test_a_heavy_load_slows_down() -> void:
	check_near(main.player.get_load_factor(), 1.0, 0.001, "empty")
	carried.grid.add(ItemDatabase.make(&"axe"))
	check_near(main.player.get_load_factor(), 1.0, 0.001, "light")
	for _i in 9:
		carried.grid.add(ItemDatabase.make(&"canned_beef", 4))
	check(main.player.get_load_factor() < 0.9, "heavy: %.2f" % main.player.get_load_factor())
	key(KEY_D, true)
	await seconds(0.8)
	check_near(main.player.ground_velocity.length(), main.player.config.walk_speed * main.player.get_load_factor(), 0.05, "speed")
	key(KEY_D, false)


# --- touch -----------------------------------------------------------------------------------------------------

func test_touch_opens_drags_and_uses() -> void:
	main.set_touch_mode(true)
	await get_tree().process_frame
	var button := main.touch_controls.get_node(^"Safe/Inventory") as Control
	await _tap(button)
	await get_tree().physics_frame
	check(screen.visible and not main.touch_controls.visible, "the button opens it and the controls make room")
	screen.close()
	check(main.touch_controls.visible, "controls are back")
	box.add(ItemDatabase.make(&"canned_peas", 3))
	screen.open(box, "INVENTORY_TITLE")
	await get_tree().process_frame
	await _drag_finger(_box(), Vector2(16, 16), _own(), Vector2(112, 48))
	check(carried.grid.count_of(&"canned_peas") == 3 and carried.grid.stacks[0].cell == Vector2i(3, 1), "dragged by finger")
	check(main.player.state == Player.State.MOVE, "no attack from touching the screen")
	main.player.needs.set_values(30.0, 30.0)
	await _tap(_own(), get_centre(&"canned_peas"))
	check((_part("ItemName") as Label).text == "Canned peas  x3", "a tap shows it, and how many there are")
	await _tap(_part("Use"))
	await seconds(1.7)
	check(carried.grid.count_of(&"canned_peas") == 2, "eaten by touch")
	await _tap(_part("Close"))
	check(not screen.visible and main.touch_controls.visible, "closed by touch")


## Nothing may move under the finger between two taps, and every text can be read.
func test_the_bag_keeps_its_height() -> void:
	carried.grid.add(ItemDatabase.make(&"hiking_pack"))
	carried.equip(carried.grid.stacks[0])
	carried.base_capacity_kg = 1000.0
	var wide := InventoryGrid.new(8, 6, 120.0)
	var text := _part("ItemText") as Label
	for is_touch: bool in [false, true]:
		main.set_touch_mode(is_touch)
		for locale: String in ["en", "mn"]:
			TranslationServer.set_locale(locale)
			for container: InventoryGrid in [null, wide]:
				screen.open(container, "ACTION_TAKE_ALL")
				await get_tree().process_frame
				await get_tree().process_frame
				var where := _own().global_position
				var drop := Vector2.INF
				if is_touch and container == wide:
					check(_part("Gauges").visible, "%s: beside a chest one sees what food does" % locale)
				for id: StringName in ItemDatabase.get_all():
					carried.grid.load_array([ItemDatabase.make(id, 9, 0.2).to_dict()])
					screen.call(&"_select", carried.grid.stacks[0], carried.grid)
					await get_tree().process_frame
					var what := "%s %s %s%s" % [id, locale, "touch" if is_touch else "mouse", " beside a chest" if container != null else ""]
					check(_own().global_position.is_equal_approx(where), "%s: the grid moved by %s" % [what, _own().global_position - where])
					if drop == Vector2.INF:
						drop = _part("Drop").global_position
					check(_part("Drop").global_position.is_equal_approx(drop), "%s: the button that throws away is always in the same place" % what)
					if not text.visible or text.get_line_count() > text.max_lines_visible:
						await _click(_part("Text"), Vector2(20, 30))
						check(text.visible and text.get_line_count() <= text.max_lines_visible, "%s: a tap shows all of '%s' (%d lines)" % [what, text.text, text.get_line_count()])
						check(_own().global_position.is_equal_approx(where), "%s: the grid moved after the tap" % what)
						await _click(_part("Text"), Vector2(20, 30))
						check(_part("ItemFacts").visible or _part("Obstacle").visible, "%s: and another one the numbers" % what)
	main.set_touch_mode(false)


func test_layout_on_all_screens() -> void:
	carried.grid.add(ItemDatabase.make(&"hiking_pack"))
	carried.equip(carried.grid.stacks[0])
	carried.grid.add(ItemDatabase.make(&"first_aid_kit"))
	carried.grid.add(ItemDatabase.make(&"bandage", 4))
	carried.grid.add(ItemDatabase.make(&"nails", 3))                # good for the most things
	box = InventoryGrid.new(8, 6, 120.0)                                    # the big chest at home
	for locale: String in ["en", "mn"]:
		TranslationServer.set_locale(locale)
		for device: String in DEVICES:
			var info: Array = DEVICES[device]
			get_window().size = info[0]
			ScreenArea.override_safe_px = info[1]
			await get_tree().process_frame
			main.set_touch_mode(info[2])
			await get_tree().process_frame
			screen.open()
			check(_part("Left").visible, "%s: alone, the bag has room for the clothes" % device)
			screen.open(box, "ACTION_TAKE_ALL")
			for stack in carried.grid.stacks:
				screen.call(&"_select", stack, carried.grid)
				get_viewport().size_changed.emit()
				await get_tree().process_frame
				await get_tree().process_frame
				var stretch := get_viewport().get_stretch_transform().get_scale().x
				var full := get_viewport().get_visible_rect()
				var safe := full if not (info[1] as Rect2i).has_area() else Rect2(Vector2((info[1] as Rect2i).position) / stretch, Vector2((info[1] as Rect2i).size) / stretch)
				for panel: Control in [screen.get_node(^"Safe/Panels/Own"), _part("Other")]:
					var rect := panel.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, panel.size)
					check(safe.grow(0.5).encloses(rect), "%s %s: %s leaves the screen (%s not in %s, %s)" % [device, locale, panel.name, rect, safe, stack.item.id])
				for node_name: String in ["Use", "Transfer", "Split", "TakeAll", "StackSame", "Close", "Sort", "OtherSort"]:
					var control := _part(node_name)
					if info[2] and control.visible:
						check(control.size.y * screen.scale.y >= 28.0, "%s: %s is too small for a finger" % [device, node_name])
	main.set_touch_mode(false)
