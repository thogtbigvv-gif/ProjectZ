extends TestSuite
## Sounds and what zombies make of them: data, NoiseBus, distance, walls, floors, windows,
## ambience, volumes.

var _noises: Array[Dictionary] = []


func before_each() -> void:
	_noises.clear()
	if not NoiseBus.noise_made.is_connected(_on_noise):
		NoiseBus.noise_made.connect(_on_noise)


func _on_noise(position: Vector2, radius_m: float, source: Node) -> void:
	_noises.append({at = position, radius = radius_m, source = source})


func _radii() -> Array:
	return _noises.map(func(noise: Dictionary) -> float: return noise.radius)


# --- data ------------------------------------------------------------------------------------

func test_every_event_is_complete() -> void:
	var events := SoundBank.get_all()
	check(events.size() >= 50, "%d sound events" % events.size())
	for id in events:
		var event := events[id]
		check(FileAccess.file_exists("res://data/sounds/%s.tres" % id), "%s has another file name" % id)
		check(not event.streams.is_empty() and event.streams.all(func(stream: AudioStream) -> bool: return stream != null and stream.get_length() > 0.01), "%s has silent streams" % id)
		check(AudioServer.get_bus_index(event.bus) > 0, "%s uses a missing bus" % id)
		check(event.range_m > 0.0 and event.noise_m >= 0.0 and event.max_voices > 0, "%s has odd numbers" % id)
		check(event.noise_m <= event.range_m, "zombies hear %s from further away than the player" % id)
		for stream in event.streams:
			var loops := (stream as AudioStreamWAV).loop_mode != AudioStreamWAV.LOOP_DISABLED
			check(loops == String(id).ends_with("_loop"), "%s: loop is %s" % [stream.resource_path, loops])


func test_every_mentioned_sound_exists() -> void:
	var wanted: Array[StringName] = []
	for item: ItemDefinition in ItemDatabase.get_all().values():
		for block in item.properties:
			for property: String in ["use_sound", "hit_sound"]:
				if property in block:
					wanted.append(block.get(property))
	for file in ResourceLoader.list_directory("res://data/containers/"):
		wanted.append((load("res://data/containers/" + file) as LootContainerType).open_sound)
	for file in ResourceLoader.list_directory("res://data/floors/"):
		wanted.append((load("res://data/floors/" + file) as FloorType).step_sound)
	for file in ResourceLoader.list_directory("res://data/ambience/"):
		wanted.append((load("res://data/ambience/" + file) as AmbientEvent).sound)
	var walker := ZombieConfig.find(&"walker")
	wanted.append_array([walker.groan_sound, walker.growl_sound, walker.attack_sound, walker.hurt_sound, walker.death_sound])
	for style: String in ["wood", "steel"]:
		for action: String in ["door_%s_open", "door_%s_close", "door_hit_%s", "door_break_%s"]:
			wanted.append(StringName(action % style))
	check(wanted.size() > 50, "%d references" % wanted.size())
	for id in wanted:
		check(SoundBank.get_event(id) != null, "no sound called '%s'" % id)


# --- NoiseBus -----------------------------------------------------------------------------------

func test_every_sound_reports_its_noise() -> void:
	var source := add_player()
	for id in SoundBank.get_all():
		_noises.clear()
		Sounds.play(id, Vector2(50, 20), source)
		var expected := SoundBank.get_event(id).noise_m
		check(_radii() == ([expected] if expected > 0.0 else []), "%s reported %s, expected %.1f" % [id, _radii(), expected])
		if not _noises.is_empty():
			check(_noises[0].at == Vector2(50, 20) and _noises[0].source == source, "%s: wrong place or source" % id)
	_noises.clear()
	Sounds.play(&"swing", Vector2.ZERO, source, 7.5)
	Sounds.play(&"swing", Vector2.ZERO, source, 0.0)
	check(_radii() == [7.5], "the caller's own radius counts: %s" % [_radii()])


func test_noise_does_not_depend_on_what_the_player_can_hear() -> void:
	var player := add_player()
	Sounds.play(&"glass_break", Vector2.ZERO, player)
	check(Sounds.count_playing() == 0 and _radii() == [15.0], "nobody listens, zombies still hear")
	Sounds.listener = player
	DeviceSettings.set_volume(&"Master", 0.0)
	Sounds.play(&"glass_break", Iso.to_screen(Vector2(500, 0)), player)
	check(_radii() == [15.0, 15.0], "muted and far away, zombies still hear")
	for _i in 60:
		Sounds.play(&"door_hit_wood", Vector2.ZERO, player)
	check(_noises.size() == 62, "with every voice taken, zombies still hear: %d" % _noises.size())
	DeviceSettings.set_volume(&"Master", 1.0)


func test_zombies_come_to_look_at_a_breaking_window() -> void:
	var near := add_zombie(Iso.to_screen(Vector2(12, 0)), Vector2.RIGHT)
	var far := add_zombie(Iso.to_screen(Vector2(-17, 0)), Vector2.LEFT)
	await seconds(0.1)
	Sounds.play(&"glass_break", Vector2.ZERO)
	await seconds(0.1)
	check(near.state_id == &"search" and Iso.distance(near.perception.lead, Vector2.ZERO) <= 12.0 * near.config.hearing_error, "12 m away: %s" % near.state_id)
	check(far.state_id in [&"idle", &"roam"], "17 m away: %s" % far.state_id)


func test_zombies_do_not_attract_each_other() -> void:
	var player := add_player()
	Sounds.listener = player
	var loud := add_zombie(Iso.to_screen(Vector2(3, 0)), Vector2.RIGHT)
	var other := add_zombie(Iso.to_screen(Vector2(5, 0)), Vector2.RIGHT)
	await seconds(0.1)
	_noises.clear()
	for sound: StringName in [loud.config.groan_sound, loud.config.growl_sound, loud.config.attack_sound, loud.config.hurt_sound]:
		loud.voice.say(sound)
	check(_noises.is_empty() and other.state_id in [&"idle", &"roam"], "voices reached NoiseBus: %s" % [_radii()])
	check(Sounds.count_playing() == 4, "but the player hears them: %d" % Sounds.count_playing())


func test_a_hunt_begins_with_a_growl() -> void:
	var player := add_player(Iso.to_screen(Vector2(4, 0)))
	Sounds.listener = player
	var heard: Array[StringName] = []
	var note := func(event: SoundEvent, _at: Vector2) -> void: heard.append(event.id)
	Sounds.played.connect(note)
	var zombie := add_zombie(Vector2.ZERO, Vector2.RIGHT)
	await wait_for(func() -> bool: return player.health.current < 100.0, 8.0)
	Sounds.played.disconnect(note)
	check(&"zombie_growl" in heard and &"zombie_attack" in heard and &"player_hurt" in heard, "heard %s" % [heard])
	check(heard.find(&"zombie_growl") < heard.find(&"zombie_attack"), "growl comes first")
	check(&"step_snow" in heard, "its feet are heard")
	check(heard.count(&"zombie_growl") <= 3, "it does not growl all the time")
	zombie.receive_hit(1000.0, Vector2.ZERO, 0.1, player)
	check(not is_instance_valid(zombie) or zombie.health.is_dead, "dead")


# --- steps ------------------------------------------------------------------------------------------

func test_floors() -> void:
	var main := await start_game()
	await remove_zombies(main)
	var cases := {
		Vector2(9.5, 1.5): "deep_snow", Vector2(5.5, 10.6): "snow", Vector2(4.5, 5.5): "hard", Vector2(9.5, 9.0): "hard",
		Vector2(4.5, 8.5): "wood", Vector2(5.5, 8.5): "soft", Vector2(30.5, 13.4): "hard"}
	for tile: Vector2 in cases:
		put(main.player, tile)
		var expected := FloorType.find(cases[tile])
		check(District.floor_at(main.player) == expected, "%s is %s, expected %s" % [tile, District.floor_at(main.player).id, expected.id])
	var kinds := {}
	for x in range(0, 40):                     # somewhere on the street, both snow and asphalt
		put(main.player, Vector2(x + 0.5, 20.5))
		kinds[District.floor_at(main.player).id] = true
	check(kinds.has(&"snow") and kinds.has(&"hard"), "the street has bare and snowy places: %s" % [kinds.keys()])


func test_steps_depend_on_gait_and_floor() -> void:
	var main := await start_game()
	await remove_zombies(main)
	var player := main.player
	var walk := player.config.walk_noise
	var run := player.config.run_noise
	put(player, Vector2(4.2, 8.5))             # boards of the left flat, walking along the rug
	await seconds(0.1)
	_noises.clear()
	key(KEY_D, true)
	key(KEY_S, true)
	await seconds(0.5)
	key(KEY_D, false)
	key(KEY_S, false)
	check(_radii().has(walk * 1.15), "walking on boards: %s" % [_radii()])
	put(player, Vector2(4.0, 10.6))
	await seconds(0.3)
	_noises.clear()
	key(KEY_SHIFT, true)
	key(KEY_D, true)
	await seconds(0.8)
	check(_radii().has(run) and not _radii().has(walk * 1.15), "running on snow: %s" % [_radii()])
	check(_noises.all(func(noise: Dictionary) -> bool: return noise.source == player), "steps belong to the player")


# --- doors, blows, windows ----------------------------------------------------------------------------

func _swing_at(main: Main, target: Vector2, from: Vector2) -> void:
	main.player.global_position = from
	main.player.reset_physics_interpolation()
	await get_tree().physics_frame
	main.player.stamina.restore(100.0, false)
	main.player.try_attack(Iso.direction(from, target))
	await seconds(main.player.melee.get_weapon().total_time + 0.1)


func _can_stand(player: Player, at: Vector2) -> bool:
	var feet := player.find_children("*", "CollisionShape2D", false)[0] as CollisionShape2D
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = feet.shape
	query.transform = Transform2D(0.0, at + feet.position)
	query.collision_mask = player.collision_mask
	return player.get_world_2d().direct_space_state.intersect_shape(query, 1).is_empty()


func test_doors_make_noise() -> void:
	var main := await start_game()
	await remove_zombies(main)
	var doors := get_tree().get_nodes_in_group(&"doors")
	var styles := {}
	for door: Door in doors:
		if door.is_broken:                       # the back gate of the family's yard, until it is repaired
			door.repair()
		styles[door.style] = true
		if door.is_sealed:
			_check_sealed(door, main.player)
			continue
		door.unlock()
		_noises.clear()
		door.call(&"_on_interacted", main.player)
		door.call(&"_on_interacted", main.player)
		var expected := SoundBank.get_event(StringName("door_%s_open" % door.style)).noise_m
		check(_radii() == [expected, expected], "%s: opening and closing reported %s" % [EntityId.of(door), _radii()])
		_noises.clear()
		door.receive_hit(1.0, main.player)
		door.receive_hit(100000.0, main.player)
		check(_radii() == [SoundBank.get_event(StringName("door_hit_%s" % door.style)).noise_m, SoundBank.get_event(StringName("door_break_%s" % door.style)).noise_m],
				"%s: blows reported %s" % [EntityId.of(door), _radii()])
	check(styles.size() == 2, "both kinds of door are there: %s" % [styles.keys()])


## Somebody lives behind it: it stays shut and it holds.
func _check_sealed(door: Door, player: Player) -> void:
	_noises.clear()
	door.call(&"_on_interacted", player)
	door.receive_hit(100000.0, player)
	check(_radii() == [SoundBank.get_event(&"door_knock").noise_m, SoundBank.get_event(&"door_hit_wood").noise_m], "knocking, a blow: %s" % [_radii()])
	check(not door.is_open and not door.is_broken, "%s stays shut" % EntityId.of(door))


func test_blows_make_noise() -> void:
	var player := add_player()
	player.inventory.grid.add(ItemDatabase.make(&"axe"))
	player.inventory.equip(player.inventory.grid.stacks[0])
	var weapon := player.melee.get_weapon()
	await seconds(0.1)
	_noises.clear()
	player.try_attack(Vector2.RIGHT)
	await seconds(weapon.total_time + 0.1)
	check(_radii() == [SoundBank.get_event(&"swing").noise_m], "a miss: %s" % [_radii()])
	add_zombie(Iso.to_screen(Vector2(0.9, 0)), Vector2.LEFT).health.maximum = 1000.0
	_noises.clear()
	player.try_attack(Vector2.RIGHT)
	await seconds(weapon.total_time)
	check(_radii().has(weapon.noise), "a hit: %s" % [_radii()])


func test_every_window_breaks_from_both_sides() -> void:
	var main := await start_game()
	await remove_zombies(main)
	var player := main.player
	player.inventory.grid.add(ItemDatabase.make(&"steel_pipe"))
	player.inventory.equip(player.inventory.grid.stacks.back())
	var panes := get_tree().get_nodes_in_group(&"windows")
	check(panes.size() == 36, "%d windows" % panes.size())
	for i in panes.size():
		var pane := panes[i] as WindowPane
		var building := pane.get_parent().get_parent() as Building
		var layer := building.get_node(NodePath(pane.layer_name)) as TileMapLayer
		var whole := layer.get_cell_atlas_coords(pane.cell * 2) if pane.axis == "n" else (layer.get_node(^"West") as TileMapLayer).get_cell_atlas_coords(pane.cell * 2)
		var across := Iso.tile_to_screen(Vector2(0, 0.5) if pane.axis == "n" else Vector2(0.5, 0))
		var from := pane.get_centre() + (across if i % 2 == 0 else -across)
		if not _can_stand(player, from):         # furniture under the window
			from = pane.get_centre() * 2.0 - from
		_noises.clear()
		await _swing_at(main, pane.get_centre(), from)
		check(pane.is_broken, "%s did not break" % EntityId.of(pane))
		check(_radii().has(15.0), "%s broke in silence: %s" % [EntityId.of(pane), _radii()])
		var now := layer.get_cell_atlas_coords(pane.cell * 2) if pane.axis == "n" else (layer.get_node(^"West") as TileMapLayer).get_cell_atlas_coords(pane.cell * 2)
		check(whole.y >= 0 and now == Building.wall_tile(whole.x % 4, pane.broken_row) and now != whole, "%s looks the same: %s -> %s" % [EntityId.of(pane), whole, now])
		_noises.clear()
		await _swing_at(main, pane.get_centre(), from)
		check(not _radii().has(15.0), "%s breaks twice" % EntityId.of(pane))
		player.inventory.get_equipped(ItemDefinition.Slot.HAND).durability = 100.0


func test_a_wall_is_not_a_window() -> void:
	var main := await start_game()
	await remove_zombies(main)
	main.player.inventory.grid.add(ItemDatabase.make(&"steel_pipe"))
	main.player.inventory.equip(main.player.inventory.grid.stacks.back())
	# Solid tiles of the block's facade at (3, 4), right beside windows.
	await _swing_at(main, Iso.tile_to_screen(Vector2(3.5, 10.0)), Iso.tile_to_screen(Vector2(3.5, 10.5)))
	await _swing_at(main, Iso.tile_to_screen(Vector2(17.0, 4.5)), Iso.tile_to_screen(Vector2(17.5, 4.5)))
	check(get_tree().get_nodes_in_group(&"windows").all(func(pane: WindowPane) -> bool: return not pane.is_broken), "glass broke behind a wall")


# --- hearing of the player ---------------------------------------------------------------------------------

func test_distance_is_measured_on_the_ground() -> void:
	var player := add_player(Vector2(300, 200))
	Sounds.listener = player
	for angle in range(0, 360, 45):
		var direction := Vector2.from_angle(deg_to_rad(angle))
		var id: StringName = [&"glass_break", &"door_hit_steel", &"door_break_wood"][angle / 45 % 3]
		Sounds.stop_all()
		Sounds.play(id, player.global_position + Iso.to_screen(direction * 9.0))
		var voice := _playing()[0] as AudioStreamPlayer2D
		check(voice.position.distance_to(direction * 9.0 * Iso.PX_PER_M) < 0.1, "%d deg: heard at %s" % [angle, voice.position / Iso.PX_PER_M])
	Sounds.stop_all()
	Sounds.play(&"swing", player.global_position + Iso.to_screen(Vector2(9.1, 0)))
	check(Sounds.count_playing() == 0, "beyond its range nothing is played")


func test_walls_muffle_sound_for_the_player() -> void:
	var player := add_player()
	Sounds.listener = player
	add_wall(Iso.ground_box(Vector2(0.3, 6)) * Transform2D(0, -Iso.to_screen(Vector2(3, 0))))
	await seconds(0.1)
	Sounds.play(&"glass_break", Iso.to_screen(Vector2(6, 0)))
	check((_playing()[0] as AudioStreamPlayer2D).bus == &"Muffled", "behind the wall")
	Sounds.play(&"door_hit_wood", Iso.to_screen(Vector2(3.2, 0)))
	check(_playing().any(func(voice: AudioStreamPlayer2D) -> bool: return voice.bus == &"Effects"), "knocking on the wall itself is clear")
	Sounds.stop_all()
	Sounds.play(&"glass_break", Iso.to_screen(Vector2(-6, 0)))
	check((_playing()[0] as AudioStreamPlayer2D).bus == &"Effects", "on this side of it")


func _playing() -> Array:
	return Sounds.find_children("*", "AudioStreamPlayer2D", false, false).filter(func(voice: AudioStreamPlayer2D) -> bool: return voice.playing)


func test_voices_are_limited() -> void:
	var player := add_player()
	Sounds.listener = player
	for _i in 10:
		Sounds.play(&"glass_break", Vector2.ZERO)
	check(Sounds.count_playing() == 1, "ten at the same moment are one: %d" % Sounds.count_playing())
	for _i in 6:
		OS.delay_msec(45)
		Sounds.play(&"far_howl", Vector2.ZERO)
	check(Sounds.count_playing() == 2, "its own limit holds: %d" % Sounds.count_playing())
	var ids := SoundBank.get_all().keys()
	for id: StringName in ids:
		if not String(id).ends_with("_loop"):
			Sounds.play(id, Vector2.ZERO)
	check(Sounds.count_playing() <= 24, "%d voices" % Sounds.count_playing())
	OS.delay_msec(60)
	var heard: Array[StringName] = []
	var note := func(event: SoundEvent, _at: Vector2) -> void: heard.append(event.id)
	Sounds.played.connect(note)
	Sounds.play(&"player_hurt", Vector2.ZERO)
	Sounds.played.disconnect(note)
	check(heard == [&"player_hurt"], "something important always gets a voice")
	Sounds.stop_all()
	check(Sounds.count_playing() == 0, "silence")


func test_loops_belong_to_their_owner() -> void:
	var player := add_player()
	Sounds.listener = player
	var fire := Node2D.new()
	add_child(fire)
	Sounds.start_loop(&"fire_loop", fire)
	Sounds.start_loop(&"fire_loop", fire)
	check(Sounds.has_loop(fire) and _playing().size() == 1, "one loop per owner: %d" % _playing().size())
	fire.global_position = Iso.to_screen(Vector2(4, 0))
	await seconds(0.05)
	check((_playing()[0] as AudioStreamPlayer2D).position.distance_to(Vector2(128, 0)) < 0.1, "it moves along")
	Sounds.stop_loop(fire)
	await seconds(0.05)
	check(_playing().is_empty() and not Sounds.has_loop(fire), "stopped")
	Sounds.start_loop(&"fire_loop", fire)
	fire.free()
	await seconds(0.05)
	check(_playing().is_empty(), "ends with its owner")


# --- ambience -----------------------------------------------------------------------------------------------

func test_ambience_follows_wind_and_walls() -> void:
	var main := await start_game()
	await remove_zombies(main)
	var ambience := main.get_node(^"Ambience") as Ambience
	put(main.player, Vector2(20, 20))
	ambience.wind = 0.1
	await seconds(0.2)
	var calm := ambience.get_target_level(&"wind_loop")
	check(not ambience.is_indoors and calm > 0.2 and ambience.get_target_level(&"storm_loop") == 0.0 and ambience.get_target_level(&"room_loop") == 0.0, "a calm day outside")
	ambience.wind = 1.0
	check(ambience.get_target_level(&"storm_loop") == 1.0 and ambience.get_target_level(&"wind_loop") > calm, "a storm")
	put(main.player, Vector2(9.5, 9.0))
	await seconds(0.2)
	check(ambience.is_indoors and ambience.get_target_level(&"storm_loop") <= 0.5 and ambience.get_target_level(&"room_loop") == 1.0, "the same storm from inside")
	await seconds(2.0)
	var filter := AudioServer.get_bus_effect(AudioServer.get_bus_index(&"Ambience"), 0) as AudioEffectLowPassFilter
	check(filter.cutoff_hz < 600.0, "walls take the treble: %d Hz" % filter.cutoff_hz)
	put(main.player, Vector2(20, 20))
	await seconds(2.0)
	check(filter.cutoff_hz > 8000.0, "and give it back: %d Hz" % filter.cutoff_hz)


func test_distant_events_fit_the_moment() -> void:
	var ambience := Ambience.new()
	add_child(ambience)
	ambience.set_process(false)
	var seen := {}
	for hour in 24:
		for wind: float in [0.0, 0.5, 1.0]:
			for inside: bool in [false, true]:
				ambience.severity = float(hour % 2)
				ambience.hour = hour
				ambience.wind = wind
				ambience.is_indoors = inside
				for _i in 12:
					var event := ambience.pick_event()
					check(event != null and event.fits(hour, wind, inside, ambience.severity), "nothing fits at %d h, wind %.1f, inside %s" % [hour, wind, inside])
					seen[event.sound] = true
	var all := Array(ResourceLoader.list_directory("res://data/ambience")).map(func(file: String) -> StringName: return (load("res://data/ambience/" + file) as AmbientEvent).sound)
	check(all.size() >= 8 and all.all(func(sound: StringName) -> bool: return seen.has(sound)), "all of them come up: %s" % [seen.keys()])
	check(&"far_shot" not in all and &"far_blast" not in all, "shots are no mere ambience: they are events, and the zombies hear them")
	var night := AmbientEvent.new()
	night.from_hour = 20.0
	night.to_hour = 6.0
	for hour: float in [20.0, 23.9, 0.0, 5.9]:
		check(night.fits(hour, 0.0, false), "%.1f h is night" % hour)
	for hour: float in [6.0, 12.0, 19.9]:
		check(not night.fits(hour, 0.0, false), "%.1f h is day" % hour)


func test_distant_events_attract_nobody() -> void:
	var player := add_player()
	Sounds.listener = player
	Sounds.play_around(&"far_shot", 0.0, 20.0)
	check(Sounds.count_playing() == 1 and _noises.is_empty(), "%d voices, noises %s" % [Sounds.count_playing(), _radii()])
	player.global_position += Vector2(500, 0)
	await seconds(0.05)
	check((_playing()[0] as AudioStreamPlayer2D).position == Vector2(640, 0), "it stays in its direction when the player moves")


# --- volumes --------------------------------------------------------------------------------------------------

func test_volumes_are_kept() -> void:
	DeviceSettings.set_volume(&"Effects", 0.4)
	DeviceSettings.set_volume(&"Ambience", 0.0)
	var effects := AudioServer.get_bus_index(&"Effects")
	var ambience := AudioServer.get_bus_index(&"Ambience")
	check_near(AudioServer.get_bus_volume_db(effects), linear_to_db(0.16), 0.1, "applied to the bus")
	check(AudioServer.is_bus_mute(ambience) and not AudioServer.is_bus_mute(effects), "0 is silence")
	AudioServer.set_bus_volume_db(effects, 0.0)
	AudioServer.set_bus_mute(ambience, false)
	DeviceSettings.load_file()
	check_near(DeviceSettings.get_volume(&"Effects"), 0.4, 0.001, "read back")
	check_near(AudioServer.get_bus_volume_db(effects), linear_to_db(0.16), 0.1, "and applied again")
	check(AudioServer.is_bus_mute(ambience), "silence too")
	DeviceSettings.set_volume(&"Effects", 7.0)
	check(DeviceSettings.get_volume(&"Effects") == 1.0, "limited to 1")


func test_a_broken_settings_file_gives_defaults() -> void:
	DeviceSettings.set_volume(&"Master", 0.2)
	for content: String in ["[volume]\nmaster=\"loud\"\neffects=[1,2]\n", "[volume]\nmaster=-4\n", ""]:
		var file := FileAccess.open(DeviceSettings.path, FileAccess.WRITE)
		file.store_string(content)
		file.close()
		DeviceSettings.load_file()
		check(DeviceSettings.get_volume(&"Master") == (0.0 if "-4" in content else 1.0), "%s -> %.2f" % [content.c_escape(), DeviceSettings.get_volume(&"Master")])
	DirAccess.remove_absolute(DeviceSettings.path)
	DeviceSettings.load_file()
	for bus in DeviceSettings.DEFAULT_VOLUMES:
		check(DeviceSettings.get_volume(bus) == 1.0, "%s without a file" % bus)


func test_volume_buttons() -> void:
	var main := await start_game()
	for touch_mode: bool in [false, true]:
		main.set_touch_mode(touch_mode)
		main.set_paused(true)
		var menu := main.menu
		(menu.get_node(^"%Settings") as Button).pressed.emit()
		var panel := menu.get_node(^"%SettingsPanel") as SettingsPanel
		await get_tree().process_frame
		await get_tree().process_frame
		check(panel.visible and menu.is_in_panel() and not (menu.get_node(^"%Buttons") as Control).is_visible_in_tree(), "the panel replaces the buttons")
		check(not (menu.get_node(^"%Title") as Control).is_visible_in_tree(), "and the title")
		var view := get_viewport().get_visible_rect()
		check(view.encloses(panel.get_global_rect()), "it fits on the screen: %s in %s" % [panel.get_global_rect(), view])
		for button: Button in panel.find_children("*", "Button", true, false):
			check(button.size.y >= (40.0 if touch_mode else 18.0), "%s is large enough: %s" % [button.name, button.size])
		var less := panel.find_child("EffectsLess", true, false) as Button
		var more := panel.find_child("EffectsMore", true, false) as Button
		for _i in 3:
			less.pressed.emit()
		check_near(DeviceSettings.get_volume(&"Effects"), 0.7, 0.001, "three steps down")
		for _i in 5:
			more.pressed.emit()
		check(DeviceSettings.get_volume(&"Effects") == 1.0, "and up again, no further than full")
		await tap_key(KEY_ESCAPE)
		check((menu.get_node(^"%Title") as Control).is_visible_in_tree(), "the title is back")
		check(not panel.visible and get_tree().paused, "Esc leaves the panel, not the pause")
		main.set_paused(false)
