extends TestSuite


func test_round_trips() -> void:
	for point: Vector2 in [Vector2.ZERO, Vector2(100, -37), Vector2(-512, 300)]:
		check(Iso.to_screen(Iso.to_ground(point)).is_equal_approx(point), "ground round trip %s" % point)
		check(Iso.tile_to_screen(Iso.screen_to_tile(point)).is_equal_approx(point), "tile round trip %s" % point)


func test_projection_matches_the_tile_grid() -> void:
	check(Iso.tile_to_screen(Vector2(1, 0)) == Vector2(32, 16), "tile +x goes down-right")
	check(Iso.tile_to_screen(Vector2(0, 1)) == Vector2(-32, 16), "tile +y goes down-left")
	check_near(Iso.distance(Vector2.ZERO, Iso.tile_to_screen(Vector2(1, 0))), Iso.TILE_SIDE_M, 0.001, "tile side in metres")
	check_near(Iso.distance(Vector2.ZERO, Vector2(32, 0)), Iso.distance(Vector2.ZERO, Vector2(0, 16)), 0.001, "metres are the same both ways")


func test_normals_stay_perpendicular() -> void:
	for tile_axis: Vector2 in [Vector2(1, 0), Vector2(0, 1), Vector2(1, 1)]:
		var along := Iso.tile_to_screen(tile_axis)
		var normal := along.orthogonal().normalized()
		check_near(Iso.normal_to_ground(normal).dot(Iso.to_ground(along).normalized()), 0.0, 0.001, "normal vs wall %s" % tile_axis)


func test_facing_rows() -> void:
	for facing in Facing.COUNT:
		check(Facing.from_ground(Facing.to_ground(facing)) == facing, "facing %s maps to itself" % Facing.SUFFIXES[facing])
	check(Facing.from_ground(Vector2(1, 1)) == Facing.SE, "right+down is SE")
	check(Facing.from_ground(Vector2(0, -1)) == Facing.N, "up is N")


func test_facing_does_not_flicker_on_a_boundary() -> void:
	var facing := int(Facing.E)
	var changes := 0
	for i in 40:
		var angle := PI / 8 + deg_to_rad(3.0 if i % 2 == 0 else -3.0)
		var next := Facing.from_ground(Vector2.from_angle(angle), facing)
		changes += int(next != facing)
		facing = next
	check(changes == 0, "changed %d times" % changes)
