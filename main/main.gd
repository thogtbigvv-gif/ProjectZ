class_name Main
extends Node
## Runs the session: loads the district, places everybody, wires camera and UI, and
## starts, saves and loads games.

@export var district_scene: PackedScene
@export var player_scene: PackedScene
@export var zombie_scene: PackedScene
@export var sister_scene: PackedScene
## What a new survivor has in their pockets: item ID -> number.
@export var starting_kit: Dictionary[StringName, int] = {&"water_bottle": 1, &"boortsog": 2, &"bandage": 1, &"flashlight": 1, &"lighter": 1}

var district: District
var player: Player
var sister: Sister

## Rules of the very first game, before there is a save. Null = the normal ones in a
## random world.
var first_settings: SandboxSettings
## False for tests about something else: no prologue, and the sister needs nothing.
var has_story := true

var _touch_mode := false
## Something lay over the world a moment ago.
var _had_screen := false
## Who dealt the last blow, or null if it was hunger or cold.
var _last_blow_by: Node2D
## The sister is gone. There is nothing left to save.
var _is_over := false

@onready var item_drops: ItemDrops = $ItemDrops
@onready var clock: GameClock = $Clock
@onready var season: Season = $Season
@onready var weather: Weather = $Weather
@onready var camera: IsoCamera = $Camera
@onready var hud: Hud = $Hud
@onready var touch_controls: TouchControls = $TouchControls
@onready var inventory_screen: InventoryScreen = $InventoryScreen
@onready var notices: Notices = $Notices
@onready var note_panel: NotePanel = $NotePanel
@onready var rest_panel: RestPanel = $RestPanel
@onready var sister_panel: SisterPanel = $SisterPanel
@onready var stove_panel: StovePanel = $StovePanel
@onready var work_panel: WorkPanel = $WorkPanel
@onready var hero_panel: HeroPanel = $HeroPanel
@onready var talk_panel: TalkPanel = $TalkPanel
@onready var race_panel: RacePanel = $RacePanel
@onready var speech: Speech = $Speech
@onready var card: StoryCard = $StoryCard
@onready var story: Story = $Story
@onready var home_watch: HomeWatch = $HomeWatch
@onready var population: Population = $Population
@onready var horde: Horde = $Horde
@onready var renewal: Renewal = $Renewal
@onready var day_plan: DayPlan = $DayPlan
@onready var long_night: LongNight = $LongNight
@onready var events: WorldEvents = $Events
@onready var debug: DebugOverlay = $Debug
@onready var menu: GameMenu = $GameMenu


func _ready() -> void:
	DeviceSettings.load_file()
	get_window().size_changed.connect(func() -> void: ScreenArea.use_whole_pixels(get_window()))
	ScreenArea.use_whole_pixels(get_window())
	population.spawn = spawn_zombie
	inventory_screen.drop_requested.connect(drop_item)
	inventory_screen.notice.connect(notices.show_toast)
	inventory_screen.craft_requested.connect(func() -> void:
		inventory_screen.close()
		work_panel.open_in_hand())
	inventory_screen.hero_requested.connect(func() -> void:
		inventory_screen.close()
		hero_panel.open())
	hero_panel.day_plan = day_plan
	inventory_screen.visibility_toggled.connect(func(is_open: bool) -> void:
		notices.show_progress = not is_open
		notices.set_raised(is_open)
		if is_open:
			player.sleep.wake()
			_close_panels()
		_make_room())
	for panel in _get_panels():
		panel.toggled.connect(_on_panel_toggled.bind(panel))
	note_panel.visibility_changed.connect(_make_room)
	menu.continued.connect(set_paused.bind(false))
	menu.story_requested.connect(func() -> void: card.open("MENU_STORY", StoryBook.get_pages_until(story.chapter)))
	menu.save_requested.connect(func() -> void: menu.show_saved(save_game()))
	menu.load_requested.connect(load_game)
	menu.new_game_requested.connect(start_session)
	menu.quit_requested.connect(_quit)
	($Autosave as Timer).timeout.connect(_autosave)
	_connect_story()
	hud.clock = clock
	hud.story = story
	hud.day_plan = day_plan
	notices.panels = _get_panels()
	hud.covers = [notices.get_area]
	for panel in _get_panels():
		hud.covers.append(panel.get_area)
	speech.hint = hud.get_node(^"%Hint") as Control
	speech.covers = hud.covers.slice(1)
	speech.covers.append(func() -> Rect2: return get_viewport().get_visible_rect() if inventory_screen.visible or note_panel.visible else Rect2())
	notices.subtitles = speech.get_area
	notices.hint = speech.hint
	weather.changed.connect(func(type: WeatherType) -> void:
		if not type.notice_key.is_empty() and not _is_all_one_storm():
			notices.show_toast(tr(type.notice_key)))
	weather.passed.connect(func(type: WeatherType) -> void:
		if not type.over_key.is_empty() and not _is_all_one_storm():
			notices.show_toast(tr(type.over_key)))
	_touch_mode = _wants_touch()
	if load_game():
		set_paused(true, GameMenu.Mode.START)
	else:
		start_session(first_settings if first_settings != null else SandboxSettings.new().with_new_seed())
	set_touch_mode(_touch_mode)


func _unhandled_input(event: InputEvent) -> void:
	var tapped := event is InputEventScreenTouch and (event as InputEventScreenTouch).pressed
	if event.is_action_pressed(&"pause") and menu.go_back():
		return
	if menu.is_in_panel() or card.visible:
		return
	if not _is_playing():
		if menu.visible and menu.is_ready_to_choose() and (tapped or event.is_action_pressed(&"interact")):
			get_viewport().set_input_as_handled()
			restart()
	elif event.is_action_pressed(&"pause"):
		if note_panel.visible:
			note_panel.close()
		elif not _close_panels():
			set_paused(not get_tree().paused)
	elif get_tree().paused and tapped:
		set_paused(false)


func _notification(what: int) -> void:
	if player == null:
		return
	match what:
		NOTIFICATION_WM_CLOSE_REQUEST:
			_autosave()
		NOTIFICATION_APPLICATION_PAUSED:
			# Phones: a call or app switch must not cost the player their life, and the
			# system may end the game at any time from here on.
			if _is_playing():
				if not get_tree().paused:
					set_paused(true)
				_autosave()
		NOTIFICATION_WM_GO_BACK_REQUEST:
			if card.visible:
				card.close()
				return
			if menu.go_back():
				return
			if player.sleep.is_active():
				player.sleep.wake()
			elif note_panel.visible:
				note_panel.close()
			elif _close_panels():
				pass
			elif inventory_screen.visible and not get_tree().paused:
				inventory_screen.close()
			elif get_tree().paused or not _is_playing():
				_quit()
			else:
				set_paused(true)


# --- games ---------------------------------------------------------------------------------

## Replaces the running session, if any, with a new one or, given `saved`, an old one.
func start_session(settings: SandboxSettings, saved := {}) -> void:
	inventory_screen.close()
	card.hide()
	speech.clear()
	_is_over = false
	Sounds.stop_all()
	if district != null:
		district.free()
	SandboxSettings.active = settings
	clock.load_state({})                 # the rooms of the district begin as cold as it is outside
	season.load_state({})
	season.is_paused = not has_story
	weather.load_state({})
	population.load_state({})
	events.load_state({})
	events.is_paused = not has_story
	horde.load_state({})
	horde.is_paused = not has_story
	renewal.load_state({})
	renewal.is_paused = not has_story
	day_plan.load_state({})
	day_plan.is_paused = not has_story
	long_night.load_state({})
	EntityId.next_number = 1
	district = district_scene.instantiate() as District
	district.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(district)
	move_child(district, 0)
	item_drops.parent = district.sorted
	if district.storeys != null:
		district.storeys.capture = _capture_floor
		district.storeys.restore = _restore_floor
		district.storeys.traffic.spawn = spawn_zombie
		district.storeys.changed.connect(_on_floor_changed)
	_spawn_player()
	_spawn_sister()
	long_night.bind(self)
	if saved.is_empty():
		story.load_state({})
		if Home.find(self) != null:
			Home.find(self).begin()
		_give_starting_kit()
		_spawn_zombies()
	else:
		SessionState.restore(self, saved)
		if saved.get("game", "") != ProjectSettings.get_setting("application/config/version", ""):
			SessionState.free_the_stuck(self)
	Sounds.listener = player
	camera.target = player
	_look_at_player()
	if district.storeys != null:
		district.storeys.show_surroundings()
	debug.player = player
	debug.camera = camera
	hud.bind(player)
	hud.sister = sister
	menu.bind(player)
	player.body_temperature.feel()
	hud.refresh()
	notices.bind(player)
	inventory_screen.bind(player)
	note_panel.bind(player)
	for panel in _get_panels():
		panel.bind(player)
	touch_controls.bind(player)
	($Autosave as Timer).start()
	set_paused(false)


func save_game() -> bool:
	if not _is_playing():
		return false
	var error := SaveFile.write(SessionState.capture(self))
	if error == OK:
		menu.saved_at = _get_time()
	else:
		push_warning("Saving failed: " + error_string(error))
	return error == OK


## False if there is nothing that can be loaded; the running session then goes on.
func load_game() -> bool:
	var result := SaveFile.read()
	if not result.data.is_empty():
		start_session(SandboxSettings.from_dict(result.data.settings), result.data)
		menu.saved_at = _get_time()
	match result.problem:
		"newer":
			notices.show_toast(tr("NOTICE_SAVE_NEWER"))
		"damaged":
			notices.show_toast(tr("NOTICE_SAVE_LOST" if result.data.is_empty() else "NOTICE_SAVE_DAMAGED"))
	return not result.data.is_empty()


## After death: back to the last save, or a new world with the same rules.
func restart() -> void:
	if not SaveFile.exists() or not load_game():
		start_session(SandboxSettings.active.with_new_seed())


func set_paused(paused: bool, mode := GameMenu.Mode.PAUSED) -> void:
	if not paused and has_story and story.chapter == 0:
		_begin_story.call_deferred()         # unless it is only the menu that comes now
	if paused:
		inventory_screen.close()
		note_panel.close()
	get_tree().paused = paused
	if paused:
		if mode == GameMenu.Mode.PAUSED:
			notices.clear()                  # the menu says all of it, but not that a save is damaged
		menu.show_story(story, day_plan)
		menu.open(mode, _get_moment_text)
	else:
		menu.hide()
	_make_room()


func _get_moment_text() -> String:
	return "%s   %s" % [tr("HUD_TIME") % _get_time(), tr("HUD_AIR") % roundi(player.body_temperature.air)]


func _get_time() -> Array:
	return [clock.day, clock.get_time_text()]


func _autosave() -> void:
	if _is_playing() and not save_game():
		notices.show_toast(tr("NOTICE_SAVE_FAILED"))


func _quit() -> void:
	if _is_playing() and not save_game():
		menu.show_saved(false)          # stay, rather than lose the game without a word
		return
	get_tree().quit()


func set_touch_mode(enabled: bool) -> void:
	_touch_mode = enabled
	UiStyle.set_touch(enabled)
	hud.set_touch(enabled)
	inventory_screen.set_touch(enabled)
	note_panel.set_touch(enabled)
	for panel in _get_panels():
		panel.set_touch(enabled)
	card.set_touch(enabled)
	menu.set_touch(enabled)
	speech.set_touch()
	_make_room()


## Whatever is open has the screen to itself: no controls below it, no prompts beside it.
func _make_room() -> void:
	var is_busy := card.visible or inventory_screen.visible or note_panel.visible or player.sleep.is_active() or _get_panels().any(func(panel: WorldPanel) -> bool: return panel.is_open())
	var has_screen := is_busy or menu.visible
	if _had_screen and not has_screen:
		player.ignore_second_click()
	_had_screen = has_screen
	touch_controls.visible = _touch_mode and _is_playing() and not get_tree().paused and not is_busy
	hud.visible = not menu.visible and not card.visible
	speech.visible = hud.visible
	hud.set_covered(inventory_screen.visible)
	hud.hold_prompt(is_busy or not _is_playing())


## Something to read or to sort is open. As long as it is, the survivor stays bent over it.
func is_reading() -> bool:
	return inventory_screen.visible or note_panel.visible or _get_panels().any(func(panel: WorldPanel) -> bool: return panel.is_open())


## Touch UI on phones, or on a PC with `-- --touch` for testing.
func _wants_touch() -> bool:
	return OS.has_feature("mobile") or "--touch" in OS.get_cmdline_user_args() \
			or (OS.has_feature("web") and DisplayServer.is_touchscreen_available())


func _spawn_player() -> void:
	player = player_scene.instantiate() as Player
	player.position = district.player_start.position
	player.died.connect(_on_player_died.bind(player))
	player.container_opened.connect(inventory_screen.open_container)
	player.spoke.connect(func(text: String) -> void: speech.say(player, text))
	player.called_out.connect(func(text: String) -> void: speech.say(player, text, true))
	player.note_opened.connect(func(_note: Note) -> void: _close_panels())
	player.worked.connect(func(work: Work) -> void:
		notices.show_toast.call_deferred(tr(work.done_key) % work.get_short_title()))      # after the panel is back
	district.sorted.add_child(player)
	player.interaction.is_reading = is_reading
	player.task.ended.connect(func(_is_completed: bool) -> void: _let_her_go.call_deferred())
	player.needs.rate = SandboxSettings.active.needs_rate
	player.rest.rate = SandboxSettings.active.needs_rate
	player.inventory.equipment_changed.connect(func(_slot: ItemDefinition.Slot) -> void:
		touch_controls.set_armed(player.melee.get_weapon() != null))
	player.crouch_changed.connect(touch_controls.set_crouching)
	player.sleep.started.connect(func(_is_asleep: bool) -> void: _make_room())
	player.sleep.ended.connect(func(_reason: String) -> void: _make_room())
	player.item_use.left_over.connect(func(stack: ItemStack) -> void:
		_put_down(stack)
		notices.show_toast(tr("NOTICE_AT_YOUR_FEET") % tr(stack.item.name_key)))
	player.melee.weapon_broke.connect(func(item: ItemDefinition) -> void:
		notices.show_toast(tr("NOTICE_BROKE") % tr(item.name_key), Condition.Level.DANGER))
	player.melee.weapon_worn.connect(func(item: ItemDefinition) -> void:
		notices.show_toast(tr("NOTICE_WORN") % tr(item.name_key), Condition.Level.WARN))
	player.melee.struck.connect(func(targets: int, is_critical: bool) -> void:
		if targets > 0:
			camera.jolt(player.strikes.direction, 2.0 if is_critical else 1.0))
	player.health.damaged.connect(func(_amount: float, source: Node2D) -> void:
		_last_blow_by = source
		if source != null:
			camera.jolt(Iso.direction(source.global_position, player.global_position), 2.0))


func _spawn_sister() -> void:
	sister = null
	var home := Home.find(self)
	if home == null:
		return
	sister = sister_scene.instantiate() as Sister
	sister.position = home.building.position + Iso.tile_to_screen(Vector2(2.4, 4.4))
	district.sorted.add_child(sister)
	sister.needs.is_paused = not has_story
	story.is_paused = not has_story
	home_watch.is_paused = not has_story
	StoryTeller.new(self).follow(sister, home)
	WorldTeller.new(self).follow(player)
	HeroTeller.new(self).follow(player)


# --- the two of them -----------------------------------------------------------------------

func _get_panels() -> Array[WorldPanel]:
	return [rest_panel, sister_panel, stove_panel, work_panel, hero_panel, talk_panel, race_panel]


## False if none was open.
func _close_panels() -> bool:
	var was_open := false
	for panel in _get_panels():
		if panel.is_open():
			was_open = true
			panel.close()
	return was_open


func _on_panel_toggled(is_open: bool, panel: WorldPanel) -> void:
	if is_open:
		inventory_screen.close()
		note_panel.close()
		notices.clear()
		for other in _get_panels():
			if other != panel:
				other.close()
	_let_her_go.call_deferred()
	_make_room()


## Something is more urgent than talking to her.
func break_off_talk() -> void:
	for panel: WorldPanel in [sister_panel, talk_panel, race_panel]:
		panel.close()


## Nobody is talking to her any more: she goes on with her day.
func _let_her_go() -> void:
	if is_instance_valid(sister) and not sister_panel.is_open() and not talk_panel.is_open() and not race_panel.is_open() and not player.task.is_busy():
		sister.mind.release()


func _connect_story() -> void:
	long_night.listen(story, clock, talk_panel)
	sister_panel.race_wanted.connect(race_panel.open)
	talk_panel.bind_story(story)
	story.card_wanted.connect(_show_card)
	story.chapter_began.connect(func(chapter: StoryBook.Chapter) -> void:
		var pages: Array[String] = []
		if chapter.number == 1:
			pages.append_array(StoryBook.find_chapter(0).pages)
		_show_card(chapter.title if chapter.number > 1 else "CHAPTER_0", pages + chapter.pages + long_night.get_pages(chapter.number)))
	story.noticed.connect(func(key: String, level: Condition.Level) -> void: notices.show_toast(tr(key), level))
	card.closed.connect(func() -> void:
		if _is_over:
			_show_end("ENDING_LIVED")
		elif not menu.visible:
			get_tree().paused = false
		_make_room())


## In the great cold it makes no difference any more which spell follows which.
func _is_all_one_storm() -> bool:
	return season.get_severity() > 0.3


## The prologue, once, in a new game or in one from before there was a story.
func _begin_story() -> void:
	if story.chapter == 0 and not get_tree().paused:
		story.begin()


## The world stands still while one reads. Whoever is asleep or in a fight reads it afterwards.
func _show_card(title: String, pages: Array[String]) -> void:
	_close_panels()
	inventory_screen.close()
	get_tree().paused = true
	card.open(title, pages)
	_make_room()


func _is_playing() -> bool:
	return player.is_alive() and not _is_over


func end_story(pages: Array[String]) -> void:
	_is_over = true
	player.sleep.wake()
	notices.clear()
	speech.clear()
	_show_card("ENDING_TITLE", pages)


## `cause` is a translation key.
func _show_end(cause: String) -> void:
	var hours := (clock.minutes - clock.start_hour * 60.0) / 60.0
	menu.open(GameMenu.Mode.DEAD, func() -> String: return "%s\n%s" % [tr(cause), tr("DEATH_LIVED") % Condition.get_duration_text(hours)])


# --- things and others ----------------------------------------------------------------------

func _give_starting_kit() -> void:
	for id: StringName in starting_kit:
		player.inventory.grid.add(ItemDatabase.make(id, starting_kit[id]))


## Puts something the player carries, or that lies in an open container, at their feet.
func drop_item(stack: ItemStack, from: InventoryGrid) -> void:
	if stack not in (from.stacks if from != null else player.inventory.equipment.values()):
		return                               # used up, or broken, while it was being dragged
	if from != null:
		from.remove(stack)
		_put_down(stack)
		return
	# Worn: move it into a grid of its own first, which fails if a bag is still needed.
	var hand_over := InventoryGrid.new(4, 4, 1000.0)
	if player.inventory.unequip(stack.item.slot, hand_over):
		hand_over.remove(stack)
		_put_down(stack)
	else:
		notices.show_toast(tr("NOTICE_BAG_IN_USE"))


func _put_down(stack: ItemStack) -> void:
	item_drops.drop(stack, player.global_position)
	Sounds.play(&"drop", player.global_position, player)


func _spawn_zombies() -> void:
	for point in district.get_spawn_points():
		if point.is_wanted() and population.count() < SandboxSettings.active.zombie_maximum:
			spawn_zombie(point.position, point.config, point.entity_id)


func spawn_zombie(at: Vector2, config: ZombieConfig, id := &"") -> Zombie:
	var zombie := zombie_scene.instantiate() as Zombie
	zombie.config = config
	zombie.entity_id = id if not id.is_empty() else EntityId.create("zombie")
	zombie.position = at
	district.sorted.add_child(zombie)
	zombie.died.connect(population.remember)
	return zombie


func _look_at_player() -> void:
	camera.bounds_tiles = district.get_camera_bounds()
	camera.snap_to_target()


func _capture_floor(level: int) -> Dictionary:
	return SessionState.capture_place(level, self)


func _restore_floor(level: int, state: Dictionary) -> void:
	SessionState.restore_place(level, state, self)


func _on_floor_changed(level: int) -> void:
	_look_at_player()
	notices.show_toast(tr(district.storeys.get_plan(level).name_key))


func _on_player_died(who: Player) -> void:
	var cause := Condition.get_cause_of_death(who, _last_blow_by)
	inventory_screen.close()
	_make_room()
	await get_tree().create_timer(1.4).timeout
	if player == who:                   # otherwise another game was started meanwhile
		notices.clear()
		_show_end(cause)
		_make_room()
