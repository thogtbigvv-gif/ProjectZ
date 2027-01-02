class_name PropBaker
extends RefCounted
## props.json + PNGs -> one scene per prop, plus door scenes.

const DIR := "res://world/props/baked/"
const PX_PER_AXIS_M := 22.6274      # screen x per metre along a tile axis
const SHADOW_Z := -10
const RUBBLE_Z := -8                 # on the floor, above shadows
const DOOR_HEALTH := {wood = 120.0, steel = 600.0, ger = 90.0, gate = 100.0}
const TALL_ENOUGH_TO_HIDE := 1.6
const CONTAINERS := {
	fridge = "refrigerator", kitchen_cabinet_x = "kitchen_cabinet", wardrobe_x = "wardrobe", wardrobe_y = "wardrobe",
	crates = "storage_box", shelf_x = "shop_shelf", shelf_y = "shop_shelf", medical_cabinet_x = "medical_cabinet",
	cabinet_x = "chest", cabinet_y = "chest", woodpile = "woodpile",
	desk_x = "desk", desk_y = "desk", nightstand = "nightstand", washstand = "bathroom_cabinet", toilet_x = "cistern", toilet_y = "cistern",
	washer = "washing_machine", workbench = "workbench", ger_shelf_x = "dish_shelf", ger_shelf_y = "dish_shelf", counter_x = "counter", counter_y = "counter",
	car_blue_x = "car", car_blue_y = "car", car_white_x = "car", car_white_y = "car", car_red_y = "car", car_wreck_x = "car", van_x = "van", van_y = "van",
	kiosk = "kiosk", shed = "shed", outhouse = "outhouse", doghouse = "doghouse", water_cart = "water_cart", coal_bin = "coal_bin",
	pantry_shelf = "pantry", wood_box = "wood_box", big_chest = "big_chest", weapon_rack = "weapon_rack", wood_rack_y = "wood_rack", bookshelf_x = "bookshelf", bookshelf_y = "bookshelf", child_bed = "under_bed",
	basket = "basket", mailboxes_y = "mailboxes", suitcase = "suitcase", book_pile = "book_pile", tv_stand = "tv_stand", ham_desk = "ham_desk",
	jar_rack = "jar_rack", medicine_chest = "medicine_chest", parts_cabinet = "parts_cabinet",
	dumpster = "dumpster", trash_bin = "trash", trash_heap = "trash",
}
## Containers whose front looks along x, without an "_y" in their names.
const FACE_X := ["weapon_rack", "jar_rack", "parts_cabinet"]
## Water that is kept: [metres from its middle to where one stands].
const WATER := {water_barrel = 0.42, water_tank = 0.42}
## Things one can make a fire in: [type, flame, where its foot is (x, y and height in metres)].
const FIRES := {
	stove = ["iron_stove", "embers", Vector3(0.06, 0.24, 0.31)],
	ger_stove = ["ger_stove", "embers", Vector3(0.0, 0.23, 0.25)],
	fireplace = ["fireplace", "flame_small", Vector3(0.0, 0.26, 0.20)],
	fire_barrel = ["fire_barrel", "flame_large", Vector3(0.0, 0.0, 0.72)],
	home_stove = ["home_stove", "embers", Vector3(-0.22, 0.31, 0.27)],
}
## Where one can lie or sit down: [name, how well one sleeps, bedding in degrees, share of the wind
## kept off, the seat in metres, the way one looks on it or -1, height on the screen of whoever lies
## on it]. The pillow is at the far end of a bed.
const REST_SPOTS := {
	bed_x = ["REST_BED", 1.0, 7.0, 0.0, Rect2(-0.95, -0.45, 1.9, 0.9), -1, 16.0], bed_y = ["REST_BED", 1.0, 7.0, 0.0, Rect2(-0.45, -0.95, 0.9, 1.9), -1, 16.0],
	mattress = ["REST_MATTRESS", 0.8, 5.0, 0.0, Rect2(-0.9, -0.4, 1.8, 0.8), -1, 6.0], bedding = ["REST_MATTRESS", 0.8, 6.0, 0.0, Rect2(-0.8, -0.8, 0.76, 1.6), -1, 7.0],
	armchair_x = ["REST_ARMCHAIR", 0.6, 3.0, 0.0, Rect2(-0.2, -0.3, 0.4, 0.6), Facing.SW, 0.0], armchair_y = ["REST_ARMCHAIR", 0.6, 3.0, 0.0, Rect2(-0.3, -0.2, 0.6, 0.4), Facing.SE, 0.0],
	bench = ["REST_BENCH", 0.0, 0.0, 0.0, Rect2(-0.65, -0.2, 1.3, 0.4), Facing.SW, 0.0], bus_stop = ["REST_BUS_STOP", 0.0, 0.0, 0.7, Rect2(-1.2, -0.5, 2.0, 0.36), Facing.SW, 0.0],
}
## Wooden furniture: [toughness, firewood, planks, rags]. See Breakable.
const BREAKABLES := {
	table = [60.0, 1, 1, 0], wardrobe_x = [120.0, 2, 2, 0], wardrobe_y = [120.0, 2, 2, 0], cabinet_x = [90.0, 2, 1, 0], cabinet_y = [90.0, 2, 1, 0],
	crates = [60.0, 1, 0, 0], desk_x = [90.0, 2, 1, 0], desk_y = [90.0, 2, 1, 0], nightstand = [40.0, 1, 0, 0], workbench = [160.0, 2, 2, 0],
	bed_x = [90.0, 2, 0, 1], bed_y = [90.0, 2, 0, 1], armchair_x = [70.0, 1, 0, 2], armchair_y = [70.0, 1, 0, 2],
	ger_shelf_x = [50.0, 1, 0, 0], ger_shelf_y = [50.0, 1, 0, 0], bench = [70.0, 2, 0, 0], doghouse = [70.0, 2, 0, 0],
	chair_x = [30.0, 1, 0, 0], chair_y = [30.0, 1, 0, 0],
}
## Iron that is left of wooden furniture as well, see Breakable.
const FITTINGS := {wardrobe_x = "lock", wardrobe_y = "lock"}
## Machines and shelves of steel: [toughness, what they are made of]. See Breakable.
const METAL := {
	fridge = [150.0, {sheet_metal = 2, wire = 2, copper_pipe = 1}], washer = [150.0, {sheet_metal = 1, wire = 2, copper_pipe = 1}],
	shelf_x = [110.0, {sheet_metal = 1, steel_pipe = 1}], shelf_y = [110.0, {sheet_metal = 1, steel_pipe = 1}],
}
## What one gets out of cars and barrels, one line for every piece of work. See Salvage.
const CAR := ["wire 1, car_battery 0.5, battery 0.4", "rag 2, felt 0.5", "sheet_metal 1, nails 2"]
const VAN := ["wire 2, car_battery 0.7, battery 0.4", "rag 2, felt 1", "sheet_metal 1, nails 3", "sheet_metal 1, steel_pipe 0.5"]
const SALVAGE := {
	car_blue_x = CAR, car_blue_y = CAR, car_white_x = CAR, car_white_y = CAR, car_red_y = CAR, car_wreck_x = ["wire 1", "sheet_metal 1, nails 2"],
	van_x = VAN, van_y = VAN, barrel = ["sheet_metal 1"], solar_stand = ["solar_panel 1, wire 1"], brick_pile = ["bricks 3", "bricks 2"],
}
## How far one sees from up there, in metres. See LookoutPost.
const LOOKOUTS := {lookout = 32.0, lookout_fort = 46.0}
## Trees one can fell: [toughness, firewood].
const TREES := {tree_a = [260.0, 5], tree_b = [260.0, 5], pine_a = [340.0, 7], pine_b = [340.0, 7]}
## What waits for uninvited guests: [kind, damage, impact, how many it is good for]. See Trap.
const TRAPS := {spike_row = ["spikes", 38.0, 100.0, 5], spike_row_iron = ["stakes", 55.0, 120.0, 12], live_wire_x = ["current", 14.0, 110.0, 0], live_wire_y = ["current", 14.0, 110.0, 0], nail_board = ["nails", 24.0, 90.0, 6], tin_line_x = ["tins", 0.0, 0.0, 0], tin_line_y = ["tins", 0.0, 0.0, 0]}
## Things that have a story, see Memento: [id, name].
const MEMENTOS := {
	family_photos_w = ["photos", "MEMENTO_PHOTOS"], telephone = ["telephone", "MEMENTO_TELEPHONE"], coat_rack = ["coats", "MEMENTO_COATS"],
	radio_table_x = ["radio", "MEMENTO_RADIO"], radio_table_y = ["radio", "MEMENTO_RADIO"], play_corner = ["toys", "MEMENTO_TOYS"],
	# Those of other people, in the block
	photo_wall_n = ["others_photos", "MEMENTO_OTHERS_PHOTOS"], photo_wall_w = ["others_photos", "MEMENTO_OTHERS_PHOTOS"], calendar_n = ["calendar", "MEMENTO_CALENDAR"],
	calendar_w = ["calendar", "MEMENTO_CALENDAR"], toys_floor = ["others_toys", "MEMENTO_OTHERS_TOYS"], tins_floor = ["tins", "MEMENTO_TINS"], sled = ["sled", "MEMENTO_SLED"],
	roof_ladder_n = ["hatch", "MEMENTO_HATCH"], meter_box_n = ["meters", "MEMENTO_METERS"],
}
## Flights of stairs, see Stairs: [1 up or -1 down, blocked by furniture].
const STAIRS := {stair_block = [1, true], stairs_up = [1, false], stairs_down = [-1, false]}
## Vehicles whose battery may have survived the frost, see CarAlarm.
const RADIOS := ["radio_table_x", "radio_table_y", "ham_desk"]
const ALARMS := ["car_blue_x", "car_blue_y", "car_white_x", "car_white_y", "car_red_y", "van_x", "van_y"]
## What takes its time: [item it wants, what is left of that, what it gives, how many, hours, action], see Ripener.
const RIPENING := {
	drying_rack = ["raw_hare", "hare_pelt", "borts", 3, 20.0, "ACTION_HANG_UP"], onion_jars = ["water_bottle", "empty_bottle", "onion", 3, 36.0, "ACTION_WATER_ONIONS"],
}
## Parts of buildings, see BuildingBaker.bake_ger().
const PARTS := ["house_roof", "house_roof_mended", "house_roof_fine", "roof_panels", "roof_panels_more", "roof_snow", "ger_a", "ger_b", "ger_back", "ger_front_a", "ger_front_b", "ger_floor"]


var _debris_origin := Vector2.ZERO


func run() -> bool:
	var ok := true
	var props := BakeUtil.get_props()
	_debris_origin = BakeUtil.vec(props.debris_wood.origin)
	for prop_name: String in props:
		var info: Dictionary = props[prop_name]
		if prop_name.begins_with("door_") or prop_name in ["item_pile", "debris_wood", "debris_metal", "supply_crate", "branches"] or prop_name in PARTS or prop_name.ends_with("_full") or prop_name.ends_with("_stripped") or props.has(prop_name.trim_suffix("_open")) and prop_name.ends_with("_open"):
			continue
		var root := _mounted(prop_name, info) if info.has("wall") else _solid(prop_name, info, BakeUtil.vec(props.stairs_up.origin))
		ok = BakeUtil.save_scene(root, DIR + prop_name + ".tscn") and ok
		if TREES.has(prop_name):                 # behind the edge of the world nobody fells them
			for part: NodePath in [^"Breakable", ^"Debris"]:
				root.get_node(part).free()
			ok = BakeUtil.save_scene(root, DIR + prop_name + "_far.tscn") and ok
		root.free()
	for axis: String in ["n", "w"]:
		var boards := _sliced(BakeUtil.prop_texture("door_%s_boards" % axis), BakeUtil.vec(props["door_%s_boards" % axis].origin),
				0.5 if axis == "n" else -0.5, Vector2(0, 32) if axis == "n" else Vector2(-32, 0), 1.0)
		boards.name = "Boards"
		ok = BakeUtil.save_scene(boards, DIR + "door_boards_%s.tscn" % axis) and ok
		boards.free()
		var braces := _sliced(BakeUtil.prop_texture("door_%s_braces" % axis), BakeUtil.vec(props["door_%s_braces" % axis].origin),
				0.5 if axis == "n" else -0.5, Vector2(0, 32) if axis == "n" else Vector2(-32, 0), 1.0)
		braces.name = "Braces"
		ok = BakeUtil.save_scene(braces, DIR + "door_braces_%s.tscn" % axis) and ok
		braces.free()
		var plates := _sliced(BakeUtil.prop_texture("door_%s_plates" % axis), BakeUtil.vec(props["door_%s_plates" % axis].origin),
				0.5 if axis == "n" else -0.5, Vector2(0, 32) if axis == "n" else Vector2(-32, 0), 1.0)
		plates.name = "Plates"
		ok = BakeUtil.save_scene(plates, DIR + "door_plates_%s.tscn" % axis) and ok
		plates.free()
		var steel := _sliced(BakeUtil.prop_texture("door_%s_steel" % axis), BakeUtil.vec(props["door_%s_steel" % axis].origin),
				0.5 if axis == "n" else -0.5, Vector2(0, 32) if axis == "n" else Vector2(-32, 0), 1.0)
		steel.name = "Steel"
		ok = BakeUtil.save_scene(steel, DIR + "door_steel_cover_%s.tscn" % axis) and ok
		steel.free()
	for pile: String in ["item_pile", "supply_crate", "branches"]:
		ok = BakeUtil.save(BakeUtil.prop_texture(pile), DIR + pile + ".tres") and ok
	var letter := _letter_in_van()
	ok = BakeUtil.save_scene(letter, DIR + "letter_in_van.tscn") and ok
	letter.free()
	for style: String in ["wood", "steel", "ger", "gate"]:
		for axis: String in ["n", "w"]:
			var door := _door(style, axis, props)
			ok = BakeUtil.save_scene(door, DIR + "door_%s_%s.tscn" % [style, axis]) and ok
			door.free()
	return ok


func _solid(prop_name: String, info: Dictionary, props_origin := Vector2.ZERO) -> Node2D:
	var root := Prop.new()
	root.name = prop_name.to_pascal_case()
	root.y_sort_enabled = true
	root.collision_layer = CollisionLayers.WORLD | (CollisionLayers.SIGHT if info.get("sight", false) else 0)
	root.collision_mask = 0
	if info.has("origin_shadow"):
		var shadow := _sprite(BakeUtil.prop_texture(prop_name, "_shadow"), BakeUtil.vec(info.origin_shadow))
		shadow.z_index = SHADOW_Z
		BakeUtil.add(root, shadow, "Shadow")
	var texture := BakeUtil.prop_texture(prop_name)
	var origin := BakeUtil.vec(info.origin)
	var visual: Node2D
	if info.has("slice"):
		var along_x: bool = info.slice == "x"
		var length: float = info.size[0] if along_x else info.size[1]
		visual = _sliced(texture, origin, 0.5 if along_x else -0.5, Vector2(-0.5, 0.5) * length * PX_PER_AXIS_M, 0.0)
	else:
		visual = _sprite(texture, origin)
	BakeUtil.add(root, visual, "Visual")
	if BakeUtil.get_props().has(prop_name + "_open"):
		root.open_picture = BakeUtil.prop_texture(prop_name + "_open")
		root.open_origin = BakeUtil.vec(BakeUtil.get_props()[prop_name + "_open"].origin)
	for outline in _outlines(info):
		var shape := CollisionPolygon2D.new()
		shape.polygon = outline
		BakeUtil.add(root, shape, "Shape")
	var size := Vector2.ONE * float(info.circle) * 2.0 if info.has("circle") else BakeUtil.vec(info.size)
	if CONTAINERS.has(prop_name):
		_container(root, CONTAINERS[prop_name], prop_name.ends_with("_y") or prop_name in FACE_X, size)
	if prop_name in ALARMS:
		BakeUtil.add(root, CarAlarm.new(), "Alarm")
	if prop_name in ["note", "letter"]:
		_note(root)
	if MEMENTOS.has(prop_name):
		_memento(root, MEMENTOS[prop_name], Vector2(0, size.y * 0.5 + 0.1) if not prop_name.ends_with("_y") else Vector2(size.x * 0.5 + 0.1, 0))
	if REST_SPOTS.has(prop_name):
		_rest_spot(root, REST_SPOTS[prop_name])
	if BREAKABLES.has(prop_name):
		_breakable(root, BREAKABLES[prop_name], _debris_origin)
		if FITTINGS.has(prop_name):
			(root.get_node(^"Breakable") as Breakable).yields[StringName(FITTINGS[prop_name])] = 1
	if METAL.has(prop_name):
		_breakable(root, [METAL[prop_name][0], 0, 0, 0], BakeUtil.vec(BakeUtil.get_props().debris_metal.origin), "debris_metal")
		var breakable := root.get_node(^"Breakable") as Breakable
		breakable.is_metal = true
		for id: String in METAL[prop_name][1]:
			breakable.yields[StringName(id)] = METAL[prop_name][1][id]
	if SALVAGE.has(prop_name):
		_salvage(root, prop_name, size)
	if TREES.has(prop_name):
		var tree: Array = TREES[prop_name]
		_breakable(root, [tree[0], tree[1], 0, 0], _debris_origin)
		(root.get_node(^"Breakable") as Breakable).needs_axe = true
	if TRAPS.has(prop_name):
		_trap(root, TRAPS[prop_name], size)
	if STAIRS.has(prop_name):
		_stairs(root, STAIRS[prop_name], size.y, props_origin)
	if prop_name == "rope_end":
		var rope := RopeDown.new()
		rope.position = Iso.tile_to_screen(Vector2(0, -0.35) / Iso.TILE_SIDE_M)
		_touchable(root, rope, "Rope", 0.45)
	if prop_name == "toolbox":
		_touchable(root, Toolbox.new(), "Tools", 0.45)
	if prop_name == "snare":
		var catch := _sprite(load(BakeUtil.ART + "items/raw_hare.png") as Texture2D, Vector2(16, 14))
		catch.visible = false
		BakeUtil.add(root, catch, "Catch")
		_touchable(root, Snare.new(), "Snare", 0.45)
	if RIPENING.has(prop_name):
		_ripener(root, prop_name, size)
	if prop_name == "battery_bank":
		_touchable(root, PowerBox.new(), "PowerBox", 0.6)
	if WATER.has(prop_name):
		var barrel := WaterBarrel.new()
		barrel.position = Iso.tile_to_screen(Vector2(-WATER[prop_name], 0) / Iso.TILE_SIDE_M)
		_touchable(root, barrel, "Water", 0.5)
	if LOOKOUTS.has(prop_name):
		var post := LookoutPost.new()
		post.reach_m = LOOKOUTS[prop_name]
		post.position = Iso.tile_to_screen(Vector2(-0.25, size.y * 0.5 + 0.2) / Iso.TILE_SIDE_M)      # the foot of the ladder
		_touchable(root, post, "Post", 0.6)
	if prop_name == "floor_lamp":
		_lamp(root, 1.36, 6.6, Color("ffe2b0"), false, true)
	if prop_name.begins_with("bulbs_"):
		_lamp(root, 2.1, 3.8, Color("ffe2b0"), true, true)
	if prop_name == "oil_lamp":
		_lamp(root)
	if prop_name == "street_lamp":
		_street_lamp(root)
	if prop_name in RADIOS:
		root.add_to_group(&"radios", true)
	if prop_name == "basket":
		BakeUtil.add(root, Neighbour.new(), "Neighbour")
	if FIRES.has(prop_name):
		_fire(root, FIRES[prop_name], size.y)
	root.cover_rect = Rect2(-origin, texture.get_size())
	root.fades = info.height >= TALL_ENOUGH_TO_HIDE and texture.get_width() > 40 and not prop_name.begins_with("tree") and not prop_name.begins_with("swing")
	return root


## Used from its foot. One that is blocked has a second picture for afterwards.
func _stairs(root: Node2D, info: Array, length: float, clear_origin: Vector2) -> void:
	var stairs := Stairs.new()
	stairs.leads = info[0]
	stairs.is_blocked = info[1]
	stairs.position = Iso.tile_to_screen(Vector2(0, length * 0.5 + 0.1) / Iso.TILE_SIDE_M)
	_touchable(root, stairs, "Stairs", 0.5)
	if stairs.is_blocked:
		var clear := _sliced(BakeUtil.prop_texture("stairs_up"), clear_origin, -0.5, Vector2(-0.5, 0.5) * length * PX_PER_AXIS_M, 0.0)
		clear.visible = false
		BakeUtil.add(root, clear, "Clear")


## What one bumps into: the footprint, or the list of [x, y, width, depth] in metres that
## things one can walk into come with.
func _outlines(info: Dictionary) -> Array[PackedVector2Array]:
	if info.has("circle"):
		return [Iso.ground_circle(info.circle)]
	if not info.has("solids"):
		return [Iso.ground_box(BakeUtil.vec(info.size))]
	var result: Array[PackedVector2Array] = []
	for part: Array in info.solids:
		result.append(Transform2D(0.0, Iso.tile_to_screen(Vector2(part[0], part[1]) / Iso.TILE_SIDE_M)) * Iso.ground_box(Vector2(part[2], part[3])))
	return result


## Nothing to see: one only looks there after having been told where. See UpgradePart.
func _letter_in_van() -> Node2D:
	var root := Node2D.new()
	root.name = "LetterInVan"
	var note := Note.new()
	note.prompt_key = "ACTION_LOOK_UNDER_SEAT"
	note.text_key = "NOTE_LETTER"
	_touchable(root, note, "Note", 0.6)
	return root


func _note(root: Node2D) -> void:
	_touchable(root, Note.new(), "Note", 0.4)


func _touchable(root: Node2D, thing: Interactable, node_name: String, radius_m: float) -> void:
	BakeUtil.add(root, thing, node_name)
	var area := CollisionPolygon2D.new()
	area.polygon = Iso.ground_circle(radius_m)
	BakeUtil.add(thing, area, "Shape")


## Has a second picture for when there is something to see.
func _ripener(root: Node2D, prop_name: String, size: Vector2) -> void:
	var full := _sliced(BakeUtil.prop_texture(prop_name + "_full"), BakeUtil.vec(BakeUtil.get_props()[prop_name + "_full"].origin), 0.5, Vector2(0.5, 0.5) * size.x * PX_PER_AXIS_M, 0.0)
	full.visible = false
	BakeUtil.add(root, full, "Full")
	var ripener := Ripener.new()
	var info: Array = RIPENING[prop_name]
	ripener.wants = StringName(info[0])
	ripener.leaves = StringName(info[1])
	ripener.gives = StringName(info[2])
	ripener.count = info[3]
	ripener.hours = info[4]
	ripener.action_key = info[5]
	_touchable(root, ripener, "Ripener", 0.5)


func _trap(root: Node2D, info: Array, size: Vector2) -> void:
	var trap := Trap.new()
	trap.kind = StringName(info[0])
	trap.damage = info[1]
	trap.impact = info[2]
	trap.uses = info[3]
	BakeUtil.add(root, trap, "Trap")
	var area := CollisionPolygon2D.new()
	area.polygon = Iso.ground_box(size.max(Vector2.ONE * 0.4))
	BakeUtil.add(trap, area, "Shape")


func _memento(root: Node2D, info: Array, at_m: Vector2) -> void:
	var memento := Memento.new()
	memento.id = StringName(info[0])
	memento.name_key = info[1]
	memento.position = Iso.tile_to_screen(at_m / Iso.TILE_SIDE_M)
	_touchable(root, memento, "Memento", 0.4)


## Used from whichever side is free, so it sits in the middle.
func _rest_spot(root: Node2D, info: Array) -> void:
	var spot := RestSpot.new()
	spot.name_key = info[0]
	spot.quality = info[1]
	spot.bedding = info[2]
	spot.shelter = info[3]
	spot.seat = info[4]
	spot.faces = info[5]
	spot.lift_px = info[6]
	spot.feet_towards = Facing.SW if spot.seat.size.y > spot.seat.size.x else Facing.SE
	BakeUtil.add(root, spot, "Rest")
	var area := CollisionPolygon2D.new()
	area.polygon = Iso.ground_circle(0.5)
	BakeUtil.add(spot, area, "Shape")


## Cars turn their nose towards the end of their longer side, and that is where one begins.
func _salvage(root: Node2D, prop_name: String, size: Vector2) -> void:
	var salvage := Salvage.new()
	salvage.steps.assign(SALVAGE[prop_name])
	salvage.stripped_picture = BakeUtil.prop_texture(prop_name + "_stripped")
	salvage.stripped_origin = BakeUtil.vec(BakeUtil.get_props()[prop_name + "_stripped"].origin)
	if prop_name.begins_with("car") or prop_name.begins_with("van"):
		salvage.position = Iso.tile_to_screen((Vector2(0, size.y * 0.5 + 0.12) if prop_name.ends_with("_y") else Vector2(size.x * 0.5 + 0.12, 0)) / Iso.TILE_SIDE_M)
	_touchable(root, salvage, "Salvage", 0.6)


func _breakable(root: Node2D, info: Array, origin: Vector2, rubble := "debris_wood") -> void:
	var breakable := Breakable.new()
	breakable.toughness = info[0]
	for i in 3:
		if info[i + 1] > 0:
			breakable.yields[[&"firewood", &"wooden_plank", &"rag"][i]] = info[i + 1]
	BakeUtil.add(root, breakable, "Breakable")
	var debris := _sprite(BakeUtil.prop_texture(rubble), origin)
	debris.visible = false
	debris.z_index = RUBBLE_Z
	BakeUtil.add(root, debris, "Debris")


## The handle sits just in front of the furniture, never inside the wall behind it.
func _container(root: Node2D, type: String, faces_x: bool, size: Vector2) -> void:
	var container := LootContainer.new()
	container.type = load("res://data/containers/%s.tres" % type) as LootContainerType
	var front := Vector2(size.x * 0.5 + 0.12, 0) if faces_x else Vector2(0, size.y * 0.5 + 0.12)
	container.position = Iso.tile_to_screen(front / Iso.TILE_SIDE_M)
	BakeUtil.add(root, container, "Container")
	var area := CollisionPolygon2D.new()
	area.polygon = Iso.ground_circle(0.45)
	BakeUtil.add(container, area, "Shape")


## Used from the front, like furniture. The flame shines by itself, day and night.
func _fire(root: Node2D, fire: Array, depth: float) -> void:
	var heat := HomeStove.new() if fire[0] == "home_stove" else HeatSource.new()
	heat.gesture = &"kneel" if heat is HomeStove else &"push" if fire[0] == "fire_barrel" else &"take"
	heat.type = load("res://data/heat/%s.tres" % fire[0]) as HeatSourceType
	heat.position = Iso.tile_to_screen(Vector2(0, depth * 0.5 + 0.12) / Iso.TILE_SIDE_M)
	BakeUtil.add(root, heat, "Heat")
	var area := CollisionPolygon2D.new()
	area.polygon = Iso.ground_circle(0.45)
	BakeUtil.add(heat, area, "Shape")
	var foot: Vector3 = fire[2]
	var flame := AnimatedSprite2D.new()
	flame.sprite_frames = load(BakeUtil.ART + "fx/%s_frames.tres" % fire[1]) as SpriteFrames
	flame.position = (Iso.tile_to_screen(Vector2(foot.x, foot.y) / Iso.TILE_SIDE_M) - Vector2(0, foot.z * Iso.PX_PER_M_UP) - heat.position).round()
	flame.offset = Vector2(0, -flame.sprite_frames.get_frame_texture(&"default", 0).get_height() * 0.5)
	var material := CanvasItemMaterial.new()
	material.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	flame.material = material
	flame.visible = false
	BakeUtil.add(heat, flame, "Flame")
	var light := WorldLight.new()
	light.texture = load(BakeUtil.ART + "fx/light_pool.png") as Texture2D
	light.is_lit = false
	BakeUtil.add(heat, light, "Light")


## The lamp of the home. Its flame is two bright pixels.
## `height` of the flame in metres.
func _lamp(root: Node2D, height := 0.92, radius := 5.6, color := Color("ffd59a"), is_for_two := false, is_electric := false) -> void:
	var lamp := HomeLamp.new()
	lamp.texture = load(BakeUtil.ART + "fx/light_pool.png") as Texture2D
	lamp.color = color
	lamp.radius_m = radius
	lamp.strength = 0.72
	lamp.flicker = 0.05
	lamp.is_lit = false
	lamp.is_for_two = is_for_two
	lamp.is_electric = is_electric
	BakeUtil.add(root, lamp, "Lamp")
	var flame := Polygon2D.new()
	flame.polygon = PackedVector2Array([Vector2(-1, -2), Vector2(1, -2), Vector2(1, 2), Vector2(-1, 2)])
	flame.position = Vector2(0, -roundf(height * Iso.PX_PER_M_UP))
	flame.color = Color("ffe9b0")
	var material := CanvasItemMaterial.new()
	material.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	flame.material = material
	flame.visible = false
	BakeUtil.add(lamp, flame, "Flame")


## It hangs over the street, half a metre in front of its pole.
func _street_lamp(root: Node2D) -> void:
	const HEAD_M := Vector2(0.68, 0.68)
	const UP_M := 4.55
	const HALO_SCALE := 0.32
	var lamp := StreetLamp.new()
	lamp.texture = load(BakeUtil.ART + "fx/light_pool.png") as Texture2D
	lamp.position = Iso.tile_to_screen(HEAD_M / Iso.TILE_SIDE_M).round()
	lamp.color = Color("fff0c4")
	lamp.radius_m = 7.5
	lamp.strength = 1.0
	lamp.flicker = 0.06
	lamp.is_lit = false
	lamp.enabled = false
	BakeUtil.add(root, lamp, "Light")
	var glow := Polygon2D.new()
	glow.polygon = PackedVector2Array([Vector2(-4, -1), Vector2(4, -1), Vector2(3, 1), Vector2(-3, 1)])
	glow.position = Vector2(0, -roundf(UP_M * Iso.PX_PER_M_UP))
	glow.color = Color("f4f6da")
	var material := CanvasItemMaterial.new()
	material.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	glow.material = material
	glow.visible = false
	BakeUtil.add(lamp, glow, "Glow")
	var halo := Sprite2D.new()
	halo.texture = lamp.texture
	halo.scale = Vector2(HALO_SCALE, HALO_SCALE * 1.7)
	halo.modulate = Color(lamp.color, 0.35)
	var haze := CanvasItemMaterial.new()
	haze.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	haze.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	halo.material = haze
	BakeUtil.add(glow, halo, "Halo")


## Signs, canopies, balconies: no collision, sorted by the edge they hang on.
func _mounted(prop_name: String, info: Dictionary) -> Node2D:
	var root := MountedProp.new()
	root.name = prop_name.to_pascal_case()
	root.y_sort_enabled = true
	# Sort at the end nearest the viewer, or the wall tiles further along would cover it.
	var reach := 22.0 if prop_name.begins_with("canopy") else 9.0
	if info.wall == "n":
		reach += (int(info.get("tiles", 1)) - 1) * Iso.HALF_TILE.y
	var visual := _sprite(BakeUtil.prop_texture(prop_name), BakeUtil.vec(info.origin))
	visual.position.y = reach
	visual.offset.y -= reach
	root.base_offset = visual.offset
	BakeUtil.add(root, visual, "Visual")
	if MEMENTOS.has(prop_name):
		var middle := Vector2(0.5 * Iso.TILE_SIDE_M, 0.35)
		_memento(root, MEMENTOS[prop_name], middle if info.wall == "n" else Vector2(middle.y, middle.x))
		var memento := root.get_node(^"Memento") as Memento
		memento.label_height = 60.0
		memento.hangs = true
	return root


func _door(style: String, axis: String, props: Dictionary) -> Node2D:
	var root := Door.new()
	root.name = "Door"
	root.style = "steel" if style == "steel" else "wood"
	root.axis = axis
	root.boards = load(DIR + "door_boards_%s.tscn" % axis) as PackedScene
	root.braces = load(DIR + "door_braces_%s.tscn" % axis) as PackedScene
	root.plates = load(DIR + "door_plates_%s.tscn" % axis) as PackedScene
	root.steel = load(DIR + "door_steel_cover_%s.tscn" % axis) as PackedScene
	root.y_sort_enabled = true
	var north := axis == "n"
	var closed_name := "door_%s_%s_closed" % [style, axis]
	var open_name := "door_%s_%s_open" % [style, axis]
	var closed := _sliced(BakeUtil.prop_texture(closed_name), BakeUtil.vec(props[closed_name].origin),
			0.5 if north else -0.5, Vector2(0, 32) if north else Vector2(-32, 0), 0.0)
	BakeUtil.add(root, closed, "Closed")
	var open := _sliced(BakeUtil.prop_texture(open_name), BakeUtil.vec(props[open_name].origin),
			-0.5 if north else 0.5, Vector2(5.6, 26.4) if north else Vector2(-47.2, -26.4), 5.6 if north else 26.4)
	open.visible = false
	BakeUtil.add(root, open, "Open")
	# On its way it lies straight across the screen on one axis and points straight up on the other.
	var half_name := "door_%s_%s_half" % [style, axis]
	var half := _sliced(BakeUtil.prop_texture(half_name), BakeUtil.vec(props[half_name].origin), 0.0,
			Vector2(5.6, 34.0) if north else Vector2(-29.0, -24.0), 2.8 if north else 8.0)
	half.visible = false
	BakeUtil.add(root, half, "Half")
	var damaged_name := "door_%s_%s_damaged" % [style, axis]
	var damaged := _sliced(BakeUtil.prop_texture(damaged_name), BakeUtil.vec(props[damaged_name].origin),
			0.5 if north else -0.5, Vector2(0, 32) if north else Vector2(-32, 0), 0.0)
	damaged.visible = false
	BakeUtil.add(root, damaged, "Damaged")
	var broken_name := "door_%s_%s_broken" % [style, axis]
	var broken := _sprite(BakeUtil.prop_texture(broken_name), BakeUtil.vec(props[broken_name].origin))
	broken.visible = false
	broken.z_index = RUBBLE_Z
	BakeUtil.add(root, broken, "Broken")
	var health := HealthComponent.new()
	health.maximum = DOOR_HEALTH[style]
	BakeUtil.add(root, health, "Health")
	var from := Vector2.ZERO if north else Vector2(-32, 16)
	var to := Vector2(32, 16) if north else Vector2.ZERO
	var back := Vector2(3.2, -1.6) if north else Vector2(-3.2, -1.6)
	var leaf := StaticBody2D.new()
	leaf.collision_layer = CollisionLayers.DOOR | CollisionLayers.SIGHT
	leaf.collision_mask = 0
	BakeUtil.add(root, leaf, "Leaf")
	var shape := CollisionPolygon2D.new()
	var a := from.lerp(to, 0.13)
	var b := from.lerp(to, 0.87)
	shape.polygon = PackedVector2Array([a, b, b + back, a + back])
	BakeUtil.add(leaf, shape, "Shape")
	var interactable := DoorHandle.new()
	interactable.position = from.lerp(to, 0.5)
	BakeUtil.add(root, interactable, "Interactable")
	var area := CollisionPolygon2D.new()
	area.polygon = Iso.ground_circle(0.45)
	BakeUtil.add(interactable, area, "Shape")
	return root


func _sprite(texture: Texture2D, origin: Vector2) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.texture = texture
	sprite.centered = false
	sprite.offset = -origin
	return sprite


func _sliced(texture: Texture2D, origin: Vector2, slope: float, span: Vector2, base_y: float) -> DepthSlicedSprite2D:
	var sprite := DepthSlicedSprite2D.new()
	sprite.texture = texture
	sprite.origin = origin
	sprite.slope = slope
	sprite.span = span
	sprite.base_y = base_y
	return sprite
