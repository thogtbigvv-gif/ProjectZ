class_name Main
extends Node
## Runs one session: loads the district, places everybody, wires camera and UI.

@export var district_scene: PackedScene
@export var player_scene: PackedScene
@export var zombie_scene: PackedScene
## What a new survivor has in their pockets: item ID -> number.
@export var starting_kit: Dictionary[StringName, int] = {&"water_bottle": 1, &"boortsog": 2, &"bandage": 1}

var district: District
var player: Player

var _touch_mode := false

@onready var item_drops: ItemDrops = $ItemDrops
@onready var camera: IsoCamera = $Camera
@onready var hud: Hud = $Hud
@onready var touch_controls: TouchControls = $TouchControls
@onready var inventory_screen: InventoryScreen = $InventoryScreen
@onready var notices: Notices = $Notices
@onready var debug: DebugOverlay = $Debug


func _ready() -> void:
	district = district_scene.instantiate() as District
	district.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(district)
	move_child(district, 0)
	item_drops.parent = district.sorted
	_spawn_player()
	_give_starting_kit()
	_spawn_zombies()
	camera.bounds_tiles = district.get_camera_bounds()
	camera.target = player
	camera.snap_to_target()
	debug.player = player
	debug.camera = camera
	hud.bind(player)
	notices.bind(player)
	inventory_screen.bind(player)
	player.inventory.equipment_changed.connect(func(_slot: ItemDefinition.Slot) -> void:
		touch_controls.set_armed(player.melee.get_weapon() != null))
	player.melee.weapon_broke.connect(func(item: ItemDefinition) -> void:
		notices.show_toast(tr("NOTICE_BROKE") % tr(item.name_key)))
	player.container_opened.connect(inventory_screen.open_container)
	inventory_screen.drop_requested.connect(drop_item)
	inventory_screen.notice.connect(notices.show_toast)
	inventory_screen.visibility_toggled.connect(func(is_open: bool) -> void:
		notices.show_progress = not is_open
		_update_touch_controls())
	set_touch_mode(_wants_touch())


func _unhandled_input(event: InputEvent) -> void:
	if not player.is_alive():
		var tapped := event is InputEventScreenTouch and (event as InputEventScreenTouch).pressed
		if hud.is_message_visible() and (tapped or event.is_action_pressed(&"interact")):
			get_viewport().set_input_as_handled()
			restart()
	elif event.is_action_pressed(&"pause"):
		set_paused(not get_tree().paused)
	elif get_tree().paused and event is InputEventScreenTouch and (event as InputEventScreenTouch).pressed:
		set_paused(false)


func _notification(what: int) -> void:
	# Phones: a call or app switch must not cost the player their life.
	if what == NOTIFICATION_APPLICATION_PAUSED and player != null and player.is_alive():
		set_paused(true)
	elif what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if inventory_screen.visible and not get_tree().paused:
			inventory_screen.close()
		elif get_tree().paused:
			get_tree().quit()
		else:
			set_paused(true)


func set_paused(paused: bool) -> void:
	get_tree().paused = paused
	_update_touch_controls()
	if paused:
		hud.show_message("PAUSED_TITLE", "PAUSED_TOUCH" if _touch_mode else "PAUSED_KEYS")
	else:
		hud.hide_message()


func set_touch_mode(enabled: bool) -> void:
	_touch_mode = enabled
	hud.set_touch(enabled)
	notices.set_touch(enabled)
	inventory_screen.set_touch(enabled)
	_update_touch_controls()


func _update_touch_controls() -> void:
	touch_controls.visible = _touch_mode and player.is_alive() and not get_tree().paused and not inventory_screen.visible


func restart() -> void:
	get_tree().paused = false
	get_tree().reload_current_scene()


## Touch UI on phones, or on a PC with `-- --touch` for testing.
func _wants_touch() -> bool:
	return OS.has_feature("mobile") or "--touch" in OS.get_cmdline_user_args() \
			or (OS.has_feature("web") and DisplayServer.is_touchscreen_available())


func _spawn_player() -> void:
	player = player_scene.instantiate() as Player
	player.position = district.player_start.position
	player.died.connect(_on_player_died)
	district.sorted.add_child(player)


func _give_starting_kit() -> void:
	for id: StringName in starting_kit:
		player.inventory.grid.add(ItemDatabase.make(id, starting_kit[id]))


## Puts something the player carries, or that lies in an open container, at their feet.
func drop_item(stack: ItemStack, from: InventoryGrid) -> void:
	if from != null:
		from.remove(stack)
		item_drops.drop(stack, player.global_position)
		return
	# Worn: move it into a grid of its own first, which fails if a bag is still needed.
	var hand_over := InventoryGrid.new(4, 4, 1000.0)
	if player.inventory.unequip(stack.item.slot, hand_over):
		hand_over.remove(stack)
		item_drops.drop(stack, player.global_position)
	else:
		notices.show_toast(tr("NOTICE_BAG_IN_USE"))


func _spawn_zombies() -> void:
	for point in district.get_spawn_points():
		spawn_zombie(point.position, point.config, point.entity_id)


func spawn_zombie(at: Vector2, config: ZombieConfig, id := &"") -> Zombie:
	var zombie := zombie_scene.instantiate() as Zombie
	zombie.config = config
	zombie.entity_id = id
	zombie.position = at
	district.sorted.add_child(zombie)
	return zombie


func _on_player_died() -> void:
	inventory_screen.close()
	_update_touch_controls()
	await get_tree().create_timer(1.4).timeout
	hud.show_message("DEATH_TITLE", "DEATH_TOUCH" if _touch_mode else "DEATH_KEYS")
