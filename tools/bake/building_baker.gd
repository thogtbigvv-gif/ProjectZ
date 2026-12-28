class_name BuildingBaker
extends RefCounted
## Blueprint dictionary -> Building scene. Interior walls are derived from the room
## rectangles, so a floor plan only lists rooms and openings.

const PROPS := "res://world/props/baked/"

var _walls: TileSet
var _walls_visual: TileSet
var _ground: TileSet
var _rows: Dictionary
var _ground_rows: Array


func _init() -> void:
	_walls = load(ArtBaker.WALLS_TILESET) as TileSet
	_walls_visual = load(ArtBaker.WALLS_VISUAL_TILESET) as TileSet
	_ground = load(ArtBaker.GROUND_TILESET) as TileSet
	var meta := BakeUtil.read_json(BakeUtil.ART + "tiles/tiles.json")
	_rows = meta.walls.rows
	_ground_rows = meta.ground_rows


func bake(plan: Dictionary, path: String) -> bool:
	var size: Vector2i = plan.size
	var root := Building.new()
	root.name = path.get_file().get_basename().to_pascal_case()
	root.footprint = size
	root.storeys = plan.storeys
	root.y_sort_enabled = true
	_floor(root, plan)
	var back := _wall_layer(root, "BackWalls")
	back.modulate.a = 0.0               # Building shows them when the player can see in
	back.hide()
	# Interior walls are only ever drawn cut down; the full layer just collides.
	var parts := _wall_layer(root, "Partitions")
	parts.hide()
	var part_stubs := _wall_layer(root, "PartitionStubs", false)
	var windows := _group(root, "Windows")
	var openings: Dictionary = plan.openings
	for y in size.y:
		for x in size.x:
			var room := _room_at(plan, Vector2i(x, y))
			for axis: String in ["n", "w"]:
				var step := Vector2i(0, -1) if axis == "n" else Vector2i(-1, 0)
				var neighbour := _room_at(plan, Vector2i(x, y) + step)
				if neighbour == room:
					continue
				var feature: String = openings.get("%s %d %d" % [axis, x, y], "solid")
				var skin: String = plan.rooms[room].skin
				put(back if neighbour < 0 else parts, axis, Vector2i(x, y), "%s_%s" % [skin, feature])
				_glaze(windows, back if neighbour < 0 else parts, axis, Vector2i(x, y), "%s_%s" % [skin, feature])
				if neighbour >= 0:
					put(part_stubs, axis, Vector2i(x, y), skin + ("_stub_door" if feature == "door" else "_stub"))
	var stubs := _wall_layer(root, "FrontStubs", false)
	var front := _wall_layer(root, "FrontWalls")
	_facade(front, stubs, "n", size, plan.front_n, plan.skin, windows)
	_facade(front, stubs, "w", size, plan.front_w, plan.skin, windows)
	var fixtures := _group(root, "Fixtures")
	for item: Array in plan.get("fixtures", []):
		_place(fixtures, item[0], Iso.tile_to_screen(Vector2(item[1], item[2])))
	var furniture := _group(root, "Furniture")
	for item: Array in plan.get("furniture", []):
		var prop := _place(furniture, item[0], Iso.tile_to_screen(Vector2(item[1], item[2]))) as Prop
		prop.entity_id = EntityId.at(item[0], Vector2(item[1], item[2]))
	var doors := _group(root, "Doors")
	for item: Array in plan.get("doors", []):
		var door := _place(doors, "door_%s_%s" % [item[0], item[1]], Iso.tile_to_screen(Vector2(item[2], item[3]))) as Door
		door.entity_id = EntityId.at("door", Vector2(item[2], item[3]))
	_upper(root, plan)
	var ok := BakeUtil.save_scene(root, path)
	root.free()
	return ok


## Paints one full-tile wall by the name of its tile. See Building.put_wall().
func put(layer: TileMapLayer, axis: String, cell: Vector2i, tile: String) -> void:
	Building.put_wall(layer, axis, cell, int(_rows[tile].row))


func make_wall_layer(collides := true) -> TileMapLayer:
	var layer := TileMapLayer.new()
	layer.tile_set = _walls if collides else _walls_visual
	layer.y_sort_enabled = true
	layer.collision_enabled = collides
	layer.navigation_enabled = false
	layer.position = Vector2(-16, 0)
	var west := layer.duplicate() as TileMapLayer
	west.position = Vector2.ZERO
	west.name = "West"
	layer.add_child(west)
	return layer


func _wall_layer(root: Node, layer_name: String, collides := true) -> TileMapLayer:
	return BakeUtil.add(root, make_wall_layer(collides), layer_name) as TileMapLayer


func _facade(front: TileMapLayer, stubs: TileMapLayer, axis: String, size: Vector2i, features: Array, skin: String, windows: Node) -> void:
	for i in features.size():
		var cell := Vector2i(i, size.y) if axis == "n" else Vector2i(size.x, i)
		put(front, axis, cell, "%s_%s" % [skin, features[i]])
		_glaze(windows, front, axis, cell, "%s_%s" % [skin, features[i]])
		put(stubs, axis, cell, skin + ("_stub_door" if features[i] == "door" else "_stub"))


## Puts glass into a wall tile that has a broken version. Other tiles are left alone.
func _glaze(windows: Node, layer: TileMapLayer, axis: String, cell: Vector2i, tile: String) -> void:
	if not _rows.has(tile + "_broken"):
		return
	var pane := WindowPane.new()
	pane.entity_id = EntityId.at("window_" + axis, Vector2(cell))
	pane.position = Iso.tile_to_screen(Vector2(cell))
	pane.layer_name = layer.name
	pane.cell = cell
	pane.axis = axis
	pane.broken_row = int(_rows[tile + "_broken"].row)
	BakeUtil.add(windows, pane, "Window")
	# A little thicker than the wall, so that blows from either side meet the glass first.
	var from := Vector2.ZERO if axis == "n" else Vector2(-32, 16)
	var to := Vector2(32, 16) if axis == "n" else Vector2.ZERO
	var back := Vector2(3.2, -1.6) if axis == "n" else Vector2(-3.2, -1.6)
	var a := from.lerp(to, 0.08)
	var b := from.lerp(to, 0.92)
	var shape := CollisionPolygon2D.new()
	shape.polygon = PackedVector2Array([a - back * 0.5, b - back * 0.5, b + back * 1.5, a + back * 1.5])
	BakeUtil.add(pane, shape, "Shape")


func _floor(root: Node, plan: Dictionary) -> void:
	var layer := TileMapLayer.new()
	layer.tile_set = _ground
	layer.collision_enabled = false
	layer.navigation_enabled = false
	layer.position = Vector2(-32, 0)
	layer.z_index = -17
	BakeUtil.add(root, layer, "Floor")
	for room: Dictionary in plan.rooms:
		_fill(layer, room.rect, room.floor)
	for rug: Rect2i in plan.get("rugs", []):
		_fill(layer, rug, "rug")


func _fill(layer: TileMapLayer, rect: Rect2i, material: String) -> void:
	for y in range(rect.position.y, rect.end.y):
		for x in range(rect.position.x, rect.end.x):
			layer.set_cell(Vector2i(x, y), 0, ground_tile(material, x, y))


func ground_tile(material: String, x: int, y: int) -> Vector2i:
	return Vector2i(posmod(x, 4) + 4 * posmod(y, 4), _ground_rows.find(material))


func _upper(root: Node, plan: Dictionary) -> void:
	var size: Vector2i = plan.size
	var upper := _group(root, "Upper")
	for storey in range(1, int(plan.storeys)):
		var lift := storey * Iso.STOREY_PX
		var layer := BakeUtil.add(upper, make_wall_layer(false), "Storey%d" % storey) as TileMapLayer
		_lift(layer, lift)
		for axis: String in ["n", "w"]:
			var pattern: Array = plan["upper_" + axis]
			for i in pattern.size():
				var cell := Vector2i(i, size.y) if axis == "n" else Vector2i(size.x, i)
				var feature: String = pattern[i]
				if feature == "window" and (i * 7 + storey * 5 + size.x) % 13 == 0:
					feature = "boarded"
				var is_balcony := feature.begins_with("balcony")
				put(layer, axis, cell, "%s_%s" % [plan.skin, "window" if is_balcony else feature])
				if is_balcony:
					var glazed := (i * 3 + storey * 5) % 7 < 4
					var node := _place(upper, "balcony_%s_%s" % ["glazed" if glazed else "open", axis], Iso.tile_to_screen(Vector2(cell))) as MountedProp
					node.lift_px = lift
	var top := int(plan.storeys) * Iso.STOREY_PX
	var roof := TileMapLayer.new()
	roof.tile_set = _ground
	roof.y_sort_enabled = true
	roof.collision_enabled = false
	roof.navigation_enabled = false
	roof.position = Vector2(-32, -top)
	roof.y_sort_origin = top
	BakeUtil.add(upper, roof, "Roof")
	_fill(roof, Rect2i(Vector2i.ZERO, size), "roof")
	var parapet := BakeUtil.add(upper, make_wall_layer(false), "Parapet") as TileMapLayer
	_lift(parapet, top)
	for x in size.x:
		put(parapet, "n", Vector2i(x, 0), plan.skin + "_stub")
		put(parapet, "n", Vector2i(x, size.y), plan.skin + "_stub")
	for y in size.y:
		put(parapet, "w", Vector2i(0, y), plan.skin + "_stub")
		put(parapet, "w", Vector2i(size.x, y), plan.skin + "_stub")


func _lift(layer: TileMapLayer, pixels: int) -> void:
	layer.position.y -= pixels
	layer.y_sort_origin = pixels
	(layer.get_node(^"West") as TileMapLayer).y_sort_origin = pixels


func _group(root: Node, group_name: String) -> Node2D:
	var node := Node2D.new()
	node.y_sort_enabled = true
	return BakeUtil.add(root, node, group_name) as Node2D


func _place(parent: Node, prop: String, at: Vector2) -> Node2D:
	var node := (load(PROPS + prop + ".tscn") as PackedScene).instantiate() as Node2D
	node.position = at
	return BakeUtil.add(parent, node, prop.to_pascal_case()) as Node2D


func _room_at(plan: Dictionary, cell: Vector2i) -> int:
	for i in (plan.rooms as Array).size():
		if (plan.rooms[i].rect as Rect2i).has_point(cell):
			return i
	return -1
