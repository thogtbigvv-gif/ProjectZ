class_name TestSuite
extends Node
## Minimal test base: every method called test_* runs in order, with before_each()
## and after_each() around it. No add-on needed.

var failures := PackedStringArray()
var checks := 0
var current := ""

var _finger_at: Dictionary[int, Vector2] = {}


func before_each() -> void:
	pass


func after_each() -> void:
	for child in get_children():
		child.queue_free()
	SaveFile.delete()
	Sounds.stop_all()
	Sounds.listener = null
	release_all_input()
	get_tree().paused = false
	await get_tree().process_frame
	await get_tree().physics_frame


func check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures.append("%s: %s" % [current, message])


func check_near(value: float, expected: float, tolerance: float, message: String) -> void:
	check(absf(value - expected) <= tolerance, "%s (got %.3f, expected %.3f +/- %.3f)" % [message, value, expected, tolerance])


func seconds(duration: float) -> void:
	for _i in ceili(duration * Engine.physics_ticks_per_second):
		await get_tree().physics_frame


## Waits until `condition` holds. Returns the seconds it took, or -1 on timeout.
func wait_for(condition: Callable, timeout: float) -> float:
	for i in ceili(timeout * Engine.physics_ticks_per_second):
		if condition.call():
			return i / float(Engine.physics_ticks_per_second)
		await get_tree().physics_frame
	return -1.0


# --- real input events ------------------------------------------------------------

func key(code: Key, down: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = down
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func tap_key(code: Key) -> void:
	key(code, true)
	await get_tree().physics_frame
	key(code, false)
	await get_tree().physics_frame


## `at` is in UI units; the event is sent in window pixels like the OS would.
func touch(index: int, at: Vector2, down: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.index = index
	event.position = get_viewport().get_stretch_transform() * at
	event.pressed = down
	_finger_at[index] = event.position
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func drag(index: int, at: Vector2) -> void:
	var event := InputEventScreenDrag.new()
	event.index = index
	event.position = get_viewport().get_stretch_transform() * at
	event.relative = event.position - _finger_at.get(index, event.position)
	_finger_at[index] = event.position
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func release_all_input() -> void:
	for action in InputMap.get_actions():
		if Input.is_action_pressed(action):
			Input.action_release(action)


# --- world builders ------------------------------------------------------------------

## Without the prologue, and with a sister who needs nothing, unless `with_story`.
func start_game(with_story := false) -> Main:
	var main := (load("res://main/main.tscn") as PackedScene).instantiate() as Main
	main.has_story = with_story
	main.first_settings = SandboxSettings.active       # a known world
	add_child(main)
	await get_tree().physics_frame
	# The navigation map is built on a worker thread, which needs real time while the
	# tests run faster than that.
	var map := main.player.get_world_2d().navigation_map
	var deadline := Time.get_ticks_msec() + 5000
	while not PathFollower.is_map_ready(map) and Time.get_ticks_msec() < deadline:
		await get_tree().physics_frame
	return main


## With everything the story brings: the prologue has been read, and nobody is outside.
func start_story() -> Main:
	var main := await start_game(true)
	await wait_for(func() -> bool: return main.card.visible, 1.0)
	main.card.close()
	await remove_zombies(main)
	return main


func remove_zombies(main: Main) -> void:
	for zombie in get_tree().get_nodes_in_group(&"zombies"):
		zombie.queue_free()
	await get_tree().physics_frame
	assert(main != null)


func put(body: Node2D, tile: Vector2) -> void:
	body.global_position = Iso.tile_to_screen(tile)
	body.reset_physics_interpolation()


func add_player(at := Vector2.ZERO) -> Player:
	var player := (load("res://entities/player/player.tscn") as PackedScene).instantiate() as Player
	player.position = at
	add_child(player)
	return player


func add_zombie(at: Vector2, look: Vector2, parent: Node = self) -> Zombie:
	var zombie := (load("res://entities/zombie/zombie.tscn") as PackedScene).instantiate() as Zombie
	zombie.position = at
	parent.add_child(zombie)
	zombie.face(look)
	return zombie


func add_wall(points: PackedVector2Array, layers := CollisionLayers.WORLD | CollisionLayers.SIGHT) -> StaticBody2D:
	var body := StaticBody2D.new()
	body.collision_layer = layers
	var shape := CollisionPolygon2D.new()
	shape.polygon = points
	body.add_child(shape)
	add_child(body)
	return body
