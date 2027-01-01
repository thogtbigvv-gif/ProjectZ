class_name ArtBaker
extends RefCounted
## Sprite sheets -> SpriteFrames, atlases -> TileSets.

## Folders of sheets that are drawn over the survivor, see OverlaySprite.
const OVERLAYS: Array[String] = ["held", "worn"]
const FLAMES := {flame_large = 18, flame_small = 14, embers = 9}
const GROUND_TILESET := "res://world/tilesets/ground.tres"
const WALLS_TILESET := "res://world/tilesets/walls.tres"
## Same tiles without physics, for storeys above ground and cut-down walls. Merely
## switching collision off on a layer is not enough: the navigation baker still reads
## the polygons and would carve the upper storeys out of the ground floor.
const WALLS_VISUAL_TILESET := "res://world/tilesets/walls_visual.tres"

## Wall tiles use a half-size grid: every tile edge is two tiles long there. A wall
## one full tile long cannot be y-sorted correctly against somebody standing at its
## far end; half a tile can, given the characters' collision radius.
const WALL_GRID := Vector2i(32, 16)
## Ground material -> FloorType.
const FLOORS := {snow = "snow", trampled = "snow", asphalt = "hard", pavers = "hard", screed = "hard", boards = "wood", lino = "hard", rug = "soft", roof = "hard", drift = "deep_snow", shirdeg = "soft", parquet = "wood", ulzii = "soft"}


func run() -> bool:
	return _frames("survivor") and _frames("walker") and _frames("sister") and _overlays() and _fire() and _ground() and _walls(true) and _walls(false)


func _frames(character: String) -> bool:
	var dir := BakeUtil.ART + "characters/%s/" % character
	var sheet := BakeUtil.read_json(dir + "sheet.json")
	var cell := int(sheet.cell)
	var frames := SpriteFrames.new()
	var is_packed := FileAccess.file_exists(dir + "atlas.json")
	var known: Dictionary[Array, AtlasTexture] = {}
	var places: Dictionary = BakeUtil.read_json(dir + "atlas.json").frames if is_packed else {}
	var strides := {}
	var hits := {}
	var mouths := {}
	var from_him := {}
	var turns := {}
	for action: String in sheet.actions:
		var info: Dictionary = sheet.actions[action]
		if info.has("stride"):
			strides[StringName(action)] = float(info.stride)
		if info.has("hit"):
			hits[StringName(action)] = int(info.hit)
		if info.has("mouth"):
			mouths[StringName(action)] = Vector2(info.mouth[0], info.mouth[1])
		if info.has("from_him"):
			from_him[StringName(action)] = (info.from_him as Array).map(func(at: Array) -> Vector2: return Vector2(at[0], at[1]))
			turns[StringName(action)] = int(info.turn)
		var texture := load(dir + (character if is_packed else action) + ".png") as Texture2D
		for row in Facing.COUNT:
			var animation := _add_animation(frames, action, row, info.fps, info.loop)
			for column in int(info.frames):
				frames.add_frame(animation, _packed(texture, places[action][row][column], cell, known) if is_packed else _region(texture, Rect2(column * cell, row * cell, cell, cell)))
	frames.remove_animation(&"default")
	if not strides.is_empty():
		frames.set_meta(&"strides", strides)          # metres per cycle, see PlayerAnimation
		frames.set_meta(&"hits", hits)                # the frame on which a blow lands
	if not mouths.is_empty():
		frames.set_meta(&"mouths", mouths)            # metres ahead and above the ground, see Breath
	if not from_him.is_empty():
		frames.set_meta(&"from_him", from_him)        # pixels from his feet to hers, see SisterHold
		frames.set_meta(&"turns", turns)
	return BakeUtil.save(frames, dir + character + "_frames.tres")


func _add_animation(frames: SpriteFrames, action: String, row: int, fps: float, is_loop: bool) -> StringName:
	var animation := StringName("%s_%s" % [action, Facing.SUFFIXES[row]])
	frames.add_animation(animation)
	frames.set_animation_speed(animation, fps)
	frames.set_animation_loop(animation, is_loop)
	return animation


func _region(texture: Texture2D, region: Rect2) -> AtlasTexture:
	var result := AtlasTexture.new()
	result.atlas = texture
	result.region = region
	return result


## `place` is [x, y, w, h, left, top], see tools/art/atlas.py. It looks like the whole cell again.
## `known` are the ones of this sheet: frames that look the same share one, which makes it load faster.
func _packed(texture: Texture2D, place: Array, cell: int, known: Dictionary[Array, AtlasTexture]) -> AtlasTexture:
	if place in known:
		return known[place]
	var result := _region(texture, Rect2(place[0], place[1], place[2], place[3]))
	result.margin = Rect2(place[4], place[5], cell - int(place[2]), cell - int(place[3]))
	known[place] = result
	return result


## Flames and glowing hatches: every frame as wide as FLAMES says.
func _fire() -> bool:
	var ok := true
	for sheet: String in FLAMES:
		var texture := load(BakeUtil.ART + "fx/%s.png" % sheet) as Texture2D
		var frames := SpriteFrames.new()
		frames.set_animation_speed(&"default", 9.0)
		var width: int = FLAMES[sheet]
		for i in texture.get_width() / width:
			var region := AtlasTexture.new()
			region.atlas = texture
			region.region = Rect2(i * width, 0, width, texture.get_height())
			frames.add_frame(&"default", region)
		ok = BakeUtil.save(frames, BakeUtil.ART + "fx/%s_frames.tres" % sheet) and ok
	return ok


## What the survivor holds, wears and suffers: same animation names and frame counts as the body.
func _overlays() -> bool:
	var body := load(BakeUtil.ART + "characters/survivor/survivor_frames.tres") as SpriteFrames
	var ok := true
	for folder in OVERLAYS:
		var dir := BakeUtil.ART + "characters/%s/" % folder
		for file in DirAccess.get_files_at(dir):
			if file.get_extension() == "json":
				ok = _overlay(dir, file.get_basename(), body) and ok
	return ok


func _overlay(dir: String, look: String, body: SpriteFrames) -> bool:
	var sheet := BakeUtil.read_json(dir + look + ".json")
	var texture := load(dir + look + ".png") as Texture2D
	var known: Dictionary[Array, AtlasTexture] = {}
	var frames := SpriteFrames.new()
	for action: String in sheet.frames:
		for row in Facing.COUNT:
			var like := StringName("%s_%s" % [action, Facing.SUFFIXES[row]])
			var animation := _add_animation(frames, action, row, body.get_animation_speed(like), body.get_animation_loop(like))
			for place: Array in sheet.frames[action][row]:
				frames.add_frame(animation, _packed(texture, place, int(sheet.cell), known))
	frames.remove_animation(&"default")
	return BakeUtil.save(frames, dir + look + "_frames.tres")


func _ground() -> bool:
	var tiles := TileSet.new()
	tiles.tile_shape = TileSet.TILE_SHAPE_ISOMETRIC
	tiles.tile_layout = TileSet.TILE_LAYOUT_DIAMOND_DOWN
	tiles.tile_size = Iso.TILE_SIZE
	tiles.add_custom_data_layer()
	tiles.set_custom_data_layer_name(0, "floor")
	tiles.set_custom_data_layer_type(0, TYPE_STRING)
	var materials: Array = BakeUtil.read_json(BakeUtil.ART + "tiles/tiles.json").ground_rows
	for file: String in ["ground", "snow_overlay", "decals"]:
		var source := _atlas("tiles/%s.png" % file, Iso.TILE_SIZE)
		tiles.add_source(source)
		var grid := source.get_atlas_grid_size()
		for y in grid.y:
			for x in grid.x:
				if file == "snow_overlay" and x == 0:
					continue            # mask 0 is empty
				source.create_tile(Vector2i(x, y))
				if file == "ground":
					source.get_tile_data(Vector2i(x, y), 0).set_custom_data("floor", FLOORS[materials[y]])
	return BakeUtil.save(tiles, GROUND_TILESET)


func _walls(physics: bool) -> bool:
	var meta: Dictionary = BakeUtil.read_json(BakeUtil.ART + "tiles/tiles.json").walls
	var cell := Vector2i(int(meta.cell[0]), int(meta.cell[1]))
	var tiles := TileSet.new()
	tiles.tile_shape = TileSet.TILE_SHAPE_ISOMETRIC
	tiles.tile_layout = TileSet.TILE_LAYOUT_DIAMOND_DOWN
	tiles.tile_size = WALL_GRID
	if physics:
		tiles.add_physics_layer(0)
		tiles.set_physics_layer_collision_layer(0, CollisionLayers.WORLD)
		tiles.set_physics_layer_collision_mask(0, 0)
		tiles.add_physics_layer(1)
		tiles.set_physics_layer_collision_layer(1, CollisionLayers.SIGHT)
		tiles.set_physics_layer_collision_mask(1, 0)
	var source := _atlas("world.png", cell)
	source.margins = Vector2i(int(meta.at[0]), int(meta.at[1]))
	source.use_texture_padding = false       # that would be a texture of its own; the tiles have air around them
	tiles.add_source(source)
	# Where the art's reference row sits relative to each half's own grid cell.
	var base := int(meta.base)
	var centre := cell / 2
	var origins: Array[Vector2i] = [
		Vector2i(4 - centre.x, 8 - centre.y + base), Vector2i(4 - centre.x, 16 - centre.y + base),
		Vector2i(20 - centre.x, 16 - centre.y + base), Vector2i(20 - centre.x, 8 - centre.y + base)]
	for wall: Dictionary in (meta.rows as Dictionary).values():
		for column in 4:
			var at := Building.wall_tile(column, int(wall.row))
			source.create_tile(at)
			var data := source.get_tile_data(at, 0)
			data.texture_origin = origins[column]
			data.y_sort_origin = -4
			if not physics:
				continue
			var shape := _edge(column, wall.door)
			data.add_collision_polygon(0)
			data.set_collision_polygon_points(0, 0, shape)
			if wall.sight or wall.door:
				data.add_collision_polygon(1)
				data.set_collision_polygon_points(1, 0, shape)
	return BakeUtil.save(tiles, WALLS_TILESET if physics else WALLS_VISUAL_TILESET)


## Collision outline of one half edge, relative to its cell centre. Door halves only
## keep the jamb. Columns: 0 n-left, 1 n-right, 2 w-left, 3 w-right.
func _edge(column: int, door: bool) -> PackedVector2Array:
	var north := column < 2
	var from := Vector2(0, -8) if north else Vector2(-16, 0)
	var to := Vector2(16, 0) if north else Vector2(0, -8)
	var back := Vector2(3.2, -1.6) if north else Vector2(-3.2, -1.6)
	if door:
		if column % 2 == 0:
			to = from.lerp(to, 0.28)
		else:
			from = from.lerp(to, 0.72)
	return PackedVector2Array([from, to, to + back, from + back])


func _atlas(file: String, cell: Vector2i) -> TileSetAtlasSource:
	var source := TileSetAtlasSource.new()
	source.texture = load(BakeUtil.ART + file) as Texture2D
	source.texture_region_size = cell
	return source
