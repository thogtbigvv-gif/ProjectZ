extends Node
## Test entry point.
##
##   godot --headless --fixed-fps 60 --path . tests/run_tests.tscn [-- suite suite ...]
##
## Exit code 0 only if every check passed. tests/run.sh also fails on engine errors.

const SUITES := ["project", "iso", "items", "inventory", "player", "moves", "skills", "practice", "footprints", "camera", "zombie", "windows", "combat", "rest", "furniture", "touch", "inventory_screen", "loot", "scavenging", "population", "horde", "renewal", "economy", "interaction", "district", "floors", "events", "condition", "sound", "day_night", "winter", "season", "long_night", "shut_in", "save", "session", "sister", "together", "home", "house", "functions", "knowledge", "crafting", "day_plan", "story", "consistency", "design", "subtitles", "appearance", "performance"]


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	SaveFile.directory = "user://test_saves/%d" % OS.get_process_id()
	DirAccess.make_dir_recursive_absolute(SaveFile.directory)
	DeviceSettings.path = SaveFile.directory.path_join("settings.cfg")
	var wanted := Array(OS.get_cmdline_user_args())
	var only := wanted.filter(func(word: String) -> bool: return word.begins_with("test_"))      # single tests of them
	wanted = wanted.filter(func(word: String) -> bool: return word not in only)
	var failed := 0
	var total := 0
	for suite_name: String in SUITES:
		if not wanted.is_empty() and suite_name not in wanted:
			continue
		var script := load("res://tests/suites/test_%s.gd" % suite_name) as GDScript
		if script == null or not script.can_instantiate():
			print("RESULT: suite %s does not compile" % suite_name)
			get_tree().quit(1)
			return
		var suite := script.new() as TestSuite
		suite.name = suite_name
		add_child(suite)
		for method in suite.get_method_list():
			var method_name: String = method.name
			if not method_name.begins_with("test_") or not only.is_empty() and method_name not in only:
				continue
			var before := suite.failures.size()
			suite.current = method_name
			await suite.before_each()
			await suite.call(method_name)
			await suite.after_each()
			var ok := suite.failures.size() == before
			print("  %s  %s.%s" % ["pass" if ok else "FAIL", suite_name, method_name])
			for i in range(before, suite.failures.size()):
				print("        ", suite.failures[i])
		failed += suite.failures.size()
		total += suite.checks
		suite.queue_free()
		await get_tree().process_frame
	SaveFile.delete()
	DirAccess.remove_absolute(DeviceSettings.path)
	DirAccess.remove_absolute(SaveFile.directory)
	for player: AudioStreamPlayer in Sounds.find_children("*", "AudioStreamPlayer", true, false):
		player.stop()
	await get_tree().process_frame
	OS.delay_msec(120)                  # the sound thread lets go of what was still playing
	await get_tree().process_frame
	print("RESULT: %d checks, %d failed" % [total, failed])
	get_tree().quit(1 if failed > 0 or total == 0 else 0)
