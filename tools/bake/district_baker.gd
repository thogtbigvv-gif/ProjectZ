class_name DistrictBaker
extends RefCounted
## Blueprints -> building scenes and the test district, including its navigation mesh.

const DISTRICT := "res://world/districts/test_district.tscn"
const BUILDINGS := "res://world/buildings/baked/"
const PROPS := "res://world/props/baked/"
const WALKER := "res://entities/zombie/walker.tres"
## Slightly more than the feet radius (0.25 m = 7.2 px measured across a wall).
const NAV_AGENT_RADIUS := 8.0

var _builder: BuildingBaker
var _meta: Dictionary
var _rng := RandomNumberGenerator.new()


func run(tree: SceneTree) -> bool:
	_rng.seed = 1990
	_meta = BakeUtil.read_json(BakeUtil.ART + "tiles/tiles.json")
	_builder = BuildingBaker.new()
	var ok := _builder.bake(Blueprints.apartment_block(), BUILDINGS + "apartment_block.tscn")
	ok = _builder.bake(Blueprints.corner_shop(), BUILDINGS + "corner_shop.tscn") and ok
	ok = _builder.bake(Blueprints.garages(), BUILDINGS + "garages.tscn") and ok
	ok = _builder.bake(Blueprints.clinic(), BUILDINGS + "clinic.tscn") and ok
	ok = _builder.bake(Blueprints.warehouse(), BUILDINGS + "warehouse.tscn") and ok
	ok = _builder.bake(Blueprints.family_house(), BUILDINGS + "family_house.tscn") and ok
	for plan in BlockFloors.all():
		ok = _builder.bake(plan, BUILDINGS + BlockFloors.get_id(plan) + ".tscn") and ok
	var gers := Blueprints.gers()
	for ger: String in gers:
		ok = _builder.bake_ger(gers[ger], BUILDINGS + ger + ".tscn") and ok
	return await _district(tree, Blueprints.test_district()) and ok


func _district(tree: SceneTree, plan: Dictionary) -> bool:
	var size: Vector2i = plan.size
	var margin: int = plan.margin
	var area := Rect2i(Vector2i.ONE * -margin, size + Vector2i.ONE * margin * 2)
	var root := District.new()
	root.name = "TestDistrict"
	root.playable_tiles = Rect2i(Vector2i.ZERO, size)
	_paint_ground(root, plan, area)
	var nav := BakeUtil.add(root, NavigationRegion2D.new(), "Navigation") as NavigationRegion2D
	var sorted := Node2D.new()
	sorted.y_sort_enabled = true
	BakeUtil.add(root, sorted, "Sorted")
	for item: Array in plan.buildings:
		var building := _place(sorted, BUILDINGS + item[0] + ".tscn", Vector2(item[1], item[2])) as Building
		if item.size() > 3:
			building.entity_id = EntityId.at(item[3], Vector2(item[1], item[2]))
	var fences := BakeUtil.add(sorted, _builder.make_wall_layer(), "Fences") as TileMapLayer
	for run: Array in plan.fences:
		var step := Vector2i(1, 0) if run[0] == "n" else Vector2i(0, 1)
		for i in int(run[3]):
			_builder.put(fences, run[0], Vector2i(run[1], run[2]) + step * i, run[4] if run.size() > 4 else "fence_solid")
	for item: Array in plan.better_fence:
		_builder.add_better_fence(sorted, item, (plan.fences as Array).filter(func(run: Array) -> bool: return run in plan.own_fences), ^"../Fences")
	for item: Array in plan.gates:
		var gate := (load(PROPS + "door_gate_%s.tscn" % item[0]) as PackedScene).instantiate() as Door
		gate.position = Iso.tile_to_screen(Vector2(item[1], item[2]))
		gate.entity_id = EntityId.at("gate", Vector2(item[1], item[2]))
		gate.starts_broken = item.size() > 3 and item[3] == "broken"
		BakeUtil.add(sorted, gate, "Gate")
	for item: Array in plan.upgrades:
		BuildingBaker.add_upgrade_part(sorted, item)
	for item: Array in plan.props:
		BuildingBaker.stock_up(_place(sorted, PROPS + item[0] + ".tscn", Vector2(item[1], item[2])) as Prop, item)
	BuildingBaker.add_places(root, plan)
	_plant_surroundings(sorted, size, margin)
	_boundary(root, size)
	var start := Marker2D.new()
	start.position = Iso.tile_to_screen(plan.player)
	BakeUtil.add(root, start, "PlayerStart")
	var points := BakeUtil.add(root, Node2D.new(), "SpawnPoints")
	for amount: float in plan.zombies:
		for at: Vector2 in plan.zombies[amount]:
			var point := SpawnPoint.new()
			point.position = Iso.tile_to_screen(at)
			point.entity_id = EntityId.at("walker", at)
			point.config = load(WALKER) as ZombieConfig
			point.from_amount = amount
			BakeUtil.add(points, point, "Walker")
	for at: Vector2 in plan.arrivals:
		var point := SpawnPoint.new()
		point.position = Iso.tile_to_screen(at)
		point.entity_id = EntityId.at("arrival", at)
		point.config = load(WALKER) as ZombieConfig
		point.is_start = false
		BakeUtil.add(points, point, "Arrival")
	var marks := BakeUtil.add(root, Node2D.new(), "Marks")
	for place: String in plan.marks:
		var mark := Marker2D.new()
		mark.position = Iso.tile_to_screen(plan.marks[place])
		BakeUtil.add(marks, mark, place)
	tree.root.add_child(root)
	await tree.physics_frame
	nav.navigation_polygon = _bake_navigation(root, size)
	tree.root.remove_child(root)
	_deep_snow(root)
	var of_zombies := Footprints.new()
	of_zombies.are_of_zombies = true
	of_zombies.most = 1024
	BakeUtil.add(root.get_node(^"Decals"), of_zombies, "ZombieFootprints")
	BakeUtil.add(root.get_node(^"Decals"), Footprints.new(), "Footprints")
	await _storeys(tree, root)
	# Saved without playing: _ready() may have switched states meanwhile.
	var ok := BakeUtil.save_scene(root, DISTRICT)
	root.free()
	return ok


## What the district knows about the floors of the block, and where one can walk on them. The
## walkable maps are always there, so that ways can be looked up on floors nobody is on.
func _storeys(tree: SceneTree, root: Node) -> void:
	var storeys := Storeys.new()
	BakeUtil.add(root, storeys, "Storeys")
	storeys.plans.append(BlockFloors.get_ground_plan())
	for floor_plan in BlockFloors.all():
		var plan := BlockFloors.get_storey_plan(floor_plan, BUILDINGS)
		storeys.plans.append(plan)
		var building := (load(plan.scene) as PackedScene).instantiate() as Building
		building.position = Iso.tile_to_screen(plan.origin).round()
		tree.root.add_child(building)
		await tree.physics_frame
		var region := BakeUtil.add(storeys, NavigationRegion2D.new(), "Navigation%d" % plan.level) as NavigationRegion2D
		region.position = building.position
		region.navigation_polygon = _bake_navigation(building, building.footprint)
		tree.root.remove_child(building)
		building.free()


# --- ground ------------------------------------------------------------------------

func _paint_ground(root: Node, plan: Dictionary, area: Rect2i) -> void:
	var ground := _ground_layer(root, "Ground", -20)
	var snow := _ground_layer(root, "Snow", -19)
	var decals := _ground_layer(root, "Decals", -18)
	var corner_has_snow := {}
	for y in range(area.position.y, area.end.y + 1):
		for x in range(area.position.x, area.end.x + 1):
			corner_has_snow[Vector2i(x, y)] = _rng.randf() < _snow_chance(plan, Vector2i(x, y))
	for y in range(area.position.y, area.end.y):
		for x in range(area.position.x, area.end.x):
			var cell := Vector2i(x, y)
			var material := _material_at(plan, cell)
			ground.set_cell(cell, 0, _builder.ground_tile(material, x, y))
			if material == "snow":
				_maybe_tuft(decals, cell)
				continue
			if material == "drift":
				continue                # snow all the way down
			var mask := 0
			var bit := 1
			for corner: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1)]:
				if corner_has_snow[cell + corner]:
					mask |= bit
				bit <<= 1
			if mask > 0:
				snow.set_cell(cell, 1, Vector2i(mask, posmod(x, 4) + 4 * posmod(y, 4)))
			if material == "trampled":
				_maybe_tuft(decals, cell)
	for run: Array in plan.tracks:
		var step := Vector2i(1, 0) if run[0] == "x" else Vector2i(0, 1)
		for i in int(run[3]):
			decals.set_cell(Vector2i(run[1], run[2]) + step * i, 2, _decal("track_" + run[0]))
	_road_markings(decals, area)
	for item: Array in plan.decals:
		decals.set_cell(Vector2i(item[1], item[2]), 2, _decal(item[0]))


## What the great cold lays over everything, hidden until then. Below the footprints, which come after it.
func _deep_snow(root: Node) -> void:
	var layer := TileMapLayer.new()
	layer.tile_set = load(ArtBaker.GROUND_TILESET) as TileSet
	layer.collision_enabled = false
	layer.navigation_enabled = false
	for cell in (root.get_node(^"Ground") as TileMapLayer).get_used_cells():
		layer.set_cell(cell, 1, Vector2i(15, posmod(cell.x, 4) + 4 * posmod(cell.y, 4)))
	var drawn := ShaderMaterial.new()
	drawn.shader = load("res://world/climate/deep_snow.gdshader") as Shader
	drawn.set_shader_parameter(&"rise", load(BakeUtil.ART + "fx/snow_rise.png"))
	drawn.set_shader_parameter(&"cover", 0.0)
	drawn.resource_local_to_scene = true
	layer.material = drawn
	layer.visible = false
	BakeUtil.add(root.get_node(^"Decals"), layer, "DeepSnow")


func _road_markings(decals: TileMapLayer, area: Rect2i) -> void:
	for x in range(area.position.x, area.end.x):
		if x >= 21 and x <= 28:
			continue
		if posmod(x, 2) == 0:
			decals.set_cell(Vector2i(x, 21), 2, _decal("lane_x"))
	for y in range(25, area.end.y):
		if posmod(y, 2) == 0:
			decals.set_cell(Vector2i(25, y), 2, _decal("lane_y"))
	for y in range(19, 23):
		decals.set_cell(Vector2i(21, y), 2, _decal("zebra_x"))
	for x in range(23, 27):
		decals.set_cell(Vector2i(x, 24), 2, _decal("zebra_y"))


func _maybe_tuft(decals: TileMapLayer, cell: Vector2i) -> void:
	if _rng.randf() < 0.07:
		decals.set_cell(cell, 2, _decal("grass_%d" % _rng.randi_range(0, 2)))


func _decal(decal: String) -> Vector2i:
	return Vector2i((_meta.decals as Array).find(decal), 0)


func _material_at(plan: Dictionary, cell: Vector2i) -> String:
	var result := "snow"
	for entry: Array in plan.ground:
		if (entry[1] as Rect2i).has_point(cell):
			result = entry[0]
	return result


func _snow_chance(plan: Dictionary, corner: Vector2i) -> float:
	var result := 1.0
	for entry: Array in plan.snow:
		if (entry[1] as Rect2i).has_point(corner):
			result = entry[0]
	return result


func _ground_layer(root: Node, layer_name: String, z: int) -> TileMapLayer:
	var layer := TileMapLayer.new()
	layer.tile_set = load(ArtBaker.GROUND_TILESET) as TileSet
	layer.collision_enabled = false
	layer.navigation_enabled = false
	layer.position = Vector2(-32, 0)
	layer.z_index = z
	return BakeUtil.add(root, layer, layer_name) as TileMapLayer


# --- objects ------------------------------------------------------------------------------

func _place(parent: Node, path: String, tile: Vector2) -> Node2D:
	var node := (load(path) as PackedScene).instantiate() as Node2D
	node.position = Iso.tile_to_screen(tile).round()
	if node is Building or node is Prop:
		node.set(&"entity_id", EntityId.at(path.get_file().get_basename(), tile))
	return BakeUtil.add(parent, node, path.get_file().get_basename().to_pascal_case()) as Node2D


## Trees outside the playable square, keeping the roads clear.
func _plant_surroundings(parent: Node, size: Vector2i, margin: int) -> void:
	var group := Node2D.new()
	group.y_sort_enabled = true
	BakeUtil.add(parent, group, "Surroundings")
	var taken: Array[Vector2] = []
	for _i in 420:
		var at := Vector2(_rng.randf_range(-margin + 1, size.x + margin - 1), _rng.randf_range(-margin + 1, size.y + margin - 1))
		if Rect2(Vector2.ZERO, size).grow(0.8).has_point(at):
			continue
		if (at.y > 16.0 and at.y < 26.0) or (at.x > 20.0 and at.x < 30.0 and at.y > 16.0):
			continue
		if taken.any(func(other: Vector2) -> bool: return other.distance_to(at) < 1.9):
			continue
		taken.append(at)
		var kind: String = ["pine_a", "pine_a", "pine_b", "pine_b", "tree_a", "tree_b"][_rng.randi_range(0, 5)]
		_place(group, PROPS + kind + "_far.tscn", at)


## Invisible walls around the playable square.
func _boundary(root: Node, size: Vector2i) -> void:
	var body := StaticBody2D.new()
	body.collision_layer = CollisionLayers.WORLD
	body.collision_mask = 0
	BakeUtil.add(root, body, "Boundary")
	var w := float(size.x)
	var h := float(size.y)
	var t := 1.0
	for side: Rect2 in [Rect2(-t, -t, w + 2 * t, t), Rect2(-t, h, w + 2 * t, t), Rect2(-t, 0, t, h), Rect2(w, 0, t, h)]:
		var shape := CollisionPolygon2D.new()
		shape.polygon = PackedVector2Array([Iso.tile_to_screen(side.position), Iso.tile_to_screen(Vector2(side.end.x, side.position.y)),
			Iso.tile_to_screen(side.end), Iso.tile_to_screen(Vector2(side.position.x, side.end.y))])
		BakeUtil.add(body, shape, "Side")


# --- navigation -----------------------------------------------------------------------------

func _bake_navigation(root: Node, size: Vector2i) -> NavigationPolygon:
	var polygon := NavigationPolygon.new()
	polygon.agent_radius = NAV_AGENT_RADIUS
	polygon.parsed_geometry_type = NavigationPolygon.PARSED_GEOMETRY_STATIC_COLLIDERS
	polygon.parsed_collision_mask = CollisionLayers.WORLD
	polygon.source_geometry_mode = NavigationPolygon.SOURCE_GEOMETRY_ROOT_NODE_CHILDREN
	var w := float(size.x)
	var h := float(size.y)
	polygon.add_outline(PackedVector2Array([Vector2.ZERO, Iso.tile_to_screen(Vector2(w, 0)), Iso.tile_to_screen(Vector2(w, h)), Iso.tile_to_screen(Vector2(0, h))]))
	var source := NavigationMeshSourceGeometryData2D.new()
	NavigationServer2D.parse_source_geometry_data(polygon, source, root)
	var began := Time.get_ticks_msec()
	NavigationServer2D.bake_from_source_geometry_data(polygon, source)
	var welded := _weld(polygon)
	print("navigation: %d polygons in %d ms, %d slivers welded" % [polygon.get_polygon_count(), Time.get_ticks_msec() - began, welded])
	return polygon


## The baker leaves triangles a fraction of a pixel wide. When the map is built their
## edges fall on top of the neighbours' edges and connections break. Merging vertices
## that nearly coincide collapses those slivers and makes the neighbours meet exactly.
func _weld(polygon: NavigationPolygon) -> int:
	var old := polygon.get_vertices()
	var vertices := PackedVector2Array()
	var remap := PackedInt32Array()
	for vertex in old:
		var index := -1
		for i in vertices.size():
			if vertices[i].distance_squared_to(vertex) < 1.0:
				index = i
				break
		if index < 0:
			index = vertices.size()
			vertices.append(vertex)
		remap.append(index)
	var kept: Array[PackedInt32Array] = []
	for i in polygon.get_polygon_count():
		var unique := PackedInt32Array()
		for index in polygon.get_polygon(i):
			if remap[index] not in unique:
				unique.append(remap[index])
		if unique.size() >= 3:
			kept.append(unique)
	var collapsed := polygon.get_polygon_count() - kept.size()
	polygon.clear_polygons()
	polygon.vertices = vertices
	for indices in kept:
		polygon.add_polygon(indices)
	return collapsed
