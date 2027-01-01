extends Node
## Plays the real main scene and saves screenshots for eyeballing art and layout.
##
##   godot --path . --rendering-driver opengl3 --fixed-fps 60 tests/capture.tscn -- --out=/tmp/shots [--only=yard,shop]

const SHOTS := {
	courtyard = {tile = Vector2(10.0, 12.6)},
	entrance = {tile = Vector2(6.6, 11.0)},
	inside = {tile = Vector2(7.0, 4.6)},
	flat = {tile = Vector2(12.5, 8.6)},
	behind = {tile = Vector2(9.0, 2.8)},
	street = {tile = Vector2(20.0, 20.5)},
	shop = {tile = Vector2(29.5, 16.5)},
	shop_inside = {tile = Vector2(30.5, 13.4)},
	yard = {tile = Vector2(6.4, 28.6)},
	yard_east = {tile = Vector2(32.0, 31.6)},
	behind_ger = {tile = Vector2(3.5, 30.2)},
	corner = {tile = Vector2(39.0, 39.0)},
	# On the upper floors of the block, in tiles from its corner
	stairs = {tile = Vector2(10.4, 8.6), stage = "stairs"},
	floor_2 = {level = 1, tile = Vector2(6.6, 3.5)},
	floor_2_twins = {level = 1, tile = Vector2(4.9, 2.4)},
	floor_2_door = {level = 1, tile = Vector2(4.6, 3.4)},
	floor_3 = {level = 2, tile = Vector2(6.4, 3.5)},
	floor_3_shared = {level = 2, tile = Vector2(2.4, 1.5)},
	floor_3_rope = {level = 2, tile = Vector2(3.7, 5.3)},
	floor_4 = {level = 3, tile = Vector2(8.6, 4.8)},
	floor_4_sick = {level = 3, tile = Vector2(11.3, 1.9)},
	floor_5 = {level = 4, tile = Vector2(6.8, 2.6)},
	floor_5_radio = {level = 4, tile = Vector2(2.2, 1.4)},
	floor_5_sign = {level = 4, tile = Vector2(12.3, 5.3)},
	floor_5_night = {level = 4, tile = Vector2(2.2, 1.4), hour = 22.0, stage = "flashlight"},
	floor_4_storm = {level = 3, tile = Vector2(8.6, 4.8), weather = "snowstorm"},
	# Furniture and vehicles that somebody has been through
	searched_flat = {tile = Vector2(4.6, 5.6), stage = "searched"},
	searched_yard = {tile = Vector2(10.0, 12.6), stage = "searched"},
	searched_street = {tile = Vector2(20.0, 20.5), stage = "searched"},
	searched_floor = {level = 1, tile = Vector2(9.6, 1.9), stage = "searched"},
	searched_clinic = {tile = Vector2(40.4, 15.4), stage = "searched"},
	# Somebody in the window of the family's living room, from inside and from the street
	climbing = {tile = Vector2(46.4, 31.4), stage = "climbing"},
	climbing_boards = {tile = Vector2(46.4, 31.4), stage = "climbing_boards"},
	climbing_outside = {tile = Vector2(50.2, 34.6), stage = "climbing_outside"},
	# Somebody on the stairs, from below and from above
	from_below = {level = 2, tile = Vector2(8.2, 3.2), stage = "from_below"},
	from_above = {level = 2, tile = Vector2(8.6, 3.4), stage = "from_above"},
	# What happens by itself
	event_lamp = {tile = Vector2(24.8, 20.6), hour = 21.0, stage = "event_lamp"},
	event_lamp_above = {level = 2, tile = Vector2(4.6, 0.8), hour = 21.0, stage = "event_lamp"},
	event_trail = {tile = Vector2(27.0, 27.0), weather = "clear", stage = "event_trail"},
	event_squall = {tile = Vector2(27.0, 21.0), weather = "squall", stage = "event_squall"},
	event_radio = {tile = Vector2(48.6, 31.6), hour = 19.0, stage = "event_radio"},
	event_ham = {level = 4, tile = Vector2(2.2, 1.6), hour = 19.0, stage = "event_ham"},
	event_rifleman = {tile = Vector2(52.4, 22.4), stage = "event_rifleman"},
	overview = {tile = Vector2(20.0, 22.0), zoom_steps = -1},
	debug = {tile = Vector2(12.0, 18.0), debug = true},
	chase = {tile = Vector2(20.0, 20.0), stage = "chase"},
	shove = {tile = Vector2(20.0, 20.0), stage = "shove"},
	fight = {tile = Vector2(20.0, 20.0), stage = "fight"},
	miss = {tile = Vector2(20.0, 20.0), stage = "miss"},
	night_street = {tile = Vector2(20.0, 20.5), hour = 22.0, stage = "strollers"},
	door = {tile = Vector2(4.6, 8.3), stage = "door"},
	windows = {tile = Vector2(6.6, 10.9), stage = "windows"},
	windows_inside = {tile = Vector2(4.6, 5.6)},
	shop_windows = {tile = Vector2(29.5, 16.5)},
	dawn = {tile = Vector2(10.0, 12.6), hour = 8.3},
	dusk = {tile = Vector2(29.5, 16.5), hour = 17.3},
	night = {tile = Vector2(10.0, 12.6), hour = 22.0},
	flashlight = {tile = Vector2(12.0, 14.0), hour = 22.0, stage = "flashlight"},
	flashlight_inside = {tile = Vector2(8.6, 9.0), hour = 22.0, stage = "flashlight"},
	volumes = {tile = Vector2(20.0, 20.0), stage = "volumes"},
	ger = {tile = Vector2(7.4, 36.2)},
	ger_inside = {tile = Vector2(5.9, 33.5), hour = 20.0, stage = "fires"},
	ger_b_inside = {tile = Vector2(15.7, 33.2), stage = "fires"},
	stove = {tile = Vector2(5.55, 5.3), hour = 20.0, stage = "fires"},
	fireplace = {tile = Vector2(30.6, 13.3), hour = 20.0, stage = "fires"},
	fire_barrel = {tile = Vector2(13.4, 18.3), hour = 20.0, stage = "fires"},
	snowfall = {tile = Vector2(20.0, 20.5), weather = "snowfall"},
	snowstorm = {tile = Vector2(20.0, 20.5), weather = "snowstorm"},
	storm_night = {tile = Vector2(13.4, 18.3), hour = 22.0, weather = "snowstorm", stage = "fires"},
	freezing = {tile = Vector2(20.0, 20.5), weather = "snowstorm", stage = "freezing"},
	bus_stop = {tile = Vector2(16.4, 17.8)},
	garage = {tile = Vector2(31.5, 5.0)},
	garage_front = {tile = Vector2(32.6, 7.6)},
	bathroom = {tile = Vector2(8.6, 9.6)},
	caretaker = {tile = Vector2(9.6, 7.2)},
	ger_c_inside = {tile = Vector2(35.0, 31.0)},
	ger_d = {tile = Vector2(36.4, 35.4)},
	gap = {tile = Vector2(12.2, 32.6)},
	kiosk = {tile = Vector2(30.6, 18.9)},
	note = {tile = Vector2(5.4, 9.0), stage = "note"},
	bedtime = {tile = Vector2(5.0, 32.9), hour = 21.0, stage = "bedtime"},
	asleep = {tile = Vector2(5.0, 32.9), hour = 21.0, stage = "asleep"},
	splinters = {tile = Vector2(4.9, 5.9), stage = "splinters"},
	downed = {tile = Vector2(12.0, 13.4), stage = "downed"},
	trouble = {tile = Vector2(20.0, 20.5), hour = 16.4, stage = "trouble"},
	inventory = {tile = Vector2(20.0, 20.0), stage = "inventory"},
	unpack = {tile = Vector2(50.2, 31.0), stage = "unpack"},
	unpack_kit = {tile = Vector2(50.2, 31.0), stage = "unpack_kit"},
	container = {tile = Vector2(20.0, 20.0), stage = "container"},
	compare = {tile = Vector2(20.0, 20.0), stage = "compare"},
	hover = {tile = Vector2(20.0, 20.0), stage = "hover"},
	settings = {tile = Vector2(20.0, 20.0), stage = "volumes"},
	help = {tile = Vector2(20.0, 20.0), stage = "help"},
	load_sure = {tile = Vector2(20.0, 20.0), stage = "load_sure"},
	summary = {tile = Vector2(20.0, 20.0), hour = 15.2, stage = "summary"},
	title = {tile = Vector2(20.0, 20.0), stage = "title"},
	paused = {tile = Vector2(20.0, 20.0), stage = "paused"},
	reader = {tile = Vector2(20.0, 20.0), stage = "reader"},
	rules = {tile = Vector2(20.0, 20.0), stage = "rules"},
	home_street = {tile = Vector2(47.0, 24.0)},
	home_yard = {tile = Vector2(52.6, 32.6)},
	home = {tile = Vector2(46.6, 31.6)},
	home_children = {tile = Vector2(44.5, 28.6)},
	home_store = {tile = Vector2(50.0, 28.6)},
	home_night = {tile = Vector2(46.6, 31.6), hour = 22.0, stage = "fires"},
	home_out_night = {tile = Vector2(53.0, 32.2), hour = 21.0, stage = "fires"},
	neighbour = {tile = Vector2(50.0, 15.2)},
	clinic = {tile = Vector2(40.6, 17.8)},
	clinic_inside = {tile = Vector2(40.4, 15.4)},
	warehouse = {tile = Vector2(20.6, 6.8)},
	warehouse_inside = {tile = Vector2(20.4, 3.6)},
	sister = {tile = Vector2(45.6, 31.9), stage = "sister"},
	sister_give = {tile = Vector2(45.6, 31.9), stage = "sister_give"},
	sister_with = {tile = Vector2(45.6, 31.9), stage = "sister_with"},
	race = {tile = Vector2(45.6, 31.9), stage = "race"},
	sister_ask = {tile = Vector2(45.6, 31.9), hour = 17.0, stage = "sister_ask"},
	talk = {tile = Vector2(45.6, 31.9), hour = 18.5, stage = "talk"},
	her_hug = {tile = Vector2(45.6, 32.3), hour = 18.5, stage = "her_hug"},
	her_nestle = {tile = Vector2(45.6, 32.3), hour = 18.5, stage = "her_nestle"},
	her_cold = {tile = Vector2(45.6, 32.3), hour = 11.0, stage = "her_cold"},
	her_low = {tile = Vector2(45.6, 32.3), hour = 11.0, stage = "her_low"},
	tracks = {tile = Vector2(19.8, 5.8), stage = "tracks"},
	tracks_of_zombies = {tile = Vector2(20.4, 7.4), stage = "tracks_of_zombies"},
	tracks_yard = {tile = Vector2(12.6, 14.6), stage = "tracks"},
	tracks_fading = {tile = Vector2(19.8, 5.8), stage = "tracks_fading"},
	tracks_storm = {tile = Vector2(19.8, 5.8), weather = "snowstorm", stage = "tracks"},
	tracks_drift = {tile = Vector2(25.6, 3.0), stage = "tracks"},
	tracks_night = {tile = Vector2(19.8, 5.8), hour = 22.0, stage = "tracks"},
	home_stove = {tile = Vector2(46.9, 31.2), stage = "home_stove"},
	stove_cook = {tile = Vector2(46.9, 31.2), stage = "stove_cook"},
	work = {tile = Vector2(50.2, 31.0), stage = "work"},
	craft_bench = {tile = Vector2(50.2, 31.0), stage = "craft_bench"},
	craft_hand = {tile = Vector2(20.0, 20.0), stage = "craft_hand"},
	craft_mend = {tile = Vector2(50.2, 31.0), stage = "craft_mend"},
	craft_apart = {tile = Vector2(50.2, 31.0), stage = "craft_apart"},
	new_things = {tile = Vector2(50.0, 31.6), stage = "new_things"},
	new_kitchen = {tile = Vector2(46.6, 32.4), stage = "new_things"},
	stakes = {tile = Vector2(51.6, 23.4), stage = "new_things"},
	tool_wall = {tile = Vector2(49.8, 28.2), stage = "new_things"},
	stripped = {tile = Vector2(20.8, 14.4), stage = "stripped"},
	hero_today = {tile = Vector2(20.0, 20.0), hour = 10.0, stage = "hero_today"},
	hero_skills = {tile = Vector2(20.0, 20.0), hour = 10.0, stage = "hero_skills"},
	hero_one = {tile = Vector2(20.0, 20.0), hour = 10.0, stage = "hero_one"},
	hero_deeds = {tile = Vector2(20.0, 20.0), hour = 10.0, stage = "hero_deeds"},
	shiver = {tile = Vector2(20.0, 20.0), hour = 10.0, stage = "shiver"},
	plans = {tile = Vector2(20.0, 20.0), hour = 10.0, stage = "plans"},
	crafted = {tile = Vector2(20.0, 20.0), stage = "crafted"},
	house = {tile = Vector2(50.2, 31.0), stage = "house"},
	working = {tile = Vector2(50.2, 31.0), stage = "working"},
	built = {tile = Vector2(52.6, 32.6), stage = "built"},
	improved = {tile = Vector2(46.6, 31.6), stage = "built"},
	card = {tile = Vector2(46.6, 31.6), stage = "card"},
	morning = {tile = Vector2(46.6, 31.6), hour = 32.6, stage = "morning"},
	mind = {tile = Vector2(46.6, 31.6), stage = "mind"},
	searching = {tile = Vector2(3.4, 5.0), look = Vector2(1, -1), stage = "use"},
	looking_out = {tile = Vector2(10.5, 4.7), look = Vector2(1, -1), stage = "use"},
	looking_in = {tile = Vector2(15.5, 10.6), look = Vector2(1, -1), stage = "use"},
	pick_up = {tile = Vector2(20.0, 20.0), look = Vector2(1, 0), stage = "pick_up"},
	opening = {tile = Vector2(9.5, 10.62), look = Vector2(0, -1), stage = "opening"},
	locked = {tile = Vector2(29.5, 12.6), look = Vector2(1, -1), stage = "locked"},
	dead = {tile = Vector2(20.0, 20.0), stage = "dead"},
	dressed = {tile = Vector2(20.0, 20.5), look = Vector2(1, 1), stage = "dressed"},
	dressed_night = {tile = Vector2(20.0, 20.5), look = Vector2(-1, -1), hour = 22.0, stage = "dressed"},
	dressed_work = {tile = Vector2(20.0, 20.5), look = Vector2(1, 1), stage = "dressed_work"},
	pockets = {tile = Vector2(20.0, 20.5), look = Vector2(1, 0.4), stage = "pockets"},
	wounded = {tile = Vector2(20.0, 20.5), look = Vector2(1, 1), stage = "wounded"},
	bandaged = {tile = Vector2(20.0, 20.5), look = Vector2(1, 1), stage = "bandaged"},
	out_of_breath = {tile = Vector2(20.0, 20.5), look = Vector2(1, 0), stage = "out_of_breath"},
}


func _ready() -> void:
	var out := "user://shots"
	var only := PackedStringArray()
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--out="):
			out = argument.trim_prefix("--out=")
		elif argument.begins_with("--only="):
			only = argument.trim_prefix("--only=").split(",")
	SaveFile.directory = out.path_join("saves")
	DeviceSettings.path = out.path_join("settings.cfg")
	SaveFile.delete()
	DirAccess.make_dir_recursive_absolute(out)
	var main := (load("res://main/main.tscn") as PackedScene).instantiate() as Main
	main.first_settings = SandboxSettings.new()
	add_child(main)
	for _i in 3:
		await get_tree().process_frame
	main.card.close()                        # the prologue has its own picture
	main.events.is_paused = true             # only when it is wanted
	RenderingServer.render_loop_enabled = false
	for shot: String in SHOTS:
		if not only.is_empty() and shot not in only:
			continue
		var info: Dictionary = SHOTS[shot]
		main.card.close()
		main.speech.clear()
		main._close_panels()
		main.player.interaction.drop()
		main.set_paused(false)
		main.clock.minutes = info.get("hour", 11.0) * 60.0
		main.weather.set_type(WeatherType.find(StringName(info.get("weather", "overcast"))), 100.0, true)
		main.player.body_temperature.set_value(37.0)
		main.player.health.current = 100.0
		var storeys := main.district.storeys
		var level: int = info.get("level", 0)
		if level != storeys.level:
			storeys.go_to(main.player, level)
		main.player.global_position = storeys.get_point(level, info.tile) if level > 0 else Iso.tile_to_screen(info.tile)
		main.player.reset_physics_interpolation()
		if info.has("look"):
			main.player.face((info.look as Vector2).normalized())
			main.player.interactor.look = main.player.motion.heading
		main.camera.snap_to_target()
		main.camera.step_zoom(info.get("zoom_steps", 0))
		main.debug.set_active(info.get("debug", false))
		for _i in 32:
			await get_tree().physics_frame
		await _stage(main, info.get("stage", ""))
		if main.menu.visible or main.is_reading() or main.card.visible:
			await _frames(16)                    # panels fade in
		elif main.speech.get_area().has_area():
			await _frames(12)                    # and so do words
		RenderingServer.render_loop_enabled = true
		for _i in 5:
			await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out, shot])
		RenderingServer.render_loop_enabled = false        # nobody looks until the next picture, and drawing is slow
		print("%s: %d draw calls" % [shot, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)])
		main.camera.step_zoom(-info.get("zoom_steps", 0))
	get_tree().quit()


## Sets up the moments that need zombies or an overlay. "dead" must come last.
func _stage(main: Main, stage: String) -> void:
	var at := main.player.global_position
	var config := load("res://entities/zombie/walker.tres") as ZombieConfig
	match stage:
		"event_lamp":
			var here := main.district.storeys.fold(at, 0)
			var lamps := main.get_tree().get_nodes_in_group(&"street_lamps")
			lamps.sort_custom(func(a: StreetLamp, b: StreetLamp) -> bool: return Iso.distance(a.global_position, here) < Iso.distance(b.global_position, here))
			(lamps[0] as StreetLamp).burn(60.0)
			main.spawn_zombie((lamps[0] as StreetLamp).global_position + Iso.tile_to_screen(Vector2(-1.2, 0.5)), config)
			main.spawn_zombie((lamps[0] as StreetLamp).global_position + Iso.tile_to_screen(Vector2(0.4, 1.3)), config)
			await _frames(20)
			main.story.remark(&"lamp")
			await _frames(8)
		"event_trail":
			var footprints := Footprints.find(main)
			for number in 20:
				main.events.rng.seed = number
				if main.events.work.run("trail", "lost footprints"):
					break
			var found: Array = main.events.work.save_state().filter(func(find: Array) -> bool: return find[2] == "footprints")
			if not found.is_empty():
				main.player.global_position = Vector2(found[0][0], found[0][1]) + Vector2(24, 14)
			print("trail: ", footprints.get_count(), " ", found)
			main.player.reset_physics_interpolation()
			main.camera.snap_to_target()
			await _frames(20)
			main.events.work.look_around()
			await _frames(8)
		"event_squall":
			main.speech.clear()
			main.story.remark(&"squall")
			await _frames(8)
		"event_radio", "event_ham":
			for radio: Node2D in main.get_tree().get_nodes_in_group(&"radios"):
				if Storeys.level_of(radio, radio.global_position) == main.district.storeys.level:
					main.player.global_position = PathFollower.nearest_walkable(main.player, radio.global_position + Iso.tile_to_screen(Vector2(0.4, 1.3)))
			main.player.reset_physics_interpolation()
			main.camera.snap_to_target()
			await _frames(20)
			main.speech.clear()
			main.events.let_happen(main.events.find_event(&"radio_voice" if stage == "event_radio" else &"ham_voice"))
			await _frames(8)
		"event_rifleman":
			main.player.global_position = Iso.tile_to_screen(Vector2(12.0, 34.0))
			main.camera.snap_to_target()
			await _frames(4)
			main.events.work.run("leave", "rifleman_bag east rifleman")
			main.player.global_position = at
			main.player.reset_physics_interpolation()
			main.camera.snap_to_target()
			await _frames(12)
			main.speech.clear()
			main.events.work.look_around()
			await _frames(8)
		"stairs":
			(main.get_tree().get_first_node_in_group(&"stairs") as Stairs).clear()
		"sister", "sister_give", "sister_ask", "sister_with", "race", "talk":
			for id: StringName in [&"canned_beef", &"chocolate", &"crayons", &"toy_horse", &"aaruul", &"boortsog", &"hot_soup"]:
				main.player.inventory.grid.add(ItemDatabase.make(id))
			main.sister.mind.begin(&"read")
			main.sister.appear_at(main.sister.mind.spot)
			for _i in 30:
				await get_tree().physics_frame
			main.player.global_position = PathFollower.nearest_walkable(main.player, main.sister.global_position + Iso.to_screen(Vector2(1.0, 0.2)))
			main.player.reset_physics_interpolation()
			main.camera.snap_to_target()
			main.sister.needs.satiety = 34.0
			main.sister.needs.joy = 58.0
			main.sister.needs.refresh()
			main.speech.clear()
			main.sister_panel.close()
			if stage == "talk":
				main.sister.mind.hold()
				var line: DialogueLine = null
				while line == null or line.choices.is_empty():
					line = main.story.book.pick(&"talk", Facts.of(main), main.clock.minutes)
					main.story.book.remember(line, main.clock.minutes)
				main.talk_panel.show_line(line, "SPEAKER_HER")
				while main.talk_panel.get_node(^"%Next").visible:
					main.talk_panel.go_on()
				return
			main.sister_panel.open(main.sister)
			if stage == "sister_give":
				main.sister_panel.press("give")
				main.sister_panel.press("give_crayons")
			elif stage == "sister_ask":
				main.sister_panel.press("ask")
			elif stage in ["sister_with", "race"]:
				main.sister.gifts.append(&"shagai")
				main.sister_panel.press("together")
				if stage == "race":
					main.sister_panel.press("race")
					while main.race_panel.get_phase() != RacePanel.Phase.HIS_TURN:
						await get_tree().process_frame
		"her_hug", "her_nestle":
			await _put_her_beside_him(main)
			main.sister.hold.begin(&"embrace" if stage == "her_hug" else &"nestle")
			await _frames(60)
		"her_cold", "her_low":
			await _put_her_beside_him(main)
			if stage == "her_cold":
				main.sister.home.get_stove().load_state({fuel = 0.0})
				main.sister.needs.warmth = 30.0
			else:
				main.sister.needs.joy = 10.0
				main.sister.needs.air = 15.0
				main.sister.needs.warmth = 90.0
			main.sister.needs.refresh()
			main.sister.stand()
			main.speech.clear()
			await _frames(20)
		"use":
			main.player.try_interact()
			await _frames(50)
		"opening":
			main.player.try_interact()
			await _frames(12)
		"pick_up":
			main.item_drops.drop(ItemDatabase.make(&"bandage", 2), at + Iso.to_screen(Vector2(0.9, 0.2)))
			await _frames(20)
		"locked":
			main.player.try_interact()
			await _frames(40)
			main.player.try_interact()
			await _frames(6)
		"home_stove", "stove_cook":
			for id: StringName in [&"borts", &"flour", &"firewood", &"instant_noodles"]:
				main.player.inventory.grid.add(ItemDatabase.make(id))
			main.player.stove_opened.emit(main.sister.home.get_stove())
			if stage == "stove_cook":
				main.stove_panel.press("cook_soup_borts")
		"work", "house", "working":
			for id: StringName in [&"wooden_plank", &"nails", &"felt", &"sheet_metal"]:
				main.player.inventory.grid.add(ItemDatabase.make(id))
			main.player.toolbox_opened.emit(main.sister.home.building.find_children("*", "Toolbox", true, false)[0])
			if stage != "house":
				main.work_panel.press("build_door" if stage == "work" else "build_insulation")
			if stage == "working":
				for _i in 3:
					main.player.inventory.grid.add(ItemDatabase.make(&"felt"))
				main.work_panel._refresh()
				main.work_panel._act()
		"built":
			for upgrade in Home.get_upgrades():
				for _level in upgrade.levels:
					main.sister.home.build(upgrade)
		"card":
			main.story.card_wanted.emit("CHAPTER_2", StoryBook.find_chapter(2).pages)
			await get_tree().create_timer(1.0).timeout
		"morning":
			main.speech.clear()
			await _frames(20)
		"mind":
			main.story.look(5.0)
			main.set_paused(true)
		"trouble":                              # everything is running low at once
			_arm(main.player, &"axe")
			main.player.inventory.get_equipped(ItemDefinition.Slot.HAND).durability *= 0.12
			main.player.health.current = 27.0
			main.player.health.changed.emit(27.0, 100.0)
			main.player.needs.set_values(18.0, 0.0)
			main.player.body_temperature.set_value(33.6)
			main.player.rest.set_value(9.0)
			main.player.stamina.restore(12.0, true)
			main.player.inventory.notify_equipment(ItemDefinition.Slot.HAND)
			await _frames(40)
		"splinters":
			for piece: Breakable in get_tree().get_nodes_in_group(&"furniture"):
				if Iso.distance((piece.get_parent() as Node2D).global_position, at) < 2.5:
					piece.receive_hit(1000.0, main.player)
			await _frames(60)
		"bedtime", "asleep":
			main.player.rest.set_value(25.0)
			var spot := main.district.find_child("GerA", true, false).find_children("*", "RestSpot", true, false)[0] as RestSpot
			main.rest_panel.close()
			main.rest_panel.open(spot)
			if stage == "asleep":
				for zombie in get_tree().get_nodes_in_group(&"zombies"):
					zombie.queue_free()
				await _frames(2)
				if not main.player.sleep.fall_asleep(spot):
					push_warning("Cannot sleep")
			await _frames(60)
		"chase":
			for offset: Vector2 in [Vector2(3.0, 0.5), Vector2(2.2, 2.6), Vector2(-1.2, 3.4)]:
				main.spawn_zombie(at + Iso.tile_to_screen(offset), config)
			await _frames(100)
		"shove":
			var press := InputEventAction.new()
			press.action = &"attack"
			press.pressed = true
			for offset: Vector2 in [Vector2(0.55, 0.45), Vector2(-0.1, 0.8)]:
				main.spawn_zombie(at + Iso.tile_to_screen(offset), config)
			await _frames(2)
			Input.parse_input_event(press)
			await _frames(12)
		"pockets":
			_dress(main.player, [])
		"dressed":
			_dress(main.player, [&"hiking_pack", &"winter_deel", &"fur_hat", &"axe"])
			await _frames(6)
		"dressed_work":
			_dress(main.player, [&"rucksack", &"leather_jacket", &"hard_hat", &"frying_pan"])
			await _frames(6)
		"wounded", "bandaged":
			_dress(main.player, [&"rucksack"])
			main.player.health.restore(24.0 if stage == "wounded" else 45.0)
			main.player.injuries.restore(stage == "wounded", stage == "bandaged")
			await _frames(60)
		"out_of_breath":
			main.player.stamina.restore(0.0, true)
			await _frames(50)
		"fight":
			_arm(main.player, &"axe")
			for offset: Vector2 in [Vector2(-1.6, 1.2), Vector2(1.9, 1.7), Vector2(0.2, -2.2)]:
				main.spawn_zombie(at + Iso.tile_to_screen(offset), config).health.take_damage(500.0)
			await _frames(70)
			for offset: Vector2 in [Vector2(0.75, 0.15), Vector2(2.2, -0.6)]:
				main.spawn_zombie(at + Iso.tile_to_screen(offset), config)
			await _frames(3)
			main.player.try_attack(Vector2(0.9, 0.4))
			await _frames(24)
		"miss":
			_arm(main.player, &"crowbar")
			await _frames(20)
			main.player.try_attack(Vector2(0.9, 0.4))
			await _frames(roundi(main.player.melee.get_weapon().hit_time * 60.0) + 1)
		"strollers":
			for offset: Vector2 in [Vector2(-3.4, 1.2), Vector2(3.9, 1.7), Vector2(0.2, -4.2), Vector2(-1.0, 4.0)]:
				main.spawn_zombie(at + Iso.tile_to_screen(offset), config)
			await _frames(6)
		"downed":
			_arm(main.player, &"frying_pan")
			for offset: Vector2 in [Vector2(0.8, 0.5), Vector2(-0.4, 1.0), Vector2(2.6, 0.2)]:
				var zombie := main.spawn_zombie(at + Iso.tile_to_screen(offset), config)
				if offset.x < 2.0:
					zombie.receive_shove(offset, 500.0)
			await _frames(50)
			main.player.try_attack(Vector2(0.9, 0.4))
			await _frames(20)
		"door":
			_arm(main.player, &"crowbar")
			var doors: Array[Node] = main.district.find_children("*", "Door", true, false)
			for i in doors.size():
				(doors[i] as Door).receive_hit(1000.0 if i % 2 == 0 else (doors[i] as Door).health.maximum * 0.7, main.player)
			await _frames(30)
		"windows":
			for window: WindowPane in get_tree().get_nodes_in_group(&"windows"):
				if window.cell.x % 2 == 1:
					window.receive_hit(10.0, main.player)
			await _frames(4)
		"volumes":
			main.set_paused(true)
			(main.menu.get_node(^"%Settings") as Button).pressed.emit()
			await _frames(3)
		"help":
			main.set_paused(true)
			(main.menu.get_node(^"Safe/Page/State/Card/Rows/Read/Buttons") as Button).pressed.emit()
			await _frames(3)
		"load_sure":
			main.save_game()
			main.set_paused(true)
			(main.menu.get_node(^"%Load") as Button).pressed.emit()
			await _frames(3)
		"flashlight":
			_arm(main.player, &"flashlight")
			main.player.face(Vector2(1, -0.5))
			for offset: Vector2 in [Vector2(4.0, -1.5), Vector2(-3.0, 3.4)]:
				main.spawn_zombie(at + Iso.tile_to_screen(offset), config)
			await _frames(20)
		"fires":
			for fire: HeatSource in get_tree().get_nodes_in_group(&"heat_sources"):
				fire.load_state({fuel = 200.0, is_burning = true})
			await _frames(30)
		"freezing":
			main.player.body_temperature.set_value(32.4)
			await _frames(30)
		"climbing", "climbing_boards", "climbing_outside":
			for zombie in main.get_tree().get_nodes_in_group(&"zombies"):
				zombie.queue_free()
			var house := Home.find(main).building
			var somebody := main.spawn_zombie(house.to_global(Iso.tile_to_screen(Vector2(4.6, 7.2))), load("res://entities/zombie/walker.tres") as ZombieConfig)
			await _frames(4)
			if stage == "climbing_boards":
				for window in Home.find(main).get_windows():
					window.board_up()
			main.player.face(Iso.direction(main.player.global_position, somebody.global_position))
			somebody.perception.alert(house.to_global(Iso.tile_to_screen(Vector2(3.0, 4.5))))
			somebody.try_window(true)
			var climb := somebody.state as ZombieClimbState
			if stage == "climbing_outside":              # he is watching, and it would rather have him
				somebody.global_position = climb.outside
				climb.window.receive_hit(1.0, somebody)
				climb._climb()
			for _i in 900:
				await _frames(1)
				if climb == null or climb._over > 0.42 or (stage == "climbing_boards" and climb._blows > 2 and climb._blow_time > 0.35):
					break
		"from_below", "from_above":
			for zombie in main.get_tree().get_nodes_in_group(&"zombies"):
				zombie.queue_free()
			var block := main.district.storeys
			var side := 1 if stage == "from_above" else -1
			var coming := main.spawn_zombie(block.get_landing(block.level, block.level + side), load("res://entities/zombie/walker.tres") as ZombieConfig)
			coming.come_over(block.traffic._find_stairs(block.level, block.level + side), &"chase")
			await _frames(28)
			coming.set_physics_process(false)
		"searched":
			for container: LootContainer in main.get_tree().get_nodes_in_group(&"containers"):
				if not container.is_opened() and Iso.distance(container.global_position, at) < 14.0:
					container.load_state({items = []})
			await _frames(4)
		"unpack", "unpack_kit":
			main.player.inventory.load_dict({})
			_fill_bag(main.player.inventory)
			var chest := InventoryGrid.new(8, 6, 120.0)
			for id: StringName in [&"nails", &"wooden_plank", &"canned_beef", &"firewood", &"rag"]:
				chest.add(ItemDatabase.make(id, 3))
			main.player.inventory.grid.add(ItemDatabase.make(&"nails" if stage == "unpack" else &"first_aid_kit", 3))
			main.inventory_screen.open(chest, "CONTAINER_BIG_CHEST")
			main.inventory_screen.call(&"_select", main.player.inventory.grid.stacks[-1], main.player.inventory.grid)
			await _frames(30)
		"craft_bench", "craft_hand", "craft_mend", "craft_apart":
			_fill_bag(main.player.inventory)
			for id: StringName in [&"rag", &"wire", &"nails", &"wooden_plank", &"hammer", &"hare_pelt", &"felt"]:
				main.player.inventory.grid.add(ItemDatabase.make(id, 3, 0.5))
			if stage == "craft_hand":
				main.work_panel.open_in_hand()
			else:
				main.work_panel._open_at(main.sister.home.building.find_children("*", "Toolbox", true, false)[0])
				main.work_panel.turn_to(StringName(stage.trim_prefix("craft_")) if stage != "craft_bench" else &"make")
			await _frames(20)
		"new_things":
			for id: StringName in [&"bench", &"rack", &"jars", &"spikes", &"nails"]:
				main.sister.home.build(Home.find_upgrade(id))
			for ripener: Ripener in main.get_tree().get_nodes_in_group(&"ripeners"):
				ripener.load_state({ready_at = main.clock.minutes + 60.0})
			await _frames(20)
		"stripped":
			for salvage: Salvage in main.get_tree().get_nodes_in_group(&"salvage"):
				salvage.load_state({done = 99})
			var drops := ItemDrops.find(main.player)
			for thing: Array in [[&"supply_crate", &"canned_beef", Vector2(19.4, 15.4)], [&"branches", &"firewood", Vector2(21.6, 15.2)]]:
				drops.create_pile(Iso.tile_to_screen(thing[2]), &"", thing[0]).container.get_grid().add(ItemDatabase.make(thing[1]))
			await _frames(20)
		"shiver":
			for zombie in main.get_tree().get_nodes_in_group(&"zombies"):
				zombie.queue_free()
			main.player.body_temperature.set_value(35.5)
			main.day_plan.plans.assign({&"wood": false, &"cook": true, &"home_by_dark": false})
			main.player.deeds.add(&"chop", 3.0)
			await _frames(70)
		"hero_today", "hero_skills", "hero_one", "hero_deeds", "plans":
			for zombie in main.get_tree().get_nodes_in_group(&"zombies"):
				zombie.queue_free()
			for deed in DeedsComponent.ALL:
				main.player.deeds.add(deed, 1800.0 if deed in [&"walk", &"run"] else 7.0)
			main.player.deeds.today.clear()
			main.notices.clear()
			main.clock.minutes = (4.0 * 24.0 + 10.0) * 60.0
			main.day_plan.plans.assign({&"wood": false, &"cook": true, &"home_by_dark": false})
			main.player.deeds.add(&"chop", 3.0)
			main.player.deeds.add(&"cook", 2.0)
			main.story.counts[&"errand_open"] = 1
			await _frames(70)
			main.card.close()                # the chapter begins on that day
			await _frames(20)
			main.player.rest.set_value(25.0)
			if stage != "plans":
				main.hero_panel.open()
				main.hero_panel.turn_to(StringName(stage.trim_prefix("hero_")) if stage != "hero_one" else HeroPanel.SKILLS)
				if stage == "hero_one":
					main.hero_panel.choose("fight")
			await _frames(60)
		"crafted":
			main.player.inventory.load_dict({})
			for id: StringName in [&"fur_hat", &"plated_jacket", &"mittens", &"felt_boots", &"spear"]:
				main.player.inventory.grid.add(ItemDatabase.make(id))
				main.player.inventory.equip(main.player.inventory.grid.stacks[-1], main.player.inventory.grid)
			await _frames(20)
		"inventory", "container":
			_fill_bag(main.player.inventory)
			var box: InventoryGrid = null
			if stage == "container":
				box = InventoryGrid.new(6, 5, 60.0)
				for id: StringName in [&"axe", &"canned_beef", &"milk_tea", &"boortsog", &"hard_hat", &"painkillers"]:
					box.add(ItemDatabase.make(id, 3))
			main.inventory_screen.open(box, "CONTAINER_STORAGE_BOX")
			main.inventory_screen.call(&"_select", main.player.inventory.grid.stacks[0], main.player.inventory.grid)
			main.player.needs.set_values(30.0, 65.0)
			main.player.item_use.start(main.player.inventory.grid.stacks[0], main.player.inventory.grid)
			await _frames(30)
		"tracks_of_zombies":
			for zombie in main.get_tree().get_nodes_in_group(&"zombies"):
				zombie.queue_free()
			var ways := [[Vector2(16.8, 5.2), Vector2(22.6, 6.4)], [Vector2(17.0, 7.6), Vector2(21.8, 4.4)]]
			for way: Array in ways:
				var walker := main.spawn_zombie(Iso.tile_to_screen(way[0]), config)
				walker.config = config.duplicate()
				walker.config.vision_range = 0.1
				walker.change_state(&"roam")
				walker.walk_to(Iso.tile_to_screen(way[1]), 1.3)
			await _frames(330)
		"tracks", "tracks_fading":
			for zombie in get_tree().get_nodes_in_group(&"zombies"):
				zombie.queue_free()
			await _make_tracks(main.player)
			if stage == "tracks_fading":
				main.clock.advance(50.0)
				await _make_tracks(main.player)
		"compare", "hover":
			_fill_bag(main.player.inventory)
			var locker := InventoryGrid.new(6, 5, 60.0)
			for id: StringName in [&"axe", &"leather_jacket", &"canned_beef"]:
				locker.add(ItemDatabase.make(id))
			main.inventory_screen.open(locker, "CONTAINER_STORAGE_BOX")
			main.inventory_screen.call(&"_select", locker.stacks[0 if stage == "compare" else 2], locker)
			await _frames(20)
			if stage == "hover":
				var view := main.inventory_screen.get_node(^"%OtherGrid") as ItemGridView
				var motion := InputEventMouseMotion.new()
				motion.position = get_viewport().get_screen_transform() * (view.get_global_transform_with_canvas() * view.get_cell_centre(locker.stacks[1].cell))
				Input.parse_input_event(motion)
				RenderingServer.render_loop_enabled = true
				await _frames(50)
		"summary":                              # nothing selected, an empty box, everything a bit low
			_fill_bag(main.player.inventory)
			main.player.needs.set_values(30.0, 8.0)
			main.player.rest.set_value(30.0)
			main.inventory_screen.open(InventoryGrid.new(4, 4, 60.0), "CONTAINER_DESK")
			await _frames(90)
		"note":
			for note: Note in main.district.find_children("*", "Note", true, false):
				if note.text_key == "NOTE_FAMILY":
					note.interact(main.player)
			await _frames(3)
		"title":
			main.save_game()
			main.set_paused(true, GameMenu.Mode.START)
			await _frames(3)
		"paused":
			main.player.remember_note("NOTE_BUS")
			main.inventory_screen.close()
			main.set_paused(true)
			await _frames(3)
		"reader":
			for note: Note in main.district.find_children("*", "Note", true, false).slice(0, 3):
				main.player.remember_note(note.text_key)
			main.set_paused(true)
			(main.menu.get_node(^"%Notes") as Button).pressed.emit()
		"rules":
			main.save_game()
			main.set_paused(true)
			(main.menu.get_node(^"%NewGame") as Button).pressed.emit()
			await _frames(3)
		"dead":
			main.set_paused(false)
			main.player.health.take_damage(1000.0)
			await _frames(170)


func _arm(player: Player, weapon: StringName) -> void:
	player.inventory.load_dict({})
	player.inventory.grid.add(ItemDatabase.make(weapon, 1, 0.6))
	player.inventory.equip(player.inventory.grid.stacks[0])


func _dress(player: Player, items: Array[StringName]) -> void:
	player.inventory.load_dict({})
	for id in items:
		player.inventory.grid.add(ItemDatabase.make(id))
		player.inventory.equip(player.inventory.grid.stacks[0])


func _fill_bag(carried: InventoryComponent) -> void:
	carried.load_dict({})
	for id: StringName in [&"rucksack", &"kitchen_knife", &"winter_deel", &"fur_hat"]:
		carried.grid.add(ItemDatabase.make(id, 1, 0.7))
		carried.equip(carried.grid.stacks[0])
	for id: StringName in [&"bandage", &"water_bottle", &"crowbar", &"aaruul", &"canned_peas", &"duct_tape", &"leather_jacket", &"steel_pipe"]:
		carried.grid.add(ItemDatabase.make(id, 3, 0.4))


## Walks a way through the snow, then runs back another.
func _make_tracks(player: Player) -> void:
	player.stamina.restore(100.0, false)
	for leg: Array in [[100, "move_right"], [45, "move_right", "move_down"], [25, "move_right"], [20], [22, "move_up", "run"], [55, "move_left", "move_up", "run"], [30, "move_left", "run"], [20]]:
		for action: String in leg.slice(1):
			Input.action_press(action)
		await _frames(leg[0])
		for action: String in leg.slice(1):
			Input.action_release(action)


func _frames(count: int) -> void:
	for _i in count:
		await get_tree().physics_frame


func _put_her_beside_him(main: Main) -> void:
	main.sister.mind.hold()
	main.player.global_position = PathFollower.nearest_walkable(main.player, main.sister.home.building.to_global(Iso.tile_to_screen(Vector2(4.1, 4.3))))
	main.player.reset_physics_interpolation()
	main.sister.global_position = PathFollower.nearest_walkable(main.player, main.player.global_position + Iso.to_screen(Vector2(0.9, 0.5)))
	main.sister.reset_physics_interpolation()
	main.camera.snap_to_target()
	await _frames(4)
	main.speech.clear()
