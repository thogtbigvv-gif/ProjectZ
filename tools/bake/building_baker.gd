class_name BuildingBaker
extends RefCounted
## Blueprint dictionary -> Building scene. Interior walls are derived from the room
## rectangles, so a floor plan only lists rooms and openings.

const PROPS := "res://world/props/baked/"
## On an upper floor, from below to above: floor (-17), stains, far walls, veil, shadows.
const STAIN_Z := -16
const FAR_WALL_Z := -15
const VEIL_Z := -14
## What becomes of walls, by the beginning of their name: [upgrade, from which level on, its looks one after the other].
const CLAD_LATER := {
	home_ = [&"shell", 2, ["clad", "ornate"]],
	cosy_ = [&"insulation", 3, ["fine"]],
}

var _walls: TileSet
var _walls_visual: TileSet
var _ground: TileSet
var _rows: Dictionary
var _ground_rows: Array
var _is_home := false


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
	_is_home = plan.get("is_home", false)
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
	var hangings := _group(root, "Hangings")
	hangings.modulate.a = 0.0
	hangings.hide()
	for item: Array in plan.get("hangings", []):
		_place(hangings, item[0], Iso.tile_to_screen(Vector2(item[1], item[2])))
	if plan.get("is_storey", false):
		back.z_index = FAR_WALL_Z            # nobody is ever behind the walls of an upper floor
		_stain(root, plan.get("stains", []))
		var ledges := _group(root, "Ledges")
		for item: Array in plan.get("ledges", []):
			_place(ledges, item[0], Iso.tile_to_screen(Vector2(item[1], item[2])))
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
		var fixture := _place(fixtures, item[0], Iso.tile_to_screen(Vector2(item[1], item[2])))
		if item.size() > 3:                  # on which storey
			(fixture as MountedProp).lift_px = int(item[3]) * Iso.STOREY_PX
	_furnish(root, plan)
	add_places(root, plan)
	_add_upgrades(root, plan)
	_add_spots(root, plan)
	var doors := _group(root, "Doors")
	for item: Array in plan.get("doors", []):
		var door := _place(doors, "door_%s_%s" % [item[0], item[1]], Iso.tile_to_screen(Vector2(item[2], item[3]))) as Door
		door.entity_id = EntityId.at("door", Vector2(item[2], item[3]))
		if item.size() > 4:
			_lock(door, item[4], item[5] if item.size() > 5 else 0)
	if plan.has("roof"):
		_pitched_roof(root, plan)
		if plan.has("better_roof"):
			for item: Array in plan.better_roof:
				_add_better_roof(root, UpgradeRoof.new(), item)
		for item: Array in plan.get("on_roof", []):
			var part := UpgradeOnRoof.new()
			part.origin = BakeUtil.vec(BakeUtil.get_props()[item[2]].origin)
			part.in_front = item[3] if item.size() > 3 else part.in_front
			_add_better_roof(root, part, item)
	elif not plan.get("is_storey", false):
		_upper(root, plan)
	_climate(root, plan)
	if plan.get("is_storey", false):
		var veil := Veil.new()
		veil.z_index = VEIL_Z
		BakeUtil.add(root, veil, "Veil")
	for pane: WindowPane in windows.get_children():
		pane.starts_broken = "%s %d %d" % [pane.axis, pane.cell.x, pane.cell.y] in plan.get("broken", [])
	if plan.get("is_home", false):
		_glow(root, plan)
		BakeUtil.add(root, Home.new(), "Home")
	var ok := BakeUtil.save_scene(root, path)
	root.free()
	return ok


## A ger: pictures instead of tiles, and a ring of wall with one door in it. `plan.door` is
## the axis of the door like in put(), `plan.look` the letter in the names of its pictures.
func bake_ger(plan: Dictionary, path: String) -> bool:
	const RADIUS := 2.55
	const HALF_DOOR := 0.52
	var props := BakeUtil.get_props()
	var picture := func(parent: Node, node_name: String, file: String, base_y := 0.0, suffix := "") -> Sprite2D:
		var sprite := Sprite2D.new()
		sprite.texture = BakeUtil.prop_texture(file, suffix)
		sprite.centered = false
		sprite.position.y = base_y
		sprite.offset = -BakeUtil.vec(props[file]["origin" + suffix]) - Vector2(0, base_y)
		return BakeUtil.add(parent, sprite, node_name) as Sprite2D
	var root := Ger.new()
	root.name = path.get_file().get_basename().to_pascal_case()
	root.y_sort_enabled = true
	var floor_picture: Sprite2D = picture.call(root, "Floor", "ger_floor")
	floor_picture.z_index = -17
	var depth := RADIUS * Iso.PX_PER_M * 0.5
	var back: Sprite2D = picture.call(root, "BackWalls", "ger_back", -depth)
	back.modulate.a = 0.0
	back.hide()
	picture.call(root, "FrontStubs", "ger_front_" + plan.look, depth)
	var upper := _group(root, "Upper")
	var shadow: Sprite2D = picture.call(upper, "Shadow", "ger_" + plan.look, 0.0, "_shadow")
	shadow.z_index = PropBaker.SHADOW_Z
	picture.call(upper, "Tent", "ger_" + plan.look)
	var walls := StaticBody2D.new()
	walls.collision_layer = CollisionLayers.WORLD | CollisionLayers.SIGHT
	walls.collision_mask = 0
	BakeUtil.add(root, walls, "Walls")
	var door_angle := PI * 0.5 if plan.door == "n" else 0.0
	var gap := asin(HALF_DOOR / RADIUS)
	const SEGMENTS := 18
	for i in SEGMENTS:
		var from := door_angle + gap + (TAU - gap * 2.0) * i / SEGMENTS
		var to := door_angle + gap + (TAU - gap * 2.0) * (i + 1) / SEGMENTS
		var points := PackedVector2Array()
		for corner: Vector2 in [Vector2(from, RADIUS - 0.1), Vector2(from, RADIUS + 0.05), Vector2(to, RADIUS + 0.05), Vector2(to, RADIUS - 0.1)]:
			points.append(Iso.tile_to_screen(Vector2.from_angle(corner.x) * corner.y / Iso.TILE_SIDE_M))
		var shape := CollisionPolygon2D.new()
		shape.polygon = points
		BakeUtil.add(walls, shape, "Wall")
	_furnish(root, plan)
	add_places(root, plan)
	var at := (RADIUS + 0.12) / Iso.TILE_SIDE_M
	var door := _place(_group(root, "Doors"), "door_ger_" + plan.door, Iso.tile_to_screen(Vector2(-0.5, at) if plan.door == "n" else Vector2(at, -0.5))) as Door
	door.entity_id = &"door"
	if plan.has("lock"):
		if plan.lock == "sealed":
			door.is_sealed = true
			root.is_closed = true
			_smoke(upper, NodePath(), Vector2(0, -78), 60.0)
			upper.get_node(^"Smoke").add_to_group(&"neighbour_smoke", true)
		else:
			_lock(door, plan.lock, 0)
	var climate := RoomClimate.new()
	climate.rooms = [Rect2i(-2, -2, 4, 4)] as Array[Rect2i]
	climate.areas = [PI * pow(RADIUS / Iso.TILE_SIDE_M, 2.0)]
	climate.holds_warmth_for = 110.0
	BakeUtil.add(root, climate, "Climate")
	var ok := BakeUtil.save_scene(root, path)
	root.free()
	return ok


func _climate(root: Node, plan: Dictionary) -> void:
	var climate := RoomClimate.new()
	for room: Dictionary in plan.rooms:
		climate.rooms.append(room.rect)
		climate.areas.append(0.0)
	for y in (plan.size as Vector2i).y:
		for x in (plan.size as Vector2i).x:
			climate.areas[_room_at(plan, Vector2i(x, y))] += 1.0
	climate.holds_warmth_for = plan.get("holds_warmth_for", climate.holds_warmth_for)
	for key: String in plan.openings:
		var parts := key.split(" ")
		var cell := Vector2(int(parts[1]), int(parts[2]))
		var has_door := (plan.doors as Array).any(func(door: Array) -> bool: return door[1] == parts[0] and Vector2(door[2], door[3]) == cell)
		if plan.openings[key] == "door" and not has_door:
			climate.open_passages.append(Iso.tile_to_screen(cell + (Vector2(0.5, 0) if parts[0] == "n" else Vector2(0, 0.5))))
	BakeUtil.add(root, climate, "Climate")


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
	if _rows.has(tile + "_boarded"):
		pane.boarded_row = int(_rows[tile + "_boarded"].row)
	if _rows.has(tile + "_shuttered"):
		pane.shuttered_row = int(_rows[tile + "_shuttered"].row)
	if _rows.has(tile + "_armoured"):
		pane.armoured_row = int(_rows[tile + "_armoured"].row)
	for start: String in CLAD_LATER:
		if tile.begins_with(start) and _is_home:
			pane.clad_upgrade = CLAD_LATER[start][0]
			pane.clad_from = CLAD_LATER[start][1]
			for look: String in CLAD_LATER[start][2]:
				for state: String in ["", "_broken", "_boarded", "_shuttered", "_armoured"]:
					pane.clad_rows.append(int(_rows[look + "_window" + state].row))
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


## What lies on the floor and is part of it: [decal, x, y].
func _stain(root: Node, stains: Array) -> void:
	var layer := TileMapLayer.new()
	layer.tile_set = _ground
	layer.collision_enabled = false
	layer.navigation_enabled = false
	layer.position = Vector2(-32, 0)
	layer.z_index = STAIN_Z
	BakeUtil.add(root, layer, "Stains")
	var decals: Array = BakeUtil.read_json(BakeUtil.ART + "tiles/tiles.json").decals
	for item: Array in stains:
		layer.set_cell(Vector2i(item[1], item[2]), 2, Vector2i(decals.find(item[0]), 0))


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
				var skin: String = plan.get("upper_skins", {}).get("%s %d" % [axis, i], plan.skin)
				if "%s %d %d" % [axis, i, storey] in plan.get("upper_broken", []):
					feature = "window_broken"
					skin = plan.skin
				put(layer, axis, cell, "%s_%s" % [skin, "window" if is_balcony else feature])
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


## One picture for the whole roof. Its front edge has a corner, so it is cut there: each half
## sorts along its own side of the house.
func _pitched_roof(root: Building, plan: Dictionary) -> void:
	var size := Vector2(plan.size)
	var info: Dictionary = BakeUtil.get_props()[plan.roof]
	var texture := BakeUtil.prop_texture(plan.roof)
	var upper := _group(root, "Upper")
	var left := Iso.tile_to_screen(Vector2(0, size.y))
	var corner := Iso.tile_to_screen(size)
	var right := Iso.tile_to_screen(Vector2(size.x, 0))
	var bend := int(corner.x + info.origin[0])
	for half: Array in [[Vector2i(0, bend), 0.5, Vector2(left.x, corner.x), corner.y - corner.x * 0.5],
			[Vector2i(bend, texture.get_width()), -0.5, Vector2(corner.x, right.x), corner.y + corner.x * 0.5]]:
		var picture := DepthSlicedSprite2D.new()
		picture.texture = texture
		picture.origin = BakeUtil.vec(info.origin)
		picture.columns = half[0]
		picture.slope = half[1]
		picture.span = half[2]
		picture.base_y = half[3] + 8.0          # in front of the walls it rests on
		BakeUtil.add(upper, picture, "Roof")
	root.roof_height_px = plan.roof_height_px
	_smoke(upper, NodePath("../../Furniture/%s/Heat" % (plan.smoke_from as String).to_pascal_case()), plan.chimney, corner.y + 12.0)


## `base_y` is its depth: in front of the roof it rises from.
func _smoke(upper: Node, fire: NodePath, chimney: Vector2, base_y: float) -> void:
	var smoke := ChimneySmoke.new()
	smoke.fire_path = fire
	smoke.position.y = base_y
	smoke.chimney = chimney - Vector2(0, base_y)
	BakeUtil.add(upper, smoke, "Smoke")


## Light behind the near windows, and on the snow below them.
func _glow(root: Node, plan: Dictionary) -> void:
	var size: Vector2i = plan.size
	for x in size.x:
		if plan.front_n[x] != "window":
			continue
		var glow := WindowGlow.new()
		glow.cell = Vector2i(x, size.y)
		glow.position = Iso.tile_to_screen(Vector2(x + 0.5, size.y)) + Vector2(0, 9)
		BakeUtil.add(root.get_node(^"Upper"), glow, "Glow")
		var light := WorldLight.new()
		light.texture = load(BakeUtil.ART + "fx/light_pool.png") as Texture2D
		light.color = Color("ffb765")
		light.radius_m = 2.4
		light.strength = 0.6
		light.is_lit = false
		light.is_visible_to_zombies = false       # HomeWatch sees to who is drawn by it
		light.position = Iso.tile_to_screen(Vector2(0, 0.75)) - Vector2(0, 9)
		BakeUtil.add(glow, light, "Light")


func _add_upgrades(root: Node, plan: Dictionary) -> void:
	for item: Array in plan.get("better_walls", []):
		_add_better_walls(root, plan, item)
	for item: Array in plan.get("better_rooms", []):
		_add_better_rooms(root, plan, item)
	for item: Array in plan.get("better_floors", []):
		var felt := UpgradeTiles.new()
		for y in range((item[3] as Rect2i).position.y, (item[3] as Rect2i).end.y):
			for x in range((item[3] as Rect2i).position.x, (item[3] as Rect2i).end.x):
				felt.ground.append(Vector2i(x, y))
		felt.ground_row = _ground_rows.find(item[2])
		_add_change(root, felt, item[0], item[1], ^"../Floor")
	for item: Array in plan.get("upgrades", []):
		var is_on_wall: bool = (load(PROPS + item[2] + ".tscn") as PackedScene).get_state().get_node_type(0) == &"Node2D"
		add_upgrade_part(root.get_node(^"Hangings" if is_on_wall else ^"Furniture"), item)


func _add_change(parent: Node, part: UpgradeTiles, upgrade: String, from_level: int, layer: NodePath) -> void:
	part.upgrade = StringName(upgrade)
	part.from_level = from_level
	part.layer = layer
	BakeUtil.add(parent, part, "Upgrade")


## `item` is [upgrade, from which level on, prop]: see _pitched_roof().
func _add_better_roof(root: Node, part: UpgradeRoof, item: Array) -> void:
	part.upgrade = StringName(item[0])
	part.from_level = item[1]
	part.picture = BakeUtil.prop_texture(item[2])
	for half in root.get_node(^"Upper").get_children():
		if half is DepthSlicedSprite2D:
			part.halves.append(NodePath("../Upper/" + half.name))
	BakeUtil.add(root, part, "Upgrade")


## `item` is [upgrade, from which level on, skin]: of the facade. The windows see to themselves.
func _add_better_walls(root: Node, plan: Dictionary, item: Array) -> void:
	var size: Vector2i = plan.size
	for feature: String in ["solid", "door"]:
		var part := UpgradeTiles.new()
		part.wall_row = int(_rows["%s_%s" % [item[2], feature]].row)
		for x in size.x:
			if plan.front_n[x] == feature:
				part.north.append(Vector2i(x, size.y))
		for y in size.y:
			if plan.front_w[y] == feature:
				part.west.append(Vector2i(size.x, y))
		_add_change(root, part, item[0], item[1], ^"../FrontWalls")


## `item` is [upgrade, from which level on, old skin, new skin]: of the walls one sees from inside, and of
## what is drawn of those between the rooms.
func _add_better_rooms(root: Node, plan: Dictionary, item: Array) -> void:
	var size: Vector2i = plan.size
	var parts: Dictionary[String, UpgradeTiles] = {}
	for y in size.y:
		for x in size.x:
			var cell := Vector2i(x, y)
			var room := _room_at(plan, cell)
			for axis: String in ["n", "w"]:
				var neighbour := _room_at(plan, cell + (Vector2i(0, -1) if axis == "n" else Vector2i(-1, 0)))
				var feature: String = (plan.openings as Dictionary).get("%s %d %d" % [axis, x, y], "solid")
				if neighbour == room or plan.rooms[room].skin != item[2] or neighbour < 0 and feature == "window":
					continue
				var tile: String = feature if neighbour < 0 else "stub_door" if feature == "door" else "stub"
				if not parts.has(tile):
					parts[tile] = UpgradeTiles.new()
					parts[tile].wall_row = int(_rows["%s_%s" % [item[3], tile]].row)
				(parts[tile].north if axis == "n" else parts[tile].west).append(cell)
	for tile: String in parts:
		_add_change(root, parts[tile], item[0], item[1], ^"../PartitionStubs" if tile.begins_with("stub") else ^"../BackWalls")


## `runs` are those of the blueprint, [axis, x, y, length].
func add_better_fence(parent: Node, item: Array, runs: Array, layer: NodePath) -> void:
	var part := UpgradeTiles.new()
	part.wall_row = int(_rows[item[2]].row)
	for run: Array in runs:
		for i in int(run[3]):
			if run[0] == "n":
				part.north.append(Vector2i(run[1] + i, run[2]))
			else:
				part.west.append(Vector2i(run[1], run[2] + i))
	_add_change(parent, part, item[0], item[1], layer)


## `item` is [upgrade, from which level on, prop, x, y, from which level on it is gone again].
static func add_upgrade_part(parent: Node, item: Array) -> void:
	var part := UpgradePart.new()
	part.upgrade = StringName(item[0])
	part.from_level = item[1]
	part.until_level = item[5] if item.size() > 5 else 0
	part.scene = load(PROPS + item[2] + ".tscn") as PackedScene
	var thing := part.scene.instantiate()
	if thing is Prop:
		part.height_px = maxi(-int((thing as Prop).cover_rect.position.y), 0)
	thing.free()
	part.entity_id = EntityId.at(item[2], Vector2(item[3], item[4]))
	part.position = Iso.tile_to_screen(Vector2(item[3], item[4])).round()
	BakeUtil.add(parent, part, "Upgrade")


func _add_spots(root: Node, plan: Dictionary) -> void:
	if not plan.has("spots"):
		return
	var spots := _group(root, "Spots")
	for item: Array in plan.spots:
		var spot := ActivitySpot.new()
		spot.id = StringName(item[0])
		spot.position = Iso.tile_to_screen(Vector2(item[1], item[2])).round()
		spot.facing = Facing.SUFFIXES.find(item[3])
		spot.lift_px = item[4] if item.size() > 4 else 0.0
		BakeUtil.add(spots, spot, "Spot")


func _furnish(root: Node, plan: Dictionary) -> void:
	var furniture := _group(root, "Furniture")
	for item: Array in plan.get("furniture", []):
		var prop := _place(furniture, item[0], Iso.tile_to_screen(Vector2(item[1], item[2]))) as Prop
		prop.entity_id = EntityId.at(item[0], Vector2(item[1], item[2]))
		stock_up(prop, item)


static func add_places(root: Node, plan: Dictionary) -> void:
	for item: Array in plan.get("places", []):
		var place := LootPlace.new()
		place.id = StringName(item[0])
		place.kind = load("res://data/places/%s.tres" % item[1]) as LootPlaceKind
		place.areas.assign(item[2])
		BakeUtil.add(root, place, "Place" + (item[0] as String).to_pascal_case())


## `how` is "locked", "keyed" (there is a key somewhere), "boarded", "open" or "broken"; for
## `bolt_side` see Door.
func _lock(door: Door, how: String, bolt_side: int) -> void:
	door.is_open = how == "open"
	door.starts_broken = how == "broken"
	door.is_locked = how in ["locked", "keyed", "boarded"]
	door.is_boarded = how == "boarded"
	door.key = &"flat_key" if how == "keyed" else &""
	door.bolt_side = bolt_side


## The optional 4th and 5th part of an entry: which loot table, and how much of it is left.
## For things to read the 4th is the text.
static func stock_up(prop: Prop, item: Array) -> void:
	if prop.has_node(^"Note"):
		prop.text_key = item[3]
		return
	if item.size() > 3 and not (item[3] as String).is_empty():
		prop.loot = load("res://data/loot/%s.tres" % item[3]) as LootTable
	if item.size() > 4:
		prop.stock = item[4]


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
	for i in range((plan.rooms as Array).size() - 1, -1, -1):
		if (plan.rooms[i].rect as Rect2i).has_point(cell):
			return i
	return -1
