extends Node
## Films the survivor in the real game while keys are pressed, and saves strips of pictures:
## the only way to judge a movement without sitting in front of it.
##
##   godot --path . --rendering-driver opengl3 --fixed-fps 60 --resolution 640x360 tests/film.tscn -- --out=/tmp/films [--only=walk,axe] [--every=2]

## Each step: [ticks to wait before it, key or method of the player, pressed or argument].
const FILMS := {
	walk = {steps = [[4, KEY_D, true], [50, KEY_D, false]], ticks = 84},
	run = {steps = [[2, KEY_SHIFT, true], [2, KEY_D, true], [64, KEY_D, false]], ticks = 104, every = 5},
	run_back = {steps = [[0, KEY_SHIFT, true], [0, KEY_D, true], [50, KEY_D, false], [0, KEY_A, true]], from = 44, ticks = 100, every = 3},
	turn = {steps = [[0, KEY_D, true], [30, KEY_D, false], [0, KEY_S, true], [24, KEY_S, false], [0, KEY_A, true], [24, KEY_W, true]], from = 24, ticks = 110},
	crouch = {steps = [[4, KEY_C, true], [2, KEY_C, false], [24, KEY_D, true], [60, KEY_D, false], [6, KEY_C, true]], ticks = 116, every = 5},
	dodge = {steps = [[0, KEY_D, true], [24, KEY_CTRL, true]], from = 18, ticks = 64, every = 2},
	backstep = {steps = [[0, &"try_attack", Vector2.RIGHT], [44, KEY_CTRL, true]], from = 40, ticks = 84, every = 2},
	sidestep = {steps = [[0, &"try_attack", Vector2.RIGHT], [40, KEY_S, true], [4, KEY_CTRL, true], [10, KEY_S, false]], from = 40, ticks = 84, every = 2},
	punch = {steps = [[4, &"try_attack", Vector2.RIGHT], [16, &"try_attack", Vector2.RIGHT]], enemy = Vector2(0.85, 0), ticks = 76, every = 3},
	knife = {weapon = &"kitchen_knife", steps = [[4, &"try_attack", Vector2.RIGHT]], enemy = Vector2(0.9, 0), ticks = 60, every = 3},
	hammer = {weapon = &"hammer", steps = [[4, &"try_attack", Vector2.RIGHT]], enemy = Vector2(0.9, 0), ticks = 60, every = 3},
	pipe = {weapon = &"steel_pipe", steps = [[4, &"try_attack", Vector2.RIGHT]], enemy = Vector2(1.0, 0), ticks = 72, every = 3},
	hammer_learned = {weapon = &"hammer", fight = 3, steps = [[4, &"try_attack", Vector2.RIGHT], [18, &"try_attack", Vector2.RIGHT], [20, &"try_attack", Vector2.RIGHT]], enemy = Vector2(0.9, 0), ticks = 90, every = 3},
	pipe_learned = {weapon = &"steel_pipe", fight = 3, steps = [[4, &"try_attack", Vector2.RIGHT], [22, &"try_attack", Vector2.RIGHT], [24, &"try_attack", Vector2.RIGHT]], enemy = Vector2(1.0, 0), ticks = 105, every = 3},
	knife_learned = {weapon = &"kitchen_knife", fight = 3, steps = [[4, &"try_attack", Vector2.DOWN], [12, &"try_attack", Vector2.DOWN], [14, &"try_attack", Vector2.DOWN]], enemy = Vector2(0, 0.9), ticks = 70, every = 2},
	punch_learned = {fight = 3, steps = [[4, &"try_attack", Vector2.RIGHT], [12, &"try_attack", Vector2.RIGHT], [17, &"try_attack", Vector2.RIGHT]], enemy = Vector2(0.85, 0), ticks = 90, every = 3},
	axe = {weapon = &"axe", steps = [[4, &"try_attack", Vector2.DOWN]], enemy = Vector2(0, 1.0), ticks = 90, every = 4},
	hurt = {steps = [[4, &"receive_hit", 10.0]], enemy = Vector2(0.8, 0), ticks = 50, every = 3},
	shove = {steps = [[4, &"try_shove", Vector2.RIGHT]], enemy = Vector2(0.9, 0), ticks = 50, every = 3},
	snow = {tile = Vector2(20.6, 3.6), steps = [[0, KEY_D, true], [54, KEY_D, false], [0, KEY_W, true], [50, KEY_W, false], [0, KEY_A, true], [0, KEY_SHIFT, true], [60, KEY_A, false]], from = 20, ticks = 170, every = 4},
	open_door = {tile = Vector2(9.5, 11.0), steps = [[0, KEY_W, true], [3, KEY_W, false], [20, KEY_E, true], [4, KEY_E, false], [50, KEY_W, true], [0, KEY_D, true], [40, KEY_W, false], [0, KEY_D, false], [0, KEY_E, true]], from = 20, ticks = 176, every = 4},
	search = {tile = Vector2(3.9, 5.6), steps = [[0, KEY_W, true], [4, KEY_W, false], [20, KEY_E, true], [4, KEY_E, false]], from = 20, ticks = 110, every = 3},
	look_out = {tile = Vector2(10.5, 4.9), steps = [[0, KEY_W, true], [0, KEY_D, true], [4, KEY_W, false], [0, KEY_D, false], [20, KEY_E, true], [4, KEY_E, false], [70, KEY_S, true]], from = 20, ticks = 120, every = 5},
	look_in = {tile = Vector2(15.5, 10.6), steps = [[0, KEY_W, true], [0, KEY_D, true], [4, KEY_W, false], [0, KEY_D, false], [20, KEY_E, true], [4, KEY_E, false], [70, KEY_S, true]], from = 20, ticks = 120, every = 5},
	pick_up = {steps = [[0, &"drop", &"bandage"], [10, KEY_E, true]], ticks = 60, every = 3},
	pick_up_low = {steps = [[0, &"drop", &"bandage"], [0, KEY_C, true], [30, KEY_E, true]], from = 24, ticks = 84, every = 3},
	pry = {weapon = &"crowbar", tile = Vector2(29.5, 12.6), steps = [[0, KEY_W, true], [0, KEY_D, true], [4, KEY_W, false], [0, KEY_D, false], [20, KEY_E, true]], from = 20, ticks = 260, every = 8},
	tend_stove = {tile = Vector2(46.05, 31.2), steps = [[0, KEY_W, true], [0, KEY_D, true], [4, KEY_W, false], [0, KEY_D, false], [20, KEY_E, true]], from = 20, ticks = 60, every = 4},
	sleep = {tile = Vector2(4.6, 8.7), steps = [[4, &"rest", true], [70, KEY_S, true]], ticks = 110, every = 4},
	sit = {tile = Vector2(8.0, 12.1), steps = [[4, &"rest", false], [60, KEY_S, true]], ticks = 100, every = 4},
	eat = {steps = [[10, &"use", &"canned_beef"]], ticks = 170, every = 6},
	drink = {steps = [[10, &"use", &"water_bottle"]], ticks = 130, every = 5},
	treat = {weapon = &"crowbar", steps = [[10, &"use", &"bandage"]], ticks = 150, every = 5},
	eat_low = {steps = [[0, KEY_C, true], [30, &"use", &"chocolate"]], from = 20, ticks = 150, every = 5},
	death = {steps = [[4, &"receive_hit", 200.0]], enemy = Vector2(0.8, 0), ticks = 90, every = 5},
	dressed = {wear = DRESSED, steps = [[0, KEY_S, true], [30, KEY_S, false], [0, KEY_D, true], [30, KEY_D, false], [0, KEY_W, true], [30, KEY_W, false], [0, KEY_A, true], [0, KEY_SHIFT, true]], from = 6, ticks = 126, every = 3},
	dressed_sleep = {wear = DRESSED, tile = Vector2(4.6, 8.7), steps = [[4, &"rest", true], [70, KEY_S, true]], ticks = 110, every = 4},
	limp = {health = 20.0, wear = [&"rucksack"], steps = [[20, KEY_D, true], [70, KEY_D, false]], ticks = 116, every = 3},
	winded = {breath = 0.0, wear = [&"rucksack"], steps = [[0, KEY_D, true], [30, KEY_D, false]], ticks = 150, every = 5},
	weary = {rest = 20.0, steps = [[2, KEY_D, true], [40, KEY_D, false]], ticks = 116, every = 4},
	bandage = {health = 45.0, wear = [&"leather_jacket", &"hard_hat"], steps = [[10, &"use", &"bandage"], [150, KEY_S, true]], ticks = 200, every = 7},
}
const DRESSED: Array[StringName] = [&"hiking_pack", &"winter_deel", &"fur_hat", &"crowbar"]
const TILE := Vector2(20.0, 20.0)
const PICTURE := Vector2i(120, 100)
const COLUMNS := 10

## A picture every so many ticks, for all films; 0 for what each film says.
var _every := 0


func _ready() -> void:
	var out := "user://films"
	var only := PackedStringArray()
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--out="):
			out = argument.trim_prefix("--out=")
		elif argument.begins_with("--only="):
			only = argument.trim_prefix("--only=").split(",")
		elif argument.begins_with("--every="):
			_every = argument.trim_prefix("--every=").to_int()
	SaveFile.directory = out.path_join("saves")
	DeviceSettings.path = out.path_join("settings.cfg")
	SaveFile.delete()
	DirAccess.make_dir_recursive_absolute(out)
	var main := (load("res://main/main.tscn") as PackedScene).instantiate() as Main
	main.first_settings = SandboxSettings.new()
	add_child(main)
	await _ticks(3)
	main.card.close()
	main.story.is_paused = true
	for film: String in FILMS:
		if only.is_empty() or film in only:
			await _shoot(main, FILMS[film], "%s/%s.png" % [out, film])
	get_tree().quit()


func _shoot(main: Main, film: Dictionary, path: String) -> void:
	var player := main.player
	for zombie in get_tree().get_nodes_in_group(&"zombies"):
		zombie.queue_free()
	RenderingServer.render_loop_enabled = false
	player.inventory.load_dict({})
	if film.has("fight"):
		player.deeds.add(&"taught_fight", Skill.POINTS[film.fight - 1])
	if film.has("weapon"):
		player.inventory.grid.add(ItemDatabase.make(film.weapon))
		player.inventory.equip(player.inventory.grid.stacks[0])
	for id: StringName in film.get("wear", []):
		player.inventory.grid.add(ItemDatabase.make(id))
		player.inventory.equip(player.inventory.grid.stacks[0])
	player.health.restore(film.get("health", 100.0))
	player.injuries.restore(film.has("health"), false)
	player.rest.set_value(film.get("rest", 100.0))
	player.stamina.restore(100.0, false)
	player.set_crouching(false)
	player.global_position = Iso.tile_to_screen(film.get("tile", TILE))
	player.motion.stop()
	player.face(Vector2.RIGHT)
	await _ticks(240)                                       # hands down, breath back
	player.global_position = Iso.tile_to_screen(film.get("tile", TILE))
	player.reset_physics_interpolation()
	main.camera.snap_to_target()
	player.stamina.restore(film.get("breath", 100.0), film.has("breath"))
	var enemy: Zombie = null
	if film.has("enemy"):
		enemy = (load("res://entities/zombie/zombie.tscn") as PackedScene).instantiate() as Zombie
		enemy.position = player.position + Iso.to_screen(film.enemy)
		player.get_parent().add_child(enemy)
	var pictures: Array[Image] = []
	var held: Array[Key] = []
	var steps: Array = film.steps.duplicate()
	var wait: int = steps[0][0]
	for tick: int in film.ticks:
		while not steps.is_empty() and wait <= 0:
			var step: Array = steps.pop_front()
			if step[1] is int:
				_press(step[1], step[2])
				held.append(step[1])
			elif step[1] == &"receive_hit":
				player.receive_hit(step[2], enemy)
			elif step[1] == &"drop":
				main.item_drops.drop(ItemDatabase.make(step[2]), player.global_position + Iso.to_screen(Vector2(0.9, 0.2)))
			elif step[1] == &"use":
				player.inventory.grid.add(ItemDatabase.make(step[2]))
				player.item_use.start(player.inventory.grid.stacks[-1], player.inventory.grid)
			elif step[1] == &"rest":
				_rest(player, step[2])
			else:
				player.call(step[1], step[2])
			wait = steps[0][0] if not steps.is_empty() else 0
		wait -= 1
		await get_tree().physics_frame
		if tick >= int(film.get("from", 0)) and tick % (_every if _every > 0 else int(film.get("every", 4))) == 0:
			RenderingServer.render_loop_enabled = true
			await RenderingServer.frame_post_draw
			RenderingServer.render_loop_enabled = false
			pictures.append(_cut(player))
	for code in held:
		_press(code, false)
	var strip := Image.create_empty(COLUMNS * PICTURE.x, ceili(pictures.size() / float(COLUMNS)) * PICTURE.y, false, Image.FORMAT_RGB8)
	for i in pictures.size():
		strip.blit_rect(pictures[i], Rect2i(Vector2i.ZERO, PICTURE), Vector2i(i % COLUMNS, i / COLUMNS) * PICTURE)
	strip.save_png(path)
	print("%s: %d pictures" % [path.get_file(), pictures.size()])


## On the nearest bed or bench, whatever speaks against it.
func _rest(player: Player, is_asleep: bool) -> void:
	var best: RestSpot
	for spot: RestSpot in find_children("*", "RestSpot", true, false):
		if best == null or Iso.distance(spot.global_position, player.global_position) < Iso.distance(best.global_position, player.global_position):
			best = spot
	player.rest.set_value(20.0)
	player.sleep._start(SleepComponent.Mode.SLEEP if is_asleep else SleepComponent.Mode.WAIT, best, 600.0)


## The picture around the player.
func _cut(player: Player) -> Image:
	var screen := get_viewport().get_texture().get_image()
	screen.convert(Image.FORMAT_RGB8)
	var at := Vector2i(player.get_global_transform_with_canvas().origin * get_viewport().get_final_transform().get_scale()) - Vector2i(PICTURE.x / 2, PICTURE.y - 30)
	return screen.get_region(Rect2i(at, PICTURE))


func _press(code: Key, down: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = down
	Input.parse_input_event(event)


func _ticks(count: int) -> void:
	for _i in count:
		await get_tree().physics_frame
