extends TestSuite
## Drives the on-screen controls with real multi-touch events.

## name -> [window pixels, safe area in window pixels (empty = whole window), dpi]
const DEVICES := {
	"16:9 720p": [Vector2i(1280, 720), Rect2i(), 294],
	"16:9 1080p": [Vector2i(1920, 1080), Rect2i(), 401],
	"20:9 budget phone": [Vector2i(1600, 720), Rect2i(64, 0, 1536, 720), 270],
	"19.5:9 with notch": [Vector2i(2340, 1080), Rect2i(96, 0, 2148, 1060), 416],
	"20:9 1080p": [Vector2i(2400, 1080), Rect2i(110, 0, 2180, 1080), 409],
	"21:9 1440p": [Vector2i(3360, 1440), Rect2i(120, 0, 3120, 1440), 550],
	"16:10 tablet": [Vector2i(2000, 1200), Rect2i(), 224],
	"4:3 tablet": [Vector2i(2048, 1536), Rect2i(), 264],
}

var main: Main


func before_each() -> void:
	main = await start_game()
	await remove_zombies(main)
	main.set_touch_mode(true)
	await get_tree().process_frame


func after_each() -> void:
	ScreenArea.override_safe_px = Rect2i()
	get_window().size = Vector2i(1280, 720)
	await super()


func _control(node_name: String) -> Control:
	return main.touch_controls.get_node("Safe/" + node_name) as Control


func _centre(node_name: String) -> Vector2:
	return _control(node_name).get_global_rect().get_center()


func test_joystick_direction_matches_the_thumb() -> void:
	var start := _centre("Joystick")
	for degrees in range(0, 360, 45):
		put(main.player, Vector2(20, 20.6))
		var thumb := Vector2.from_angle(deg_to_rad(degrees))
		touch(0, start, true)
		drag(0, start + thumb * 45.0)
		await seconds(0.3)
		var from := main.player.global_position
		await seconds(0.3)
		var moved := main.player.global_position - from
		check(absf(angle_difference(moved.angle(), thumb.angle())) < 0.03, "thumb at %d deg moves at %d deg on screen" % [degrees, roundi(rad_to_deg(moved.angle()))])
		check_near(Iso.to_ground(moved).length() / 0.3, main.player.config.walk_speed, 0.08, "full tilt walks at full speed (%d deg)" % degrees)
		touch(0, start + thumb * 45.0, false)
		await seconds(0.3)
		check(main.player.ground_velocity.length() < 0.01, "releasing stops the player")


func test_joystick_is_analogue_with_a_dead_zone() -> void:
	put(main.player, Vector2(20, 20.6))
	var start := _centre("Joystick")
	touch(0, start, true)
	drag(0, start + Vector2(4, 0))
	await seconds(0.3)
	check(main.player.ground_velocity.length() < 0.01, "tiny wobble does nothing")
	drag(0, start + Vector2(24, 0))
	await seconds(0.4)
	var speed := main.player.ground_velocity.length()
	check(speed > 0.4 and speed < 1.3, "half tilt walks slowly (%.2f m/s)" % speed)
	touch(0, start, false)


func test_move_run_and_shove_with_three_fingers() -> void:
	put(main.player, Vector2(14, 20.6))
	var stick := _centre("Joystick")
	touch(0, stick, true)
	drag(0, stick + Vector2(45, 0))
	await seconds(0.3)
	touch(1, _centre("Run"), true)
	touch(1, _centre("Run"), false)
	await seconds(0.5)
	check(main.player.is_running, "run toggle works while steering")
	check_near(main.player.ground_velocity.length(), main.player.config.run_speed, 0.1, "running speed by touch")
	touch(2, _centre("Shove"), true)
	await get_tree().physics_frame
	await get_tree().physics_frame
	check(main.player.state == Player.State.SHOVE, "shove works while steering")
	touch(2, _centre("Shove"), false)
	await seconds(0.8)
	check(main.player.is_running, "still running after the shove")
	touch(1, _centre("Run"), true)
	touch(1, _centre("Run"), false)
	await seconds(0.5)
	check(not main.player.is_running and main.player.ground_velocity.length() > 1.0, "second tap returns to walking")
	touch(0, stick, false)
	await seconds(0.4)
	check(main.player.ground_velocity.length() < 0.01, "stops")


func test_interact_button_opens_a_door() -> void:
	put(main.player, Vector2(9.5, 10.7))
	await seconds(0.3)
	check(main.player.interactor.focus != null, "door is in reach")
	touch(0, _centre("Interact"), true)
	await get_tree().physics_frame
	touch(0, _centre("Interact"), false)
	await seconds(0.4)
	var door := main.player.interactor.focus.get_parent() as Door
	check(door.is_open, "door opened by touch")


func test_tapping_the_world_does_not_attack() -> void:
	touch(0, get_viewport().get_visible_rect().size * Vector2(0.55, 0.4), true)
	await get_tree().physics_frame
	await get_tree().physics_frame
	check(main.player.state == Player.State.MOVE, "a tap on the ground triggered a shove")
	touch(0, get_viewport().get_visible_rect().size * Vector2(0.55, 0.4), false)


func test_pinch_zooms() -> void:
	var centre := get_viewport().get_visible_rect().size * Vector2(0.55, 0.35)
	var before := main.camera.zoom.x
	touch(3, centre - Vector2(30, 0), true)
	touch(4, centre + Vector2(30, 0), true)
	drag(3, centre - Vector2(50, 0))
	drag(4, centre + Vector2(50, 0))
	await get_tree().process_frame
	check(main.camera.zoom.x > before, "spreading two fingers zooms in")
	touch(3, centre, false)
	touch(4, centre, false)


## Was "honest about being unfinished" (disabled) until the inventory existed.
func test_inventory_button_opens_the_inventory() -> void:
	check(not (_control("Inventory") as TouchActionButton).disabled, "the inventory exists, so its button must work")
	touch(0, _centre("Inventory"), true)
	await get_tree().physics_frame
	touch(0, _centre("Inventory"), false)
	check(main.inventory_screen.visible, "opened by touch")


func test_pause_button() -> void:
	touch(0, _centre("Pause"), true)
	await get_tree().physics_frame
	check(get_tree().paused and main.menu.visible and not main.touch_controls.visible, "pauses")
	touch(0, _centre("Pause"), false)
	await get_tree().physics_frame
	await get_tree().physics_frame
	check(get_tree().paused, "lifting the finger does not end the pause")
	(main.menu.get_node(^"%Continue") as Button).pressed.emit()
	check(not get_tree().paused and main.touch_controls.visible, "and back")


func test_layout_on_real_device_shapes() -> void:
	var names := ["Joystick", "Attack", "Interact", "Run", "Inventory", "Shove", "Pause", "Crouch", "Dodge"]
	main.touch_controls.set_armed(true)
	for device: String in DEVICES:
		var info: Array = DEVICES[device]
		get_window().size = info[0]
		ScreenArea.override_safe_px = info[1]
		await get_tree().process_frame
		get_viewport().size_changed.emit()
		await get_tree().process_frame
		var full := get_viewport().get_visible_rect()
		var stretch := get_viewport().get_stretch_transform().get_scale().x
		var safe := full if not (info[1] as Rect2i).has_area() else Rect2(Vector2((info[1] as Rect2i).position) / stretch, Vector2((info[1] as Rect2i).size) / stretch)
		for a in names.size():
			var rect := _control(names[a]).get_global_rect()
			check(safe.grow(0.5).encloses(rect), "%s: %s leaves the safe area (%s not in %s)" % [device, names[a], rect, safe])
			for b in range(a + 1, names.size()):
				check(not rect.intersects(_control(names[b]).get_global_rect()), "%s: %s overlaps %s" % [device, names[a], names[b]])
			if names[a] != "Joystick":
				var millimetres := rect.size.x * stretch / float(info[2]) * 25.4
				check(millimetres >= 6.8, "%s: %s is only %.1f mm wide" % [device, names[a], millimetres])
		var bars := (main.hud.get_node(^"%Bars") as Control).get_global_rect()
		check(safe.grow(0.5).encloses(bars), "%s: health bar leaves the safe area" % device)


## In both languages: the longer texts must not push a button off a phone.
func test_the_menus_fit_on_real_device_shapes() -> void:
	check(main.save_game(), "there is something to load, so that every button shows")
	main.player.needs.set_values(5.0, 5.0)
	main.player.rest.set_value(5.0)
	for note: Note in main.district.find_children("*", "Note", true, false):
		main.player.remember_note(note.text_key)
	for locale: String in ["en", "mn"]:
		TranslationServer.set_locale(locale)
		for device: String in DEVICES:
			get_window().size = DEVICES[device][0]
			ScreenArea.override_safe_px = DEVICES[device][1]
			await get_tree().process_frame
			for mode: GameMenu.Mode in [GameMenu.Mode.START, GameMenu.Mode.PAUSED, GameMenu.Mode.DEAD]:
				main.set_paused(true, mode)
				get_viewport().size_changed.emit()
				await get_tree().process_frame
				await get_tree().process_frame
				var safe := (main.menu.get_node(^"Safe") as Control).get_global_rect().grow(0.5)
				var side := main.menu.get_node(^"Side") as Control
				var column := (main.menu.get_node(^"%Column") as Control).get_global_rect()
				check(side.size.x >= column.end.x and side.size.x < column.end.x + 20.0, "%s, %s: the sidebar (%s) is as wide as the menu (%s)" % [locale, device, side.size.x, column])
				for part: Control in [main.menu.get_node(^"%Column"), main.menu.get_node(^"%State")]:
					var needed := Rect2(part.global_position, part.get_combined_minimum_size())
					check(not part.is_visible_in_tree() or safe.encloses(needed) and safe.encloses(part.get_global_rect()),
							"%s, %s, %s: %s does not fit (%s in %s)" % [locale, device, GameMenu.Mode.find_key(mode), part.name, part.get_global_rect(), safe])
				var logo := main.menu.get_node(^"%Logo") as Control
				check(logo.is_visible_in_tree() == (mode == GameMenu.Mode.START), "the logo stands on the title screen only")
				check(not logo.visible or logo.size.y >= 90.0, "%s, %s: the logo gives way, but stays large (%s)" % [locale, device, logo.size])
				if mode == GameMenu.Mode.PAUSED:
					(main.menu.get_node(^"%Notes") as Button).pressed.emit()
					var reader := main.menu.get_node(^"%Reader") as Control
					for _note in main.player.notes_read:
						await get_tree().process_frame
						await get_tree().process_frame
						check(safe.encloses(reader.get_global_rect()), "%s, %s: a note does not fit (%s in %s)" % [locale, device, reader.get_global_rect(), safe])
						(reader.get_node(^"Box/Row/Older") as Button).pressed.emit()
				main.set_paused(false)
	TranslationServer.set_locale("en")
