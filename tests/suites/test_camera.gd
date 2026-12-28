extends TestSuite

const WINDOWS: Array[Vector2i] = [
	Vector2i(1280, 720), Vector2i(1920, 1080), Vector2i(2560, 1440), Vector2i(1366, 768), Vector2i(1024, 768),
	Vector2i(1600, 720), Vector2i(2400, 1080), Vector2i(2560, 1080), Vector2i(2000, 1200)]


func after_each() -> void:
	get_window().size = Vector2i(1280, 720)
	await super()


func test_follows_smoothly_and_settles() -> void:
	var main := await start_game()
	await remove_zombies(main)
	key(KEY_D, true)
	var worst_jump := 0.0
	var previous := main.camera.global_position
	for _i in 90:
		await get_tree().physics_frame
		worst_jump = maxf(worst_jump, main.camera.global_position.distance_to(previous))
		previous = main.camera.global_position
	check(worst_jump < 3.0, "camera jumped %.2f px in a frame" % worst_jump)
	check(main.camera.global_position.distance_to(main.player.global_position) < 40.0, "camera fell behind")
	key(KEY_D, false)
	await seconds(3.0)
	check(main.camera.global_position.distance_to(main.player.global_position) < 1.0, "camera settles on the player")


func test_bounds_never_show_the_edge_of_the_world() -> void:
	var main := await start_game()
	await remove_zombies(main)
	var ground := main.district.get_node(^"Ground") as TileMapLayer
	for window_size in WINDOWS:
		get_window().size = window_size
		await get_tree().process_frame
		await get_tree().process_frame
		while main.camera.logical_zoom > main.camera.min_zoom:
			var before := main.camera.logical_zoom
			main.camera.step_zoom(-1)
			if is_equal_approx(before, main.camera.logical_zoom):
				break
		for corner: Vector2 in [Vector2(0.5, 0.5), Vector2(39.5, 0.5), Vector2(39.5, 39.5), Vector2(0.5, 39.5)]:
			put(main.player, corner)
			main.camera.snap_to_target()
			var half := get_viewport().get_visible_rect().size * 0.5 / main.camera.zoom
			for sx: float in [-1, 1]:
				for sy: float in [-1, 1]:
					var point := main.camera.global_position + half * Vector2(sx, sy)
					var cell := Vector2i(Iso.screen_to_tile(point).floor())
					check(ground.get_cell_source_id(cell) >= 0, "void visible at %s, player %s, zoom %.2f" % [window_size, corner, main.camera.logical_zoom])
		while main.camera.logical_zoom < 0.99:
			main.camera.step_zoom(1)


func test_zoom_is_pixel_perfect_at_every_resolution() -> void:
	var main := await start_game()
	for window_size in WINDOWS:
		get_window().size = window_size
		await get_tree().process_frame
		await get_tree().process_frame
		var stretch := get_viewport().get_stretch_transform().get_scale().x
		check(stretch > 0.9, "stretch is wrong at %s: %f" % [window_size, stretch])
		for direction: int in [1, 1, 1, 1, 1, 1, 1, -1, -1, -1, -1, -1, -1, -1, -1, -1]:
			main.camera.step_zoom(direction)
			var pixels := main.camera.zoom.x * stretch
			check_near(pixels, roundf(pixels), 0.001, "art pixels are whole at %s" % window_size)
			check(main.camera.logical_zoom >= main.camera.min_zoom - 0.01 and main.camera.logical_zoom <= main.camera.max_zoom + 0.01, "zoom limits")


func test_character_is_a_sensible_size_on_screen() -> void:
	var main := await start_game()
	for window_size in WINDOWS:
		get_window().size = window_size
		await get_tree().process_frame
		await get_tree().process_frame
		var share := 48.0 * main.camera.zoom.y / get_viewport().get_visible_rect().size.y
		check(share > 0.09 and share < 0.17, "character covers %.0f%% of the height at %s" % [share * 100, window_size])


func test_mouse_wheel_zooms() -> void:
	var main := await start_game()
	var before := main.camera.zoom.x
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_WHEEL_UP
	event.pressed = true
	Input.parse_input_event(event)
	Input.flush_buffered_events()
	await get_tree().process_frame
	check(main.camera.zoom.x > before, "wheel up zooms in")
