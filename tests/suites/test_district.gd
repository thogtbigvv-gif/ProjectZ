extends TestSuite
## What makes the district worth exploring: locks, notes, car alarms, deep snow, shortcuts.

const BLOCK := Vector2(3, 4)
const SHOP := Vector2(27, 10)

var _noises: Array[float] = []


func before_each() -> void:
	SandboxSettings.active = SandboxSettings.new()
	_noises.clear()
	NoiseBus.noise_made.connect(_on_noise)


func after_each() -> void:
	NoiseBus.noise_made.disconnect(_on_noise)
	await super()


func _on_noise(_at: Vector2, radius_m: float, _source: Node) -> void:
	_noises.append(radius_m)


func _door(id: String) -> Door:
	for door: Door in get_tree().get_nodes_in_group(&"doors"):
		if EntityId.of(door) == id:
			return door
	return null


func _wield(player: Player, id: StringName) -> ItemStack:
	player.inventory.grid.add(ItemDatabase.make(id))
	player.inventory.equip(player.inventory.grid.stacks.back())
	return player.inventory.get_equipped(ItemDefinition.Slot.HAND)


## In front of the shop's stockroom.
func _at_the_stockroom() -> Main:
	var main := await start_game()
	await remove_zombies(main)
	put(main.player, SHOP + Vector2(2.5, 2.6))
	main.player.interactor.look = Vector2.UP
	await seconds(0.2)
	return main


# --- locks ------------------------------------------------------------------------------------

func test_a_locked_door_needs_a_tool() -> void:
	var main := await _at_the_stockroom()
	var door := _door("corner_shop@27.00,10.00/door@2.00,2.00")
	check(door.is_locked and not door.is_open, "locked")
	check(await use(main.player), "tried")
	check(not door.is_open and not main.player.task.is_busy(), "bare hands do not open it")
	check(main.notices.get_toast() == tr("NOTICE_LOCKED"), "says why: " + main.notices.get_toast())
	check(main.player.interactor.focus.get_prompt() == tr("ACTION_LOCKED_DOOR"), "from now on it is known to be locked")
	check(not main.player.interactor.focus.is_possible(), "and that bare hands are no use")
	_wield(main.player, &"hammer")
	await use(main.player)
	check(not main.player.task.is_busy(), "a hammer is no crowbar")
	_wield(main.player, &"crowbar")
	check(main.player.interactor.focus.get_prompt() == tr("ACTION_PRY_DOOR"), "a crowbar is one")


func test_prying() -> void:
	var main := await _at_the_stockroom()
	var player := main.player
	var door := _door("corner_shop@27.00,10.00/door@2.00,2.00")
	var crowbar := _wield(player, &"crowbar")
	var before := crowbar.durability
	_noises.clear()
	await use(player)
	check(player.task.is_busy(), "at work")
	await seconds(1.0)
	check(main.notices.get_node(^"%Progress").visible, "progress is shown")
	check(not door.is_open, "it takes a moment")
	await seconds(Player.PRY_SECONDS)
	check(door.is_open and not door.is_locked and not player.task.is_busy(), "open")
	check(crowbar.durability == before - Player.PRY_WEAR, "that wears the crowbar")
	check(_noises.max() < SoundBank.get_event(&"door_hit_wood").noise_m, "quieter than a single blow: %s" % [_noises])
	await use(player)
	check(not door.is_open, "from now on a door like any other")


func test_what_interrupts_prying() -> void:
	var main := await _at_the_stockroom()
	var player := main.player
	var door := _door("corner_shop@27.00,10.00/door@2.00,2.00")
	_wield(player, &"crowbar")
	for interruption: Callable in [
			func() -> void: player.receive_hit(1.0, null),
			func() -> void: player.try_shove(),
			func() -> void: put(player, SHOP + Vector2(3.4, 2.7))]:
		put(player, SHOP + Vector2(2.5, 2.6))
		await seconds(1.0)
		check(player.pry(door), "begun")
		await seconds(0.5)
		interruption.call()
		await seconds(0.1)
		check(not player.task.is_busy(), "interrupted")
	await seconds(Player.PRY_SECONDS)
	check(door.is_locked, "nothing came of it")


func test_unbolting_from_inside() -> void:
	var main := await start_game()
	await remove_zombies(main)
	for case: Array in [["corner_shop@27.00,10.00/door@5.00,0.00", SHOP + Vector2(5.5, 0.5), SHOP + Vector2(5.5, -0.5)],
			["corner_shop@27.00,10.00/door@2.00,2.00", SHOP + Vector2(2.5, 1.5), SHOP + Vector2(2.5, 2.5)],
			["garages@29.00,2.00/door@6.00,4.00", Vector2(35.5, 5.5), Vector2(35.5, 6.5)]]:
		var door := _door(case[0])
		check(door.is_locked, "%s is locked" % case[0])
		put(main.player, case[2])
		check(not door.is_on_bolt_side(main.player.global_position), "outside there is only a keyhole")
		put(main.player, case[1])
		check(door.is_on_bolt_side(main.player.global_position), "inside there is a bolt")
		door.call(&"_on_interacted", main.player)
		check(not door.is_locked and not door.is_open, "first the bolt")
		door.call(&"_on_interacted", main.player)
		check(door.is_open, "then the door")


func test_boards_take_half_of_every_blow() -> void:
	var main := await start_game()
	await remove_zombies(main)
	var door := _door("apartment_block@3.00,4.00/door@6.00,2.00")
	var planks := door.find_children("Boards", "", false, false)
	check(door.is_boarded and planks.size() == 1 and (planks[0] as CanvasItem).visible, "planks are nailed across")
	door.receive_hit(20.0, main.player)
	check_near(door.health.maximum - door.health.current, 10.0, 0.01, "half")
	door.receive_hit(door.health.current * 2.0, main.player)
	check(door.is_broken and not door.is_locked and not (planks[0] as CanvasItem).visible, "down they come")
	var id := "ger_b@33.80,35.40/door"
	check(_door(id).is_boarded, "a ger is nailed up, too")
	main.player.global_position = _door(id).get_centre() - Iso.tile_to_screen(Vector2(0.5, 0))
	check(not _door(id).is_on_bolt_side(main.player.global_position), "nails have no bolt")


func test_locks_are_saved() -> void:
	var main := await start_game()
	await remove_zombies(main)
	var pried := "corner_shop@27.00,10.00/door@2.00,2.00"
	var locked := "corner_shop@27.00,10.00/door@5.00,0.00"
	var boarded := "apartment_block@3.00,4.00/door@6.00,2.00"
	_door(pried).unlock()
	check(main.save_game() and main.load_game(), "saved and loaded")
	check(not _door(pried).is_locked, "what was opened stays open")
	check(_door(locked).is_locked and _door(boarded).is_locked and _door(boarded).is_boarded, "what was locked stays locked")
	# Before format 3 there were no locks. Nobody may find themselves locked in.
	_door(locked).load_state({open = false, health = 600.0})
	check(not _door(locked).is_locked, "a door from an old save is not locked")


## The stock is worth the trouble, and there is a quiet way and a loud one.
func test_a_door_can_be_beaten_down() -> void:
	var main := await _at_the_stockroom()
	var door := _door("corner_shop@27.00,10.00/door@2.00,2.00")
	_wield(main.player, &"axe")
	_noises.clear()
	var blows := 0
	while not door.is_broken and blows < 30:
		main.player.stamina.current = 100.0
		main.player.try_attack(Iso.direction(main.player.global_position, door.get_centre()))
		blows += 1
		await seconds(main.player.melee.get_weapon().total_time + 0.05)
	check(door.is_broken and blows >= 2 and blows <= 12, "an axe needs %d blows" % blows)
	check(_noises.max() >= SoundBank.get_event(&"door_hit_wood").noise_m, "and everybody hears them")


# --- notes ------------------------------------------------------------------------------------------

func test_every_note_can_be_read() -> void:
	var main := await start_game()
	await remove_zombies(main)
	main.sister.mind.set_physics_process(false)      # or she sits down at the table with the letter, and he talks to her
	put(main.sister, Vector2(44.5, 28.6))
	var map := main.player.get_world_2d().navigation_map
	var texts := {}
	var notes := main.district.find_children("*", "Note", true, false)
	for note: Note in notes:
		texts[note.text_key] = true
		check(tr(note.text_key) != note.text_key and tr(note.text_key).length() > 60, "'%s' has a text" % note.text_key)
		put(main.player, Iso.screen_to_tile(NavigationServer2D.map_get_closest_point(map, note.global_position)))
		main.player.interactor.look = Iso.direction(main.player.global_position, note.global_position)
		await seconds(0.05)
		check(await use(main.player) and main.note_panel.visible, "%s opens" % note.text_key)
		check((main.note_panel.get_node(^"Safe/Panel/Box/Text") as Label).text == tr(note.text_key), "with its own text")
		await get_tree().process_frame
		await get_tree().process_frame
		check(main.note_panel.visible, "and stays open")
		main.note_panel.close()
	check(notes.size() >= 7 and texts.size() == notes.size(), "%d notes, all different" % notes.size())
	check(main.player.notes_read.size() == notes.size(), "all of them are remembered")


func test_every_note_fits() -> void:
	get_window().size = Vector2i(1280, 720)
	var main := await start_game()
	await remove_zombies(main)
	var panel := main.note_panel.get_node(^"Safe/Panel") as Control
	var screen := get_viewport().get_visible_rect()
	for touch_mode: bool in [false, true]:
		main.set_touch_mode(touch_mode)
		for locale: String in ["en", "mn"]:
			TranslationServer.set_locale(locale)
			for note: Note in main.district.find_children("*", "Note", true, false):
				main.note_panel.show_note(note)
				await get_tree().process_frame
				await get_tree().process_frame
				var rect := panel.get_global_rect()
				check(screen.encloses(rect) and absf(rect.get_center().x - screen.get_center().x) <= 1.0, "%s, touch %s, %s: %s in the middle of %s" % [locale, touch_mode, note.text_key, rect, screen])
	TranslationServer.set_locale("en")
	main.set_touch_mode(false)


func test_notes_can_be_read_again() -> void:
	var main := await start_game()
	await remove_zombies(main)
	var reader := main.menu.get_node(^"%Reader") as NoteReader
	main.set_paused(true)
	check(not (main.menu.get_node(^"%Notes") as Button).visible, "nothing found, nothing offered")
	main.set_paused(false)
	var notes := main.district.find_children("*", "Note", true, false)
	var first := notes[0] as Note
	var second := notes[1] as Note
	check(first.get_subject().is_empty() and not first.is_spent(), "unread")
	for note: Note in [first, second, first]:
		note.interact(main.player)
	check(first.is_spent() and first.get_subject() == tr("NOTE_READ"), "says that it was read")
	main.note_panel.close()
	var in_order: Array[String] = [first.text_key, second.text_key]
	check(main.player.notes_read == in_order, "each once, in order: %s" % [main.player.notes_read])
	check(main.save_game(), "saved")
	main.player.notes_read.clear()
	check(main.load_game() and main.player.notes_read == in_order, "and part of the save")
	main.set_paused(true)
	(main.menu.get_node(^"%Notes") as Button).pressed.emit()
	var text := reader.get_node(^"Box/Text") as Label
	check(reader.visible and text.text == tr(in_order[1]), "the latest first")
	(reader.get_node(^"Box/Row/Older") as Button).pressed.emit()
	check(text.text == tr(in_order[0]) and (reader.get_node(^"Box/Row/Older") as Button).disabled, "then the one before")
	await tap_key(KEY_ESCAPE)
	check(not reader.visible and get_tree().paused, "back leads to the menu, not into the game")
	main.set_paused(false)
	var state := main.player.save_state()
	state.erase("notes")
	main.player.load_state(state)
	check(main.player.notes_read.is_empty(), "older saves know of none")
	state.notes = ["NOTE_FROM_A_LATER_VERSION", 7]
	main.player.load_state(state)
	check(main.player.notes_read.is_empty(), "and nonsense is left out")


func test_putting_a_note_down() -> void:
	var main := await start_game()
	await remove_zombies(main)
	var note := main.district.find_children("*", "Note", true, false)[0] as Note
	main.player.global_position = note.global_position + Vector2(6, 6)
	var open := func() -> void:
		main.note_panel.close()
		note.interact(main.player)
		check(main.note_panel.visible, "open")
	open.call()
	note.interact(main.player)
	check(not main.note_panel.visible, "the interact key closes it")
	open.call()
	await tap_key(KEY_ESCAPE)
	check(not main.note_panel.visible and not get_tree().paused, "Esc closes it and does not pause")
	open.call()
	main.player.receive_hit(1.0, null)
	check(not main.note_panel.visible, "a blow closes it")
	open.call()
	main.player.global_position += Vector2(150, 0)
	await get_tree().process_frame
	await get_tree().process_frame
	check(not main.note_panel.visible, "walking away closes it")


## Long texts, both languages, both text sizes: nothing may leave the screen.
func test_notes_fit_on_every_screen() -> void:
	var main := await start_game()
	await remove_zombies(main)
	var panel := main.note_panel.get_node(^"Safe/Panel") as Control
	var screen := main.get_viewport().get_visible_rect()
	for touch_mode: bool in [false, true]:
		main.set_touch_mode(touch_mode)
		for locale: String in ["en", "mn"]:
			TranslationServer.set_locale(locale)
			for note: Note in main.district.find_children("*", "Note", true, false):
				main.player.global_position = note.global_position
				main.note_panel.close()
				main.note_panel.show_note(note)
				await get_tree().process_frame
				await get_tree().process_frame
				check(screen.encloses(panel.get_global_rect()), "%s in %s, touch %s: %s in %s" % [note.text_key, locale, touch_mode, panel.get_global_rect(), screen])
	TranslationServer.set_locale("en")
	check((main.note_panel.get_node(^"Safe/Panel/Box/Close") as Control).size.y >= 40.0, "a finger can hit the button")


# --- vehicles -------------------------------------------------------------------------------------------

func test_some_cars_wake_the_street() -> void:
	var main := await start_game()
	await remove_zombies(main)
	var alarms := main.district.find_children("*", "CarAlarm", true, false)
	check(alarms.size() >= 7, "%d vehicles with a battery" % alarms.size())
	var armed := 0
	for world in 60:
		SandboxSettings.active.world_seed = world
		armed += alarms.filter(func(alarm: CarAlarm) -> bool: return alarm.is_armed()).size()
	check_near(armed / float(alarms.size() * 60), CarAlarm.SHARE, 0.07, "share that still works")
	for world in 60:
		SandboxSettings.active.world_seed = world
		if (alarms[0] as CarAlarm).is_armed() and not (alarms[1] as CarAlarm).is_armed():
			break
	var loud := (alarms[0] as Node).get_parent().get_node(^"Container") as LootContainer
	var silent := (alarms[1] as Node).get_parent().get_node(^"Container") as LootContainer
	main.player.global_position = silent.global_position
	silent.interact(main.player)
	await seconds(0.2)
	check(not (alarms[1] as CarAlarm).is_sounding(), "a dead battery keeps quiet")
	main.player.global_position = loud.global_position
	_noises.clear()
	loud.interact(main.player)
	await seconds(2.0)
	check((alarms[0] as CarAlarm).is_sounding() and _noises.count(28.0) >= 2, "the horn goes: %s" % [_noises])
	await seconds(CarAlarm.BLASTS * CarAlarm.GAP_SECONDS)
	check(not (alarms[0] as CarAlarm).is_sounding(), "until the battery is empty")
	_noises.clear()
	loud.interact(main.player)
	await seconds(1.0)
	check(not _noises.has(28.0), "and never again")


# --- ground and ways ----------------------------------------------------------------------------------------

func test_deep_snow_slows_everybody() -> void:
	var main := await start_game()
	await remove_zombies(main)
	var player := main.player
	var speeds := {}
	var costs := {}
	for case: Array in [["snow", Vector2(4.0, 10.6)], ["deep_snow", Vector2(4.5, 1.4)]]:
		put(player, case[1])
		player.stamina.current = 100.0
		key(KEY_SHIFT, true)
		key(KEY_D, true)                       # both together: along the wall of the block
		key(KEY_S, true)
		await seconds(0.5)
		check(District.floor_at(player).id == StringName(case[0]), "running on %s" % District.floor_at(player).id)
		speeds[case[0]] = player.ground_velocity.length()
		var before := player.stamina.current
		await seconds(0.4)
		costs[case[0]] = before - player.stamina.current
		key(KEY_D, false)
		key(KEY_S, false)
		key(KEY_SHIFT, false)
		await seconds(0.4)
	var factor := FloorType.find(&"deep_snow").speed_factor
	check(factor < 0.8, "deep snow is a decision")
	check_near(speeds.deep_snow / speeds.snow, factor, 0.03, "share of the speed")
	check_near(costs.deep_snow / costs.snow, 1.0 / factor, 0.1, "and more effort")
	var zombie := main.spawn_zombie(Iso.tile_to_screen(Vector2(9.0, 1.4)), ZombieConfig.find(&"walker"))
	put(player, Vector2(4.5, 1.4))
	zombie.perception.alert(player.global_position)
	zombie.change_state(&"chase")
	await seconds(1.0)
	check_near(zombie.ground_velocity.length(), zombie.config.chase_speed * factor, 0.25, "the dead wade, too")


func test_shortcuts_through_the_fences() -> void:
	var main := await start_game()
	var map := main.player.get_world_2d().navigation_map
	for way: Array in [["from yard to yard", Vector2(10.2, 32.5), Vector2(12.4, 32.5), 4.0], ["from the street", Vector2(15.5, 25.2), Vector2(15.5, 26.8), 4.0], ["into the third yard", Vector2(29.2, 35.5), Vector2(30.8, 35.5), 4.0]]:
		var path := NavigationServer2D.map_get_path(map, Iso.tile_to_screen(way[1]), Iso.tile_to_screen(way[2]), true)
		var length := 0.0
		for i in range(1, path.size()):
			length += Iso.distance(path[i - 1], path[i])
		check(path.size() > 1 and length < way[3], "%s: %.1f m" % [way[0], length])


func test_waiting_for_the_bus() -> void:
	var main := await start_game()
	await remove_zombies(main)
	var map := main.player.get_world_2d().navigation_map
	var seat := Iso.tile_to_screen(Vector2(16.4, 17.75))
	check(Iso.distance(NavigationServer2D.map_get_closest_point(map, seat), seat) < 0.4, "one can walk in under the roof")


## Seen from outside, a closed ger hides who is in it. Its picture is one sprite, so sorting
## by position alone would draw them on top of the tent.
func test_nobody_is_drawn_on_top_of_a_closed_ger() -> void:
	var main := await start_game()
	await remove_zombies(main)
	var middle := Vector2(33.8, 35.4)
	var zombie := main.spawn_zombie(Iso.tile_to_screen(middle + Vector2(0.65, 0.35)), ZombieConfig.find(&"walker"))
	var dead := main.spawn_zombie(Iso.tile_to_screen(middle + Vector2(0.6, -0.2)), ZombieConfig.find(&"walker"))
	dead.health.take_damage(10000.0)
	put(main.player, Vector2(37.0, 36.0))
	await seconds(1.0)
	var corpse := get_tree().get_first_node_in_group(&"corpses") as Corpse
	put(main.player, middle + Vector2(-0.4, 0.0))
	await seconds(1.0)
	check(zombie.visible and corpse.visible, "inside one sees them")
	put(main.player, Vector2(37.0, 36.0))
	await seconds(1.0)
	check(not zombie.visible and not corpse.visible, "outside one does not")
	put(zombie, Vector2(36.6, 34.4))
	await seconds(1.0)
	check(zombie.visible, "until it comes out")


func test_rooms_cut_out_of_other_rooms() -> void:
	var main := await start_game()
	var block := District.building_at(_door("apartment_block@3.00,4.00/door@6.00,2.00")) as Building
	var climate := block.get_climate()
	var room := func(tile: Vector2) -> int: return climate.get_room(block.global_position + Iso.tile_to_screen(tile))
	check(room.call(Vector2(4.5, 5.5)) == 7 and room.call(Vector2(11.5, 3.5)) == 8 and room.call(Vector2(7.5, 0.5)) == 9, "the new rooms")
	check(room.call(Vector2(2.5, 4.5)) == 1 and room.call(Vector2(9.5, 4.5)) == 4 and room.call(Vector2(7.5, 4.5)) == 0, "the old ones keep their numbers")
	var total := 0.0
	for area in climate.areas:
		total += area
	check_near(total, 84.0, 0.01, "every tile belongs to one room")
	check(climate.areas[1] == 16.0 and climate.areas[7] == 2.0, "what is cut out is missing elsewhere")
	assert(main != null)
