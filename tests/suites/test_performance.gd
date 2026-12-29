extends TestSuite
## Not a frame-rate promise for phones, only a guard against accidental blow-ups.

const COUNT := 200
## Physics frame budget at 60 Hz is 16.7 ms.
const BUDGET_MS := 6.0
const WORST_MS := 16.0


func test_two_hundred_zombies() -> void:
	var main := await start_game()
	var config := load("res://entities/zombie/walker.tres") as ZombieConfig
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var map := main.player.get_world_2d().navigation_map
	while get_tree().get_node_count_in_group(&"zombies") < COUNT:
		var at := Iso.tile_to_screen(Vector2(rng.randf_range(1, 39), rng.randf_range(1, 39)))
		main.spawn_zombie(NavigationServer2D.map_get_closest_point(map, at), config)
	put(main.player, Vector2(20, 20.6))
	var footprints := Footprints.find(main)
	for i in Footprints.MOST:                                # as many as there can be, all of them fresh
		footprints.tread(Iso.tile_to_screen(Vector2(40.5 + 0.01 * (i % 100), 5.0)), Vector2.RIGHT, i % 2 == 0, false)
	check(footprints.get_count() == Footprints.MOST, "a full trail in the snow")
	main.player.health.maximum = 1e9
	main.player.health.current = 1e9
	await seconds(1.0)
	for label: String in ["calm", "a blast far away", "all alerted at once"]:
		if label == "a blast far away":
			main.events.work.run("blast", "west")
		elif label != "calm":
			NoiseBus.emit_noise(main.player.global_position, 100.0, main.player)
		var frames := 240
		var total := 0.0
		var worst := 0.0
		for _i in frames:
			var began := Time.get_ticks_usec()
			await get_tree().physics_frame
			var took := (Time.get_ticks_usec() - began) / 1000.0
			total += took
			worst = maxf(worst, took)
		print("        %d zombies, %s: %.2f ms per frame, worst frame %.2f ms" % [COUNT, label, total / frames, worst])
		check(total / frames < BUDGET_MS, "%s: %.2f ms per frame" % [label, total / frames])
		check(worst < WORST_MS, "%s: hitch of %.2f ms" % [label, worst])
