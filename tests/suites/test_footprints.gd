extends TestSuite
## Footprints in the snow: where they appear, which way they point, how they wear away, and
## how little zombies can make of them.

const KEYS := {
	Facing.E: [KEY_D], Facing.SE: [KEY_D, KEY_S], Facing.S: [KEY_S], Facing.SW: [KEY_S, KEY_A],
	Facing.W: [KEY_A], Facing.NW: [KEY_A, KEY_W], Facing.N: [KEY_W], Facing.NE: [KEY_W, KEY_D]}
## Open snow without a thing in the way for almost three metres all around.
const FIELD := Vector2(41.0, 5.0)

var _main: Main
var _prints: Footprints


func before_each() -> void:
	super()
	_main = await start_game()
	await remove_zombies(_main)
	_prints = Footprints.find(_main)
	_set_weather(&"clear")
	put(_main.player, FIELD)


func _set_weather(type: StringName) -> void:
	_main.weather.set_type(WeatherType.find(type), 100.0, true)


## Presses `codes` for so many ticks. Returns the metres covered.
func _go(codes: Array, ticks: int) -> float:
	var covered := 0.0
	for code: Key in codes:
		key(code, true)
	for _i in ticks:
		var before := _main.player.global_position
		await get_tree().physics_frame
		covered += Iso.distance(before, _main.player.global_position)
	for code: Key in codes:
		key(code, false)
	return covered


## A row of footprints as if somebody had just walked there from `from`, all in the open.
func _lay_trail(from: Vector2, direction: Vector2, count: int) -> void:
	for i in count:
		_prints.tread(from + Iso.to_screen(direction * 0.6 * i), direction * 1.7, i % 2 == 0, false)


# --- where and how ---------------------------------------------------------------------------

func test_walking_leaves_a_trail_that_follows_the_way() -> void:
	for facing: int in KEYS:
		put(_main.player, FIELD)
		_main.player.motion.stop()
		await seconds(0.4)
		var before := _prints.get_count()
		var start := _main.player.global_position
		var covered := await _go(KEYS[facing], 75)
		var way := Iso.direction(start, _main.player.global_position)
		var made := _prints.get_count() - before
		# A pace is 0.4 m when setting off and 0.62 m at full speed.
		check(made >= floori(covered / 0.75) and made <= ceili(covered / 0.5), "%s: %d footprints for %.2f m" % [Facing.SUFFIXES[facing], made, covered])
		var last_side := 0.0
		for number in range(_prints.get_count() - made, _prints.get_count()):
			var offset := Iso.to_ground(_prints.get_point(number) - start)
			check(absf(_prints.get_direction(number).angle_to(way)) < deg_to_rad(12.0), "%s: footprint %d points the way" % [Facing.SUFFIXES[facing], number])
			var side := way.cross(offset)
			check(absf(side) > 0.02 and absf(side) < 0.2 and side * last_side <= 0.0, "%s: left and right take turns (%.2f after %.2f)" % [Facing.SUFFIXES[facing], side, last_side])
			check(_prints.get_depth(number) == 0, "%s: a walk leaves shallow ones" % Facing.SUFFIXES[facing])
			last_side = side


func test_running_leaves_deeper_ones_further_apart() -> void:
	await _go([KEY_D], 60)
	var walked := _prints.get_count()
	await _go([KEY_SHIFT, KEY_A], 90)
	var last := _prints.get_count() - 1
	check(last > walked, "running leaves footprints too")
	check(_prints.get_depth(last) == 1 and _prints.get_depth(0) == 0, "deeper than those of a walk: %d and %d" % [_prints.get_depth(last), _prints.get_depth(0)])
	var stride := Iso.distance(_prints.get_point(last), _prints.get_point(last - 1))
	var pace := Iso.distance(_prints.get_point(walked - 1), _prints.get_point(walked - 2))
	check(stride > pace * 1.5, "and further apart: %.2f m and %.2f m" % [stride, pace])


func test_everybody_sinks_deeper_into_a_drift() -> void:
	put(_main.player, Vector2(25.6, 3.0))
	check(District.floor_at(_main.player).id == &"deep_snow", "in a drift")
	await _go([KEY_D], 80)
	check(_prints.get_count() > 0 and _prints.get_depth(_prints.get_count() - 1) == 1, "a walk leaves deep ones there")


func test_standing_still_leaves_nothing() -> void:
	await seconds(3.0)
	check(_prints.get_count() == 0, "standing")
	_main.player.try_attack(Vector2.RIGHT)
	await seconds(1.0)
	_main.player.try_shove(Vector2.LEFT)
	await seconds(1.0)
	_main.player.set_crouching(true)
	await seconds(1.0)
	check(_prints.get_count() == 0, "striking, shoving and crouching on the spot")
	check(not _prints.tread(_main.player.global_position, Vector2.ZERO, true, false), "a foot that goes nowhere")


func test_walking_against_a_wall_leaves_nothing() -> void:
	put(_main.player, FIELD)
	var at := Iso.to_ground(_main.player.global_position)
	add_wall(PackedVector2Array([Vector2(0.3, -3), Vector2(0.5, -3), Vector2(0.5, 3), Vector2(0.3, 3)].map(func(corner: Vector2) -> Vector2: return Iso.to_screen(at + corner))))
	await seconds(0.1)
	await _go([KEY_D], 30)
	var before := _prints.get_count()
	await _go([KEY_D], 120)
	check(_prints.get_count() == before, "%d more" % (_prints.get_count() - before))


func test_sneaking_leaves_them_too() -> void:
	_main.player.set_crouching(true)
	await _go([KEY_D], 150)
	check(_prints.get_count() >= 3, "%d footprints" % _prints.get_count())


# --- where not -------------------------------------------------------------------------------

func test_the_mask_is_the_snow_one_sees() -> void:
	var tiles := (_main.district.get_node(^"Ground") as TileMapLayer).tile_set
	var ground := (tiles.get_source(0) as TileSetAtlasSource).texture.get_image()
	var overlay := (tiles.get_source(1) as TileSetAtlasSource).texture.get_image()
	var size := District.SNOW_MASK.get_size()
	check(size == Vector2i(ground.get_width(), ground.get_height() + overlay.get_height()), "one mask for both atlases")
	var snow := {}
	for y in Iso.TILE_SIZE.y:                                # the first row is nothing but snow
		for x in ground.get_width():
			if ground.get_pixel(x, y).a > 0.5:
				snow[ground.get_pixel(x, y).to_html()] = true
	var wrong := 0
	for y in range(0, size.y, 3):
		for x in range(0, size.x, 2):
			var is_overlay := y >= ground.get_height()
			var colour := overlay.get_pixel(x, y - ground.get_height()) if is_overlay else ground.get_pixel(x, y)
			# Deep and trampled snow also have darker shades, so only one direction is certain there.
			var seems_snow := colour.a > 0.99 and (is_overlay or snow.has(colour.to_html()))
			if (seems_snow and not District.SNOW_MASK.get_bit(x, y)) or (is_overlay and not seems_snow and District.SNOW_MASK.get_bit(x, y)):
				wrong += 1
	check(wrong == 0, "%d pixels are something else than the mask says" % wrong)


func test_only_snow_takes_footprints() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 62
	var kinds := {}
	for _i in 6000:
		var at := Iso.tile_to_screen(Vector2(rng.randf_range(1.0, 55.0), rng.randf_range(1.0, 39.0)))
		var direction := Vector2.from_angle(rng.randf() * TAU)
		var is_left := rng.randf() < 0.5
		var is_made := _prints.tread(at, direction, is_left, false)
		var foot := at + Iso.to_screen(direction * Footprints.AHEAD_M + direction.orthogonal() * (Footprints.ASIDE_M if is_left else -Footprints.ASIDE_M))
		var building := District.building_at_point(_main, foot)
		var kind := "indoors" if building != null else String(_main.district.get_ground(foot).id)
		var tally: Array = kinds.get_or_add(kind, [0, 0])
		tally[0] += 1
		tally[1] += int(is_made)
		if is_made:
			var made := _prints.get_point(_prints.get_count() - 1)
			check(_main.district.is_snow_at(made), "there is snow under it")
			check(District.building_at_point(_main, made) == null, "it is out of doors")
	print("        tries and footprints: %s" % kinds)
	check(kinds.indoors[0] > 300 and kinds.indoors[1] == 0, "none indoors: %s" % [kinds.indoors])
	check(kinds.deep_snow[0] > 100 and kinds.deep_snow[1] > kinds.deep_snow[0] * 0.8, "nearly everywhere in a drift: %s" % [kinds.deep_snow])
	check(kinds.snow[1] > kinds.snow[0] * 0.6 and kinds.snow[1] < kinds.snow[0], "not on the bare spots of a yard: %s" % [kinds.snow])
	check(kinds.hard[0] > 300 and kinds.hard[1] < kinds.hard[0] * 0.03, "on paving only where snow reaches over: %s" % [kinds.hard])


func test_from_the_snow_onto_the_street() -> void:
	var is_street := func(tile: Vector2) -> bool: return not _main.district.is_snow_at(Iso.tile_to_screen(tile))
	# Down the middle of the road there is only asphalt for a while.
	var start := Vector2.ZERO
	for x in range(2, 40):
		if range(12).all(func(i: int) -> bool: return is_street.call(Vector2(x + i * 0.25, 20.4)) and is_street.call(Vector2(x + i * 0.25 + 0.15, 20.55)) and is_street.call(Vector2(x + i * 0.25, 20.25))):
			start = Vector2(x, 20.4)
			break
	check(start != Vector2.ZERO, "there is bare asphalt")
	put(_main.player, start)
	await seconds(0.2)
	var before := _prints.get_count()
	var covered := await _go([KEY_D, KEY_S], 60)
	check(covered > 1.0 and _prints.get_count() == before, "none on %.1f m of asphalt" % covered)


func test_indoors_and_out_of_the_door() -> void:
	var home := Home.find(_main).building
	put(_main.player, Iso.screen_to_tile(home.position) + Vector2(2.4, 4.4))
	await seconds(0.3)
	check(District.building_at(_main.player) == home, "at home")
	var covered := 0.0
	for facing: int in [Facing.E, Facing.W, Facing.S, Facing.N]:
		covered += await _go(KEYS[facing], 45)
	check(covered > 1.5 and _prints.get_count() == 0, "%.1f m indoors leave %d footprints" % [covered, _prints.get_count()])


# --- wearing away ----------------------------------------------------------------------------

func test_they_fade_bit_by_bit() -> void:
	await _go([KEY_D], 60)
	var last := _prints.get_strength(0)
	check(last > 0.95, "new ones are clear: %.2f" % last)
	var steps := 0
	while _prints.get_count() > 0 and steps < 1000:
		_main.clock.advance(GameClock.TICK_MINUTES)
		steps += 1
		if _prints.get_count() > 0 and steps < 150:
			var now := _prints.get_strength(0)
			check(now < last and last - now < 0.03, "a little less each time: %.3f after %.3f" % [now, last])
			last = now
	check_near(steps * GameClock.TICK_MINUTES, _prints.life_minutes, 3.0, "calm weather leaves them their time")


func test_snow_fills_them_and_a_storm_wipes_them_out() -> void:
	var minutes := {}
	for type: StringName in [&"clear", &"overcast", &"snowfall", &"snowstorm"]:
		_set_weather(type)
		_lay_trail(Iso.tile_to_screen(FIELD), Vector2.RIGHT, 4)
		check(_prints.get_count() == 4, "a trail in %s" % type)
		var passed := 0.0
		while _prints.get_count() > 0 and passed < 500.0:
			_main.clock.advance(GameClock.TICK_MINUTES)
			_set_weather(type)
			passed += GameClock.TICK_MINUTES
		minutes[type] = passed
	print("        game minutes until they are gone: %s" % minutes)
	check(minutes.clear == minutes.overcast, "clouds alone do nothing to them")
	check(minutes.snowfall < minutes.clear * 0.4, "falling snow fills them")
	check(minutes.snowstorm < minutes.snowfall * 0.5, "a storm is faster still")
	check(minutes.snowstorm >= 3.0, "but one still sees one's own last steps")


func test_a_night_covers_everything() -> void:
	await _go([KEY_D], 60)
	_main.clock.advance(8.0 * 60.0)
	check(_prints.get_count() == 0, "%d left in the morning" % _prints.get_count())
	await _go([KEY_A], 60)
	check(_prints.get_count() > 0 and _prints.get_strength(0) > 0.9, "and there is room for new ones")


func test_there_are_never_too_many() -> void:
	var nodes := get_tree().get_node_count()
	var at := Iso.tile_to_screen(FIELD)
	for i in Footprints.MOST * 3:
		_prints.tread(at + Iso.to_screen(Vector2.from_angle(i * 0.1) * 1.5), Vector2.RIGHT, i % 2 == 0, false)
	check(_prints.get_count() == Footprints.MOST, "%d at once" % _prints.get_count())
	check(get_tree().get_node_count() == nodes, "none of them is a node")
	check(_prints.multimesh.instance_count == Footprints.MOST, "and the drawing does not grow")
	var last := 0.0
	for number in Footprints.THINNING + 5:
		var now := _prints.get_strength(number)
		check(now >= last, "the end of the trail thins out: %.2f after %.2f" % [now, last])
		last = now
	check(_prints.get_strength(0) < 0.05 and last > 0.99, "from nothing to all of it")


func test_a_new_game_begins_with_untouched_snow() -> void:
	await _go([KEY_D], 60)
	check(_prints.get_count() > 0 and _main.save_game(), "saved with a trail")
	check(_main.load_game(), "loaded")
	await seconds(0.2)
	_prints = Footprints.find(_main)
	check(_prints != null and _prints.get_count() == 0, "footprints are not part of a save")
	await _go([KEY_D], 60)
	check(_prints.get_count() > 0, "new ones appear")
	SaveFile.delete()


# --- what zombies make of them ------------------------------------------------------------------

## Stands beside the way, looks at it, and has to look at once.
func _spawn_reader(tile: Vector2, look: Vector2) -> Zombie:
	var config := (load("res://entities/zombie/walker.tres") as ZombieConfig).duplicate() as ZombieConfig
	config.print_interest = 1.0
	config.print_glance = 0.2
	config.idle_time_min = 60.0
	config.idle_time_max = 60.0
	var zombie := _main.spawn_zombie(Iso.tile_to_screen(tile), config)
	zombie.config = config
	zombie.perception = ZombiePerception.new(zombie, config)
	zombie.perception.set(&"_until_glance", config.print_glance)      # not up to three seconds from now, when it may look elsewhere
	zombie.face(look)
	zombie.change_state(&"idle")
	return zombie


func test_a_zombie_follows_a_fresh_trail_a_little_way() -> void:
	put(_main.player, Vector2(20.0, 36.0))                   # far away
	var start := Iso.tile_to_screen(FIELD)
	_lay_trail(start, Vector2.LEFT, 5)
	var zombie := _spawn_reader(FIELD + Vector2(0.6, 0.6), Vector2.UP)
	var took := await wait_for(func() -> bool: return zombie.state_id == &"search", 3.0)
	check(took >= 0.0, "it noticed them")
	var range_m := zombie.config.print_range
	var in_reach := range(_prints.get_count()).filter(func(number: int) -> bool: return Iso.distance(_prints.get_point(number), zombie.global_position) <= range_m)
	check(in_reach.size() in [1, 2, 3, 4] and zombie.perception.lead == _prints.get_point(in_reach.back()), "it goes to the newest within its reach, not to the end of the trail: %s" % [in_reach])
	check(zombie.perception.heading.dot(Vector2.LEFT) > 0.95, "and knows which way they point")
	check(not zombie.perception.is_sure and zombie.perception.awareness < 1.0, "but it has seen nobody")
	var states := {}
	zombie.state_changed.connect(func(id: StringName) -> void: states[id] = true)
	var furthest := 0.0
	for _i in 120:
		await seconds(0.5)
		if zombie.state_id != &"search":
			break
		var state := zombie.state as ZombieSearchState
		if state.get(&"_step") != ZombieSearchState.Step.AROUND:       # after that it may walk round a house to look behind it
			furthest = maxf(furthest, Iso.to_ground(start - zombie.global_position).x)
	check(furthest > 3.0 and furthest < range_m + ZombieSearchState.TRAIL_M + 0.5, "it went %.1f m along and no further" % furthest)
	check(zombie.state_id == &"roam", "then it gives up: %s" % zombie.state_id)
	check(not states.has(&"chase") and not states.has(&"bash"), "footprints alone never start a hunt")
	_lay_trail(zombie.global_position, Vector2.LEFT, 5)
	await seconds(4.0)
	check(zombie.state_id != &"search", "and the next ones leave it cold for a while")


func test_old_trails_tell_nothing() -> void:
	put(_main.player, Vector2(20.0, 36.0))
	_lay_trail(Iso.tile_to_screen(FIELD), Vector2.LEFT, 5)
	_main.clock.advance(_prints.life_minutes * Footprints.FRESH + 2.0)
	check(_prints.get_count() == 5 and _prints.get_strength(0) > 0.6, "still to be seen by the player")
	var zombie := _spawn_reader(FIELD + Vector2(0.6, 0.6), Vector2.UP)
	await seconds(3.0)
	check(zombie.state_id != &"search", "no zombie cares about them")


func test_a_storm_hides_the_way() -> void:
	put(_main.player, Vector2(20.0, 36.0))
	_set_weather(&"snowstorm")
	_lay_trail(Iso.tile_to_screen(FIELD), Vector2.LEFT, 5)
	_main.clock.advance(3.0)
	check(_prints.find_fresh(Iso.tile_to_screen(FIELD), 3.0) < 0, "three minutes of storm are enough")


func test_what_is_too_far_or_behind_a_wall_is_not_noticed() -> void:
	put(_main.player, Vector2(20.0, 36.0))
	_lay_trail(Iso.tile_to_screen(FIELD), Vector2.LEFT, 5)
	var far := _spawn_reader(FIELD + Vector2(2.6, 2.6), Vector2.UP)
	var at := Iso.to_ground(Iso.tile_to_screen(FIELD))
	add_wall(PackedVector2Array([Vector2(-6, -0.9), Vector2(6, -0.9), Vector2(6, -0.7), Vector2(-6, -0.7)].map(func(corner: Vector2) -> Vector2: return Iso.to_screen(at + corner))))
	await seconds(0.1)
	var behind := _spawn_reader(FIELD + Vector2(-1.1, -1.1), Vector2.DOWN)
	await seconds(3.0)
	check(far.state_id != &"search", "%.1f m are too far" % Iso.distance(far.global_position, _prints.get_point(0)))
	check(behind.state_id != &"search", "nothing is seen through a wall")


func test_most_of_them_do_not_care() -> void:
	put(_main.player, Vector2(20.0, 36.0))
	_lay_trail(Iso.tile_to_screen(FIELD), Vector2.LEFT, 5)
	var perception := ZombiePerception.new(_spawn_reader(FIELD + Vector2(0.6, 0.6), Vector2.UP), load("res://entities/zombie/walker.tres") as ZombieConfig)
	var noticed := 0
	var glances := 0
	for _i in 6000:                                          # ten minutes, without the pause after a find
		if perception.notice_footprints(0.1, Vector2.UP):
			noticed += 1
			perception._until_glance = 3.0
	glances = roundi(600.0 / 3.0)
	check(noticed > glances * 0.2 and noticed < glances * 0.5, "%d of about %d glances" % [noticed, glances])


# --- those of the zombies -----------------------------------------------------------------------------

func test_zombies_drag_one_foot() -> void:
	var theirs := Footprints.find_of_zombies(_main)
	check(theirs != null and theirs != _prints and theirs.get_count() == 0, "they have a sheet of snow of their own")
	put(_main.player, FIELD + Vector2(-2.0, 2.0))
	var before := _prints.get_count()
	var zombie := _main.spawn_zombie(Iso.tile_to_screen(FIELD), load("res://entities/zombie/walker.tres") as ZombieConfig)
	zombie.config = zombie.config.duplicate()
	zombie.config.vision_range = 0.1
	await seconds(0.3)
	for running: bool in [false, true]:
		var first := theirs.get_count()
		put(zombie, FIELD)
		var start := zombie.global_position
		zombie.change_state(&"roam")
		zombie.walk_to(start + Iso.to_screen(Vector2(3.0, 0.0)), zombie.config.chase_speed if running else zombie.config.roam_speed)
		await wait_for(func() -> bool: return Iso.distance(zombie.global_position, start) > 2.6, 8.0)
		var made := theirs.get_count() - first
		check(made >= 3 and made <= 6, "%d on 2.6 m" % made)
		var depths := range(first, theirs.get_count()).map(func(number: int) -> int: return theirs.get_depth(number))
		for i in range(1, depths.size()):
			check((depths[i] == Footprints.DRAGGED) != (depths[i - 1] == Footprints.DRAGGED), "one foot is lifted, the other drags: %s" % [depths])
		check(theirs.get_direction(theirs.get_count() - 1).dot(Vector2.RIGHT) > 0.9, "and they show where it went")
	check(_prints.get_count() == before, "his own trail is his own")
	zombie.free()


## They would go round and round after each other.
func test_zombies_do_not_follow_zombies() -> void:
	var theirs := Footprints.find_of_zombies(_main)
	put(_main.player, Vector2(20.0, 36.0))
	for i in 6:
		theirs.tread(Iso.tile_to_screen(FIELD) + Iso.to_screen(Vector2(-0.6 * i, 0.0)), Vector2.LEFT, i % 2 == 0, false)
	check(theirs.get_count() == 6, "a trail right before it")
	var zombie := _spawn_reader(FIELD + Vector2(0.6, 0.6), Vector2.UP)
	await seconds(2.5)
	check(zombie.state_id == &"idle", "it does not care: %s" % zombie.state_id)


func test_only_where_he_could_find_them() -> void:
	var theirs := Footprints.find_of_zombies(_main)
	put(_main.player, Vector2(3.0, 36.0))
	var zombie := _main.spawn_zombie(Iso.tile_to_screen(FIELD), load("res://entities/zombie/walker.tres") as ZombieConfig)
	await seconds(1.0)
	zombie.change_state(&"roam")
	zombie.walk_to(zombie.global_position + Iso.to_screen(Vector2(3.0, 0.0)), 1.0)
	await seconds(4.0)
	check(theirs.get_count() == 0, "none at the other end of the settlement: %d" % theirs.get_count())
	for i in Footprints.MOST * 3:
		theirs.tread(Iso.tile_to_screen(FIELD), Vector2.RIGHT, i % 2 == 0, false)
	check(theirs.get_count() == theirs.most and theirs.most > Footprints.MOST, "%d at the most" % theirs.most)
	check(is_equal_approx(theirs.get_strength(theirs.get_count() - 1), 1.0) and theirs.get_strength(0) < 0.05, "the oldest go first")
	_main.clock.advance(theirs.life_minutes * 1.2)
	await seconds(0.1)
	check(theirs.get_count() == 0, "and they wear away like his")


# --- cost -----------------------------------------------------------------------------------------

func test_a_full_trail_costs_next_to_nothing() -> void:
	var at := Iso.tile_to_screen(FIELD)
	for i in Footprints.MOST:
		_prints.tread(at, Vector2.RIGHT, i % 2 == 0, false)
	var began := Time.get_ticks_usec()
	for i in 200:
		_prints.tread(at, Vector2.RIGHT, i % 2 == 0, false)
	var step := (Time.get_ticks_usec() - began) / 200.0
	began = Time.get_ticks_usec()
	for _i in 200:
		_prints._refresh_all()
	var refresh := (Time.get_ticks_usec() - began) / 200.0
	began = Time.get_ticks_usec()
	for _i in 200:
		_prints.find_fresh(at + Vector2(5000, 0), 2.5)
	var search := (Time.get_ticks_usec() - began) / 200.0
	print("        %d footprints: %.0f µs per step, %.0f µs per refresh, %.0f µs per glance of a zombie" % [Footprints.MOST, step, refresh, search])
	check(step < 500.0 and refresh < 3000.0 and search < 2000.0, "far below a frame")
