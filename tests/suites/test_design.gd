extends TestSuite
## What the interface promises everywhere: words one can read on any ground, one button that is the
## most likely, a way out in the same corner, both languages on every screen, and settings that last.

const DEVICES := preload("res://tests/suites/test_touch.gd").DEVICES
const WINDOWS: Array[Vector2i] = [Vector2i(1280, 720), Vector2i(1024, 768), Vector2i(1920, 1200), Vector2i(2560, 1080)]
## The brightest ground there is: fresh snow at noon.
const SNOW := Color("dfe8f2")
## The lightest part of a panel, and how much of the snow may shine through it.
const PANEL := Color("20232c")
## WCAG 2.1, for text of any size.
const READABLE := 4.5

var main: Main


func before_each() -> void:
	TranslationServer.set_locale("en")
	SandboxSettings.active = SandboxSettings.new()
	main = await start_story()


func after_each() -> void:
	main = null
	TranslationServer.set_locale("en")
	DirAccess.remove_absolute(DeviceSettings.path)
	DeviceSettings.load_file()
	DeviceSettings.set_full_screen(false)
	DirAccess.remove_absolute(DeviceSettings.path)
	ScreenArea.override_safe_px = Rect2i()
	get_window().size = Vector2i(1280, 720)
	SandboxSettings.active = SandboxSettings.new()
	await super()


# --- colours --------------------------------------------------------------------------------------

func test_words_can_be_read_on_every_ground() -> void:
	var strip := SNOW.lerp(Color(UiStyle.STRIP, 1.0), UiStyle.STRIP.a)
	for color: Color in [UiStyle.TEXT, UiStyle.DIM, UiStyle.WARN, UiStyle.DANGER, UiStyle.COLD]:
		check(_contrast(color, strip) >= READABLE, "%s on a strip over snow: %.1f" % [color.to_html(false), _contrast(color, strip)])
		check(_contrast(color, PANEL) >= READABLE, "%s on a panel: %.1f" % [color.to_html(false), _contrast(color, PANEL)])
	var theme := load("res://ui/theme.tres") as Theme
	check_near(minf((theme.get_stylebox(&"panel", &"Strip") as SoftBox).top.a, (theme.get_stylebox(&"panel", &"Strip") as SoftBox).bottom.a), UiStyle.STRIP.a, 0.04, "the strips are what is measured here")
	for type: StringName in [&"MainButton", &"SmallMain"]:
		for state: StringName in [&"normal", &"hover", &"pressed"]:
			var box := theme.get_stylebox(state, type) as SoftBox
			check(_contrast(UiStyle.INK, box.bottom) >= 7.0 and _contrast(UiStyle.INK, box.top) >= 7.0, "%s, %s: %.1f" % [type, state, _contrast(UiStyle.INK, box.bottom)])


func _contrast(a: Color, b: Color) -> float:
	var light := maxf(a.srgb_to_linear().get_luminance(), b.srgb_to_linear().get_luminance())
	var dark := minf(a.srgb_to_linear().get_luminance(), b.srgb_to_linear().get_luminance())
	return (light + 0.05) / (dark + 0.05)


## How serious a message is shows at its edge, not only in the letters.
func test_messages_carry_their_level() -> void:
	var seen: Array[Color] = []
	for level: Condition.Level in Condition.Level.values():
		var box := UiStyle.get_message_box(level)
		check(box.edge_width >= 2.0 and box.edge.a == 1.0 and box.edge not in seen, "%s has an edge of its own" % Condition.Level.find_key(level))
		seen.append(box.edge)
	main.notices.show_toast("test", Condition.Level.DANGER)
	var toast := main.notices.get_node(^"%Toasts").get_child(-1) as Control
	check((toast.get_theme_stylebox(&"panel") as SoftBox).edge == UiStyle.DANGER, "and a message uses it")


# --- his portrait ---------------------------------------------------------------------------------

## It is finished. Whatever happens to the interface around it, the picture stays what it is, and
## every pixel of it a whole square.
func test_his_portrait_is_not_touched() -> void:
	const SHEET := "res://assets/prototype/ui/temuulen_faces.png"
	check(FileAccess.get_sha256(SHEET) == "072e3441a15b1f86d9e8208b306b546729edb4a227de5cead5984ab63820688d", "the same file")
	for with_touch: bool in [false, true]:
		main.set_touch_mode(with_touch)
		main.hero_panel.open()
		await seconds(0.3)
		var face := main.hero_panel.find_children("*", "HeroFace", true, false)[0] as HeroFace
		var factor := face.size / FaceView.CELL
		check(face.is_visible_in_tree() and factor.x == factor.y and factor.x == roundf(factor.x), "touch %s: whole pixels: %s" % [with_touch, factor])
		check(face.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST and face.modulate == Color.WHITE, "sharp, and in its own colours")
		check(((face.texture as AtlasTexture).atlas as Texture2D).resource_path == SHEET, "and from that file")
		main.hero_panel.close()
	main.set_touch_mode(false)


# --- panels ---------------------------------------------------------------------------------------

func test_every_panel_has_one_way_out_and_one_main_button() -> void:
	var home := main.sister.home
	home.get_stove().add_fuel(200.0)
	home.get_stove().is_burning = true
	var toolbox := home.building.find_children("*", "Toolbox", true, false)[0] as Node2D
	var bed := home.building.find_children("*", "RestSpot", true, false)[0] as RestSpot
	for with_touch: bool in [false, true]:
		main.set_touch_mode(with_touch)
		for pair: Array in [[main.stove_panel, func() -> void: main.stove_panel._open_at(home.get_stove()), home.get_stove()],
				[main.work_panel, func() -> void: main.work_panel._open_at(toolbox), toolbox],
				[main.sister_panel, func() -> void: main.sister_panel.open(main.sister), main.sister], [main.rest_panel, func() -> void: main.rest_panel.open(bed), bed]]:
			var panel := pair[0] as WorldPanel
			main.player.global_position = (pair[2] as Node2D).global_position + Vector2(0, 20)       # near enough, or it closes
			(pair[1] as Callable).call()
			check(panel.is_open(), "%s is open" % panel.name)
			var content := panel.get_node(^"Safe") as Control
			check(content.modulate.a < 0.5 and panel.offset.y > 0.0, "%s comes up" % panel.name)
			var head := panel.get_node(^"%Head") as PanelHead
			var cross := head.find_child("Close", true, false) as Button
			check(cross != null and cross.is_visible_in_tree() and not head.title.is_empty(), "%s has a title and a cross" % panel.name)
			if panel is ListPanel:
				for id: String in (panel as ListPanel).get_entry_ids():
					(panel as ListPanel).choose(id)
					check(_count_main_buttons(panel) <= 1, "%s, %s: %d main buttons" % [panel.name, id, _count_main_buttons(panel)])
			else:
				check(_count_main_buttons(panel) == 1, "%s: %d main buttons" % [panel.name, _count_main_buttons(panel)])
			await seconds(0.3)
			check(content.modulate.a == 1.0 and panel.offset.y == 0.0, "%s has arrived" % panel.name)
			if with_touch:
				check(cross.size.x >= 40.0 and cross.size.y >= 40.0, "%s: the cross is large enough for a finger: %s" % [panel.name, cross.size])
			var corner := (panel.get_node(^"Safe/Panel") as Control).get_global_rect()
			check(corner.end.x - cross.get_global_rect().end.x < 14.0 and cross.global_position.y - corner.position.y < 14.0, "%s: in the corner" % panel.name)
			check(not (main.hud.get_node(^"%Hint") as Control).visible, "%s: the keys of the world are gone" % panel.name)
			cross.pressed.emit()
			check(not panel.is_open(), "%s: closed" % panel.name)
			check((main.hud.get_node(^"%Hint") as Control).visible == not with_touch, "and they are back")
	main.set_touch_mode(false)


func _count_main_buttons(root: Node) -> int:
	return root.find_children("*", "Button", true, false).filter(func(button: Button) -> bool:
		return button.is_visible_in_tree() and button.theme_type_variation in [&"MainButton", &"SmallMain"]).size()


func test_the_menu_leads_with_one_button() -> void:
	main.save_game()
	for pair: Array in [[GameMenu.Mode.START, "Continue"], [GameMenu.Mode.PAUSED, "Continue"], [GameMenu.Mode.DEAD, "Load"]]:
		main.menu.open(pair[0], func() -> String: return "x")
		var first := main.menu.get_node("%" + (pair[1] as String)) as Button
		check(first.theme_type_variation == &"MainButton" and _count_main_buttons(main.menu) == 1, "%s: %s" % [GameMenu.Mode.find_key(pair[0]), pair[1]])
		check((main.menu.get_node(^"%Version") as Control).visible == (pair[0] == GameMenu.Mode.START), "the version is on the title")
	check((main.menu.get_node(^"%Version") as Label).text == ProjectSettings.get_setting("application/config/version"), "the right one")
	main.menu.hide()


# --- the bag --------------------------------------------------------------------------------------

## Worn or held in its place now: what would change. The first change decides whether it is better.
func test_things_are_compared() -> void:
	var bag := main.player.inventory
	bag.load_dict({})
	bag.grid.add(ItemDatabase.make(&"kitchen_knife"))
	bag.equip(bag.grid.stacks[0])
	bag.grid.add(ItemDatabase.make(&"axe"))
	bag.grid.add(ItemDatabase.make(&"winter_deel"))
	bag.grid.add(ItemDatabase.make(&"canned_beef"))
	for with_touch: bool in [false, true]:
		main.set_touch_mode(with_touch)
		main.inventory_screen.open()
		await get_tree().process_frame
		_select(&"axe")
		var text := (_part("Compared") as Label).text.replace("\u00a0", " ")
		check(_part("ComparedRow").visible and "+" in text and tr("STAT_DAMAGE") in text, "touch %s: the axe hits harder: %s" % [with_touch, text])
		check((_part("ComparedMark") as Mark).icon == &"better", "which is better")
		check((tr("ITEM_KITCHEN_KNIFE") in text or "Kitchen knife" in text) == not with_touch, "than what, where there is room for it")
		for id: StringName in [&"winter_deel", &"canned_beef"]:
			_select(id)
			check(not _part("ComparedRow").visible, "%s: nothing to compare it with" % id)
		main.inventory_screen.close()
	main.set_touch_mode(false)
	bag.equip(bag.grid.stacks.filter(func(stack: ItemStack) -> bool: return stack.item.id == &"axe")[0])
	main.inventory_screen.open()
	await get_tree().process_frame
	_select(&"kitchen_knife")
	check((_part("ComparedMark") as Mark).icon == &"worse" and _part("ComparedRow").visible, "the other way round it is worse")


## The fullest screen there is, and still a message has its own place.
func test_a_message_does_not_lie_over_the_bag() -> void:
	var chest := InventoryGrid.new(8, 6, 120.0)
	for with_touch: bool in [false, true]:
		main.set_touch_mode(with_touch)
		for window in WINDOWS:
			get_window().size = window
			for other: InventoryGrid in [null, chest]:
				main.inventory_screen.open(other, "ACTION_TAKE_ALL")
				main.notices.show_toast("test")
				await get_tree().process_frame
				await get_tree().process_frame
				var screen := main.get_viewport().get_visible_rect()
				var message := main.notices.get_area()
				check(message.has_area() and screen.encloses(message), "touch %s, %s: one can read it: %s" % [with_touch, window, message])
				for panel: Control in main.inventory_screen.get_node(^"Safe/Panels").get_children():
					var area := Rect2(panel.get_global_rect().position * main.inventory_screen.scale, panel.get_global_rect().size * main.inventory_screen.scale) if panel.visible else Rect2()
					check(not area.intersects(message) and (not panel.visible or screen.encloses(area)), "touch %s, %s: %s and %s" % [with_touch, window, message, area])
				main.inventory_screen.close()
	main.set_touch_mode(false)


func test_a_mouse_learns_what_a_thing_is_without_a_click() -> void:
	var bag := main.player.inventory
	bag.load_dict({})
	bag.grid.add(ItemDatabase.make(&"winter_deel"))
	bag.equip(bag.grid.stacks[0])
	bag.grid.add(ItemDatabase.make(&"canned_beef", 2))
	main.inventory_screen.open()
	await get_tree().process_frame
	var grid := _part("OwnGrid") as ItemGridView
	var beef := bag.grid.stacks[0]
	var tip := grid._get_tooltip(grid.get_cell_centre(beef.cell)).replace("\u00a0", " ")
	check(tip.begins_with(tr(beef.item.name_key) + "  x2\n") and "kg" in tip, "name, number and facts: " + tip)
	check(grid._get_tooltip(grid.get_cell_centre(Vector2i(4, 2))).is_empty(), "nothing over an empty cell")
	_select(&"canned_beef")
	check(grid._get_tooltip(grid.get_cell_centre(beef.cell)).is_empty(), "nor what is described below anyway")
	var slots := main.inventory_screen.find_children("*", "EquipmentSlotView", true, false).map(func(view: EquipmentSlotView) -> String: return view._get_tooltip(Vector2.ZERO))
	check(slots.filter(func(text: String) -> bool: return not text.is_empty()).size() == 1, "worn things too: %s" % [slots])
	main.set_touch_mode(true)
	_select(&"canned_beef")
	main.inventory_screen.call(&"_select", null, null)
	check(grid._get_tooltip(grid.get_cell_centre(beef.cell)).is_empty(), "a finger does not hover")
	main.set_touch_mode(false)


func test_a_heavy_load_is_named() -> void:
	main.inventory_screen.open()
	await get_tree().process_frame
	check(not _part("Heavy").visible, "not yet")
	for _i in 20:
		if main.player.inventory.get_load_ratio() <= main.player.config.light_load:
			main.player.inventory.grid.add(ItemDatabase.make(&"canned_beef", 4))
	await get_tree().process_frame
	check(main.player.inventory.get_load_ratio() > main.player.config.light_load and _part("Heavy").visible, "a word, not only a colour")
	var load_box := _part("LoadBox")
	check(load_box.global_position.y > _part("OwnGrid").global_position.y, "below the bag")
	main.set_touch_mode(true)
	await get_tree().process_frame
	check(load_box.global_position.y < _part("OwnGrid").global_position.y, "on a phone in the head")
	main.set_touch_mode(false)


func _part(part_name: String) -> Control:
	return main.inventory_screen.get_node("%" + part_name) as Control


func _select(id: StringName) -> void:
	for stack in main.player.inventory.grid.stacks:
		if stack.item.id == id:
			main.inventory_screen.call(&"_select", stack, main.player.inventory.grid)


# --- over the world -------------------------------------------------------------------------------

func test_the_day_is_drawn_as_a_line() -> void:
	var line := main.hud.get_node(^"%Day") as DayLine
	await get_tree().process_frame
	for hour: float in [0.0, 6.0, 12.0, 18.0]:
		line.show_time(hour, 7.0, 17.0)
		check_near(line.get_share(), hour / 24.0, 1.0 / line.size.x, "%.0f o'clock" % hour)
	await get_tree().process_frame
	check_near(line.get_share(), main.clock.hour / 24.0, 1.5 / line.size.x, "and it follows the clock")
	check(line.visible, "it is there")


## Full bars are not worth a look. As soon as something happens, they are.
func test_full_bars_rest() -> void:
	var bar := main.hud.get_node(^"%Bars").find_child("Health", true, false) as StatBar
	check(bar.can_rest and bar.self_modulate.a > 0.9, "bright at first")
	await seconds(StatBar.REST_AFTER + StatBar.REST_FADE + 0.3)
	check_near(bar.self_modulate.a, StatBar.RESTING, 0.01, "full for a while")
	main.player.health.take_damage(10.0)
	await get_tree().process_frame
	await get_tree().process_frame
	check(bar.self_modulate.a == 1.0, "hurt")
	await seconds(StatBar.REST_AFTER + StatBar.REST_FADE)
	check(bar.self_modulate.a == 1.0, "and it stays as long as something is missing")


func test_the_buttons_on_the_glass_say_what_they_do() -> void:
	for locale: String in ["en", "mn"]:
		TranslationServer.set_locale(locale)
		for button: TouchActionButton in main.touch_controls.find_children("*", "TouchActionButton", true, false):
			check(not button.caption.is_empty() and tr(button.caption) != button.caption, "%s, %s has a word" % [locale, button.name])
			var width := TouchActionButton.FONT.get_string_size(tr(button.caption), HORIZONTAL_ALIGNMENT_LEFT, -1, TouchActionButton.CAPTION_SIZE).x
			check(width <= button.size.x + 24.0, "%s, %s: '%s' is short enough (%.0f)" % [locale, button.name, tr(button.caption), width])
	main.set_touch_mode(true)
	await seconds(0.1)
	var attack := main.touch_controls.get_node(^"Safe/Attack") as TouchActionButton
	check(attack.caption_alpha == 1.0, "at first")
	main.inventory_screen.open()
	await seconds(TouchControls.CAPTION_SECONDS + 2.0)
	main.inventory_screen.close()
	await seconds(0.1)
	check(attack.caption_alpha == 1.0, "only while one sees them")
	await seconds(TouchControls.CAPTION_SECONDS + TouchControls.CAPTION_FADE)
	check(attack.caption_alpha == 0.0, "then they are known")
	main.set_touch_mode(false)


# --- menus ----------------------------------------------------------------------------------------

func test_a_choice_goes_both_ways() -> void:
	main.set_paused(true)
	(main.menu.get_node(^"%NewGame") as Button).pressed.emit()
	await get_tree().process_frame
	await get_tree().process_frame
	var amount := main.menu.get_node(^"%Choices").get_child(1) as ChoiceButton
	check(amount.text == tr("LEVEL_NORMAL"), "normal at first")
	await _click(amount, 0.1)
	check(amount.text == tr("LEVEL_FEW"), "the left end goes back: " + amount.text)
	await _click(amount, 0.1)
	check(amount.text == tr("LEVEL_MANY"), "and around")
	await _click(amount, 0.6)
	check(amount.text == tr("LEVEL_FEW"), "the rest goes on")
	amount.grab_focus()
	await tap_key(KEY_RIGHT)
	check(amount.text == tr("LEVEL_NORMAL") and amount.has_focus(), "the arrow keys as well: " + amount.text)
	await tap_key(KEY_LEFT)
	check(amount.text == tr("LEVEL_FEW"), "both: " + amount.text)
	await tap_key(KEY_ENTER)
	check(amount.text == tr("LEVEL_NORMAL"), "and Enter, after a click at the left end too")


func _click(button: Control, share: float) -> void:
	for down: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		event.position = get_viewport().get_screen_transform() * (button.get_global_transform_with_canvas() * (button.size * Vector2(share, 0.5)))
		event.global_position = event.position
		Input.parse_input_event(event)
		await get_tree().process_frame
		await get_tree().process_frame


## While he lives, loading costs what has happened since.
func test_loading_asks_once() -> void:
	main.save_game()
	main.set_paused(true)
	var button := main.menu.get_node(^"%Load") as Button
	var saved := main.menu.get_node(^"%Saved") as Label
	var loads: Array[int] = [0]
	main.menu.load_requested.disconnect(main.load_game)
	main.menu.load_requested.connect(func() -> void: loads[0] += 1)
	var calm := saved.text
	button.pressed.emit()
	check(loads[0] == 0 and button.text == "MENU_LOAD_SURE" and saved.text != calm and main.clock.get_time_text() in saved.text, "a question, and what it costs: " + saved.text)
	await seconds(GameMenu.SURE_SECONDS + 0.2)
	check(button.text == "MENU_LOAD" and saved.text == calm, "forgotten after a while")
	button.pressed.emit()
	(main.menu.get_node(^"%Settings") as Button).pressed.emit()
	main.menu.go_back()
	check(button.text == "MENU_LOAD", "or when one looks at something else")
	button.pressed.emit()
	button.pressed.emit()
	check(loads[0] == 1, "twice means yes")
	main.menu.open(GameMenu.Mode.DEAD, func() -> String: return "x")
	button.pressed.emit()
	check(loads[0] == 2, "the dead have nothing to lose")


func test_the_language_can_be_changed_at_once() -> void:
	main.save_game()
	main.set_paused(true)
	var language := main.menu.get_node(^"%SettingsPanel").find_child("Language", true, false) as ChoiceButton
	var report := main.menu.get_node(^"%Report") as ConditionReport
	var before := (report.get_child(0) as ReportLine).text
	(main.menu.get_node(^"%Settings") as Button).pressed.emit()
	language.turned.emit(1)
	check(DeviceSettings.language == "en" and TranslationServer.get_locale() == "en", "English")
	language.turned.emit(1)
	check(DeviceSettings.language == "mn" and TranslationServer.get_locale() == "mn", "Mongolian")
	await get_tree().process_frame
	check(main.menu.is_in_panel(), "one stays where one is")
	main.menu.go_back()
	check((report.get_child(0) as ReportLine).text != before, "the report has changed too")
	for part: String in ["Title", "Subtitle", "Saved", "Notes"]:
		var control := main.menu.get_node("%" + part)
		if (control as Control).is_visible_in_tree():
			check(not _has_latin(control.get(&"text")), "%s is Mongolian: %s" % [part, control.get(&"text")])
	for button: ChoiceButton in main.menu.get_node(^"%Choices").find_children("*", "Button", false, false):
		check(not _has_latin(button.text), "rule: " + button.text)
	main.set_paused(false)
	await get_tree().process_frame
	for label: Label in main.hud.get_node(^"%Hint").find_children("*", "Label", true, false):
		if label.theme_type_variation == &"Dim":
			check(not _has_latin(label.text), "key: " + label.text)
	DeviceSettings.language = ""
	TranslationServer.set_locale("en")
	DeviceSettings.load_file()
	check(DeviceSettings.language == "mn" and TranslationServer.get_locale() == "mn", "remembered")
	DeviceSettings.set_language("")
	check(TranslationServer.get_locale() == "en", "back to that of the device")


func _has_latin(text: String) -> bool:
	var letters := RegEx.create_from_string("[A-Za-z]")
	return letters.search(text) != null


func test_the_window_is_remembered() -> void:
	main.set_paused(true)
	var button := main.menu.get_node(^"%SettingsPanel").find_child("FullScreen", true, false) as ChoiceButton
	check(not DeviceSettings.is_full_screen and button.text == tr("LEVEL_OFF"), "a window")
	button.turned.emit(1)
	check(DeviceSettings.is_full_screen and button.text == tr("LEVEL_ON"), "the whole screen")
	DeviceSettings.is_full_screen = false
	DeviceSettings.load_file()
	check(DeviceSettings.is_full_screen, "remembered")
	button.turned.emit(1)
	check(not DeviceSettings.is_full_screen, "and a window again")
	main.set_touch_mode(true)
	check(not button.visible, "a phone has no windows")
	main.set_touch_mode(false)
	for content: String in ["[screen]\nlanguage=7\nfull=\"yes\"\n", "[screen]\nlanguage=\"xx\"\n"]:
		var file := FileAccess.open(DeviceSettings.path, FileAccess.WRITE)
		file.store_string(content)
		file.close()
		DeviceSettings.load_file()
		check(DeviceSettings.language.is_empty() and not DeviceSettings.is_full_screen and TranslationServer.get_locale() == "en", "nonsense in the file: " + content.c_escape())


## His page on every phone and window: inside the safe area, no word cut off at the side, and nothing
## of the HUD half behind it.
func test_his_page_on_every_screen() -> void:
	main.player.inventory.grid.restore([])
	main.player.inventory.grid.add(ItemDatabase.make(&"axe"))
	main.player.inventory.equip(main.player.inventory.grid.stacks.back())
	main.player.needs.set_values(20.0, 20.0)
	main.player.rest.set_value(5.0)
	for skill in Skill.get_all():
		main.player.deeds.add(StringName("taught_" + skill.id), 70.0)
	var screens: Array[Array] = []
	for window in WINDOWS:
		screens.append([window, Rect2i(), false])
	for device: String in DEVICES:
		screens.append([DEVICES[device][0], DEVICES[device][1], true])
	for locale: String in ["en", "mn"]:
		TranslationServer.set_locale(locale)
		for info: Array in screens:
			ScreenArea.override_safe_px = info[1]                # first, as the panels look when the size changes
			get_window().size = info[0]
			main.set_touch_mode(info[2])
			await get_tree().process_frame
			main.hero_panel.open()
			for page: StringName in [HeroPanel.TODAY, HeroPanel.SKILLS, HeroPanel.DEEDS]:
				main.hero_panel.turn_to(page)
				for _i in 3:
					await get_tree().process_frame
				main.hud.refresh()
				var what := "%s, %s, touch %s, %s" % [locale, info[0], info[2], page]
				var safe := (main.hero_panel.get_node(^"Safe") as Control).get_global_rect().grow(0.5)
				var panel := main.hero_panel.get_node(^"Safe/Panel") as Control
				var area := panel.get_global_rect()
				check(safe.encloses(area), "%s: %s in %s" % [what, area, safe])
				for label: Label in panel.find_children("*", "Label", true, false):
					if label.is_visible_in_tree():
						var rect := label.get_global_rect()
						check(rect.position.x >= area.position.x and rect.end.x <= area.end.x, "%s: '%s' leaves the panel" % [what, label.text])
						if label.text_overrun_behavior != TextServer.OVERRUN_NO_TRIMMING and label.autowrap_mode == TextServer.AUTOWRAP_OFF and page == HeroPanel.SKILLS:
							var width := label.get_theme_font(&"font").get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, label.get_theme_font_size(&"font_size")).x
							check(width <= label.size.x + 1.0, "%s: '%s' is cut off" % [what, label.text])
				for block: Control in [main.hud._health, main.hud._stamina, main.hud._needs, main.hud._weapon, main.hud._alerts, main.hud._now, main.hud._day]:
					check(block.modulate.a == 0.0 or not block.get_global_rect().intersects(area), "%s: %s is behind it" % [what, block.name])
			main.hero_panel.close()
	main.set_touch_mode(false)


## Every page of the menu, in both languages, with a mouse and under a finger.
func test_all_pages_fit_every_screen() -> void:
	main.save_game()
	for note: Note in main.district.find_children("*", "Note", true, false):
		main.player.remember_note(note.text_key)
	var screens: Array[Array] = []
	for window in WINDOWS:
		screens.append([window, Rect2i(), false])
	for device: String in DEVICES:
		screens.append([DEVICES[device][0], DEVICES[device][1], true])
	for locale: String in ["en", "mn"]:
		TranslationServer.set_locale(locale)
		for info: Array in screens:
			get_window().size = info[0]
			ScreenArea.override_safe_px = info[1]
			main.set_touch_mode(info[2])
			await get_tree().process_frame
			main.set_paused(true)
			var what := "%s, %s, touch %s" % [locale, info[0], info[2]]
			for page: Array in [[^"%Settings", "SettingsPanel"], [^"%NewGame", "Rules"], [^"Safe/Page/State/Card/Rows/Read/Buttons", "Help"], [^"%Load", "Column"]]:
				if page[1] == "Help" and not info[2]:
					continue
				(main.menu.get_node(page[0]) as Button).pressed.emit()
				await get_tree().process_frame
				await get_tree().process_frame
				var safe := (main.menu.get_node(^"Safe") as Control).get_global_rect().grow(0.5)
				var panel := main.menu.get_node("%" + (page[1] as String)) as Control
				check(panel.is_visible_in_tree() and safe.encloses(Rect2(panel.global_position, panel.get_combined_minimum_size())) and safe.encloses(panel.get_global_rect()),
						"%s: %s does not fit (%s in %s)" % [what, page[1], panel.get_global_rect(), safe])
				for button: Button in panel.find_children("*", "Button", true, false):
					if button.is_visible_in_tree() and not button.text.is_empty():
						var width := button.get_theme_font(&"font").get_string_size(tr(button.text), HORIZONTAL_ALIGNMENT_LEFT, -1, button.get_theme_font_size(&"font_size")).x
						check(width <= button.size.x - 6.0, "%s: '%s' does not fit its button" % [what, tr(button.text)])
				if page[1] != "Column":
					main.menu.go_back()
			main.set_paused(false)
	main.set_touch_mode(false)
