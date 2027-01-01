extends TestSuite
## Static checks: does everything load, is every reference and mapping complete?


func _files(dir: String, extensions: PackedStringArray, into: PackedStringArray) -> void:
	for sub in DirAccess.get_directories_at(dir):
		if not sub.begins_with(".") and sub not in ["build", "android"]:
			_files(dir.path_join(sub), extensions, into)
	for file in DirAccess.get_files_at(dir):
		if file.get_extension() in extensions:
			into.append(dir.path_join(file))


func test_every_script_compiles() -> void:
	var paths := PackedStringArray()
	_files("res://", ["gd"], paths)
	for path in paths:
		var script := load(path) as GDScript
		check(script != null and (script.can_instantiate() or script.is_abstract()), path + " does not compile")
	check(paths.size() > 30, "scripts were found")


func test_every_scene_and_resource_loads() -> void:
	var paths := PackedStringArray()
	_files("res://", ["tscn", "tres"], paths)
	for path in paths:
		for dependency in ResourceLoader.get_dependencies(path):
			var target := dependency.get_slice("::", dependency.get_slice_count("::") - 1)
			check(ResourceLoader.exists(target), "%s -> missing %s" % [path, target])
		var resource := load(path)
		check(resource != null, path + " does not load")
		if resource is PackedScene and "/tests/" not in path and "/bake/" not in path:
			var node := (resource as PackedScene).instantiate()
			check(node != null, path + " does not instantiate")
			node.free()


func test_input_map_is_complete() -> void:
	var expected := {
		move_left = [KEY_A, KEY_LEFT], move_right = [KEY_D, KEY_RIGHT], move_up = [KEY_W, KEY_UP], move_down = [KEY_S, KEY_DOWN],
		run = [KEY_SHIFT], attack = [KEY_SPACE], interact = [KEY_E], inventory = [KEY_I], pause = [KEY_ESCAPE], debug_overlay = [KEY_F3],
		zoom_in = [KEY_EQUAL], zoom_out = [KEY_MINUS]}
	for action: String in expected:
		check(InputMap.has_action(action), "action missing: " + action)
		for code: Key in expected[action]:
			var event := InputEventKey.new()
			event.physical_keycode = code
			event.pressed = true
			check(InputMap.event_is_action(event, action), "%s is not bound to %s" % [OS.get_keycode_string(code), action])
	for pair: Array in [["attack", MOUSE_BUTTON_LEFT], ["zoom_in", MOUSE_BUTTON_WHEEL_UP], ["zoom_out", MOUSE_BUTTON_WHEEL_DOWN]]:
		var event := InputEventMouseButton.new()
		event.button_index = pair[1]
		event.pressed = true
		check(InputMap.event_is_action(event, pair[0]), "mouse button missing for " + pair[0])


func test_character_sheets_cover_all_directions() -> void:
	var needed := {
		survivor = ["idle", "walk", "run", "shove", "hurt", "death"],
		walker = ["idle", "walk", "chase", "attack", "stagger"]}
	for character: String in needed:
		var frames := load("res://assets/prototype/characters/%s/%s_frames.tres" % [character, character]) as SpriteFrames
		for action: String in needed[character]:
			for suffix in Facing.SUFFIXES:
				var animation := "%s_%s" % [action, suffix]
				check(frames.has_animation(animation) and frames.get_frame_count(animation) >= 3, "%s lacks %s" % [character, animation])


func test_translations_are_complete() -> void:
	var font := load("res://assets/fonts/RobotoCondensed-Medium.ttf") as FontFile
	for table: String in ["ui", "items"]:
		var file := FileAccess.open("res://locale/%s.csv" % table, FileAccess.READ)
		if file == null:
			return                      # stripped from exports
		file.get_csv_line()
		while not file.eof_reached():
			var row := file.get_csv_line()
			if row.size() < 3:
				continue
			for i in [1, 2]:
				check(not row[i].is_empty(), "empty translation for " + row[0])
				for character in row[i]:
					check(font.has_char(character.unicode_at(0)), "font lacks '%s' in %s" % [character, row[0]])
	TranslationServer.set_locale("mn")
	check(tr("ACTION_OPEN_DOOR") == "Хаалга нээх", "Mongolian translation is not active")
	TranslationServer.set_locale("en")
	check(tr("ACTION_OPEN_DOOR") == "Open door", "English translation is not active")
