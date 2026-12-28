class_name Blueprints
extends RefCounted
## Floor plans and the test district layout, as plain data. All units are tiles.
##
## Building plan:
##   rooms     rect, wall skin and floor material; interior walls appear between rooms
##   openings  "<axis> <x> <y>" -> "door" | "window", on the tile's far edge
##             (axis n = up-right side, w = up-left side)
##   front_n   facade along the lower-left side, front_w along the lower-right side
##   upper_*   facade pattern repeated on every storey above ground
##   furniture [prop, x, y, loot table, stock]; the last two are optional: what is found in
##             it if not the usual, and how much others have left of it (1 = untouched)

## Soviet-era panel block: stairwell in the middle, one flat on either side.
static func apartment_block() -> Dictionary:
	return {
		size = Vector2i(14, 6), storeys = 5, skin = "panel", holds_warmth_for = 150.0,
		rooms = [
			{rect = Rect2i(6, 0, 2, 6), skin = "stair", floor = "screed"},
			{rect = Rect2i(0, 3, 6, 3), skin = "flat", floor = "boards"},
			{rect = Rect2i(0, 0, 3, 3), skin = "store", floor = "lino"},
			{rect = Rect2i(3, 0, 3, 3), skin = "flat", floor = "boards"},
			{rect = Rect2i(8, 3, 6, 3), skin = "flat", floor = "boards"},
			{rect = Rect2i(8, 0, 3, 3), skin = "flat", floor = "boards"},
			{rect = Rect2i(11, 0, 3, 3), skin = "store", floor = "lino"},
		],
		rugs = [Rect2i(2, 4, 2, 1), Rect2i(10, 4, 2, 1)],
		openings = {
			"n 1 0": "window", "n 4 0": "window", "n 9 0": "window", "n 12 0": "window", "n 7 0": "window",
			"w 0 1": "window", "w 0 4": "window",
			"n 1 3": "door", "n 4 3": "door", "n 9 3": "door", "n 12 3": "door",
			"w 6 4": "door", "w 8 4": "door",
		},
		front_n = ["solid", "window", "solid", "window", "window", "solid", "door", "solid", "solid", "window", "window", "solid", "window", "solid"],
		front_w = ["solid", "window", "solid", "solid", "window", "solid"],
		upper_n = ["solid", "window", "solid", "balcony", "window", "solid", "window", "solid", "solid", "balcony", "window", "solid", "window", "solid"],
		upper_w = ["solid", "window", "solid", "solid", "balcony", "solid"],
		doors = [["steel", "n", 6, 6], ["wood", "w", 6, 4], ["wood", "w", 8, 4], ["wood", "n", 1, 3], ["wood", "n", 9, 3]],
		fixtures = [["canopy_n", 6, 6], ["sign_block", 14, 3]],
		furniture = [
			# West: a family that left in a hurry. The door stood open, so others have been here.
			["bed_y", 5.45, 1.05], ["cabinet_x", 3.75, 0.3, "sideboard", 0.8], ["fridge", 0.35, 0.35, "", 0.8], ["kitchen_cabinet_x", 1.4, 0.32, "", 0.8], ["wardrobe_y", 3.27, 1.75], ["table", 1.6, 1.75], ["stove", 2.55, 0.4],
			["cabinet_y", 0.3, 3.9, "sideboard", 0.8], ["table", 3.0, 5.35], ["bed_x", 1.1, 5.55],
			# East: a builder, about to move out.
			["bed_y", 8.5, 1.05], ["fridge", 13.55, 0.35], ["stove", 11.5, 0.4], ["kitchen_cabinet_x", 12.6, 0.32], ["wardrobe_x", 10.35, 0.3, "wardrobe_worker"], ["medical_cabinet_x", 11.5, 3.28],
			["cabinet_y", 13.7, 4.0, "sideboard"], ["bed_x", 12.8, 5.55], ["crates", 9.0, 5.4, "moving_box"],
		],
	}


## Corner grocery with a storeroom behind the sales floor.
static func corner_shop() -> Dictionary:
	return {
		size = Vector2i(7, 5), storeys = 1, skin = "shop", holds_warmth_for = 90.0,
		rooms = [
			{rect = Rect2i(0, 2, 7, 3), skin = "store", floor = "lino"},
			{rect = Rect2i(0, 0, 4, 2), skin = "stair", floor = "screed"},
			{rect = Rect2i(4, 0, 3, 2), skin = "stair", floor = "screed"},
		],
		openings = {"n 1 0": "window", "n 5 0": "door", "n 2 2": "door", "w 4 1": "door", "w 0 3": "window"},
		front_n = ["solid", "display", "display", "door", "display", "display", "solid"],
		front_w = ["solid", "window", "solid", "display", "solid"],
		doors = [["steel", "n", 3, 5], ["wood", "n", 2, 2], ["steel", "n", 5, 0]],
		fixtures = [["sign_shop", 1, 5], ["sign_bread", 7, 3]],
		furniture = [
			# The sales floor was plundered in the first days, the rooms behind it less so.
			["shelf_x", 0.9, 2.3, "", 0.6], ["shelf_x", 4.6, 2.3, "shop_drinks", 0.6], ["shelf_x", 5.7, 2.3, "shop_household", 0.7], ["shelf_y", 0.45, 3.6, "", 0.5], ["shelf_y", 2.0, 3.75, "shop_drinks", 0.5],
			["counter_y", 5.4, 4.02], ["crates", 0.6, 0.6, "shop_stock"], ["crates", 3.2, 0.7, "shop_stock"], ["shelf_x", 2.0, 0.3, "shop_household"], ["barrel", 6.6, 0.4], ["medical_cabinet_x", 4.42, 0.26, "medical_shop"], ["fireplace", 3.58, 2.33],
		],
	}


## Beds to either side, the chest opposite the door, the stove in the middle.
static func ger(look: String) -> Dictionary:
	if look == "a":
		return {look = look, door = "n", furniture = [["ger_stove", 0, 0], ["bed_y", -1.13, 0.1], ["bed_y", 1.13, 0.1], ["cabinet_x", 0, -1.42]]}
	return {look = look, door = "w", furniture = [["ger_stove", 0, 0], ["bed_x", -0.1, -1.08], ["bed_x", -0.1, 1.08], ["cabinet_y", -1.42, 0]]}


## Test district. Playable area is 40 x 40; the ground is painted well beyond it so
## the camera never sees an edge.
static func test_district() -> Dictionary:
	return {
		size = Vector2i(40, 40), margin = 20,
		## Later entries paint over earlier ones.
		ground = [
			["trampled", Rect2i(-20, 11, 80, 7)],
			["trampled", Rect2i(-20, 25, 80, 35)],
			["trampled", Rect2i(24, 2, 16, 8)],
			["pavers", Rect2i(-20, 17, 80, 8)],
			["pavers", Rect2i(21, 25, 8, 35)],
			["pavers", Rect2i(9, 10, 2, 7)],
			["pavers", Rect2i(26, 15, 10, 2)],
			["asphalt", Rect2i(-20, 19, 80, 4)],
			["asphalt", Rect2i(23, 23, 4, 37)],
			["asphalt", Rect2i(19, 8, 4, 11)],
		],
		## Snow is cleared (0) or patchy (chance) on these; everything else is covered.
		snow = [
			[0.62, Rect2i(-20, 11, 80, 6)], [0.66, Rect2i(-20, 25, 80, 35)], [0.62, Rect2i(24, 2, 16, 8)],
			[0.34, Rect2i(-20, 17, 80, 9)], [0.34, Rect2i(21, 25, 9, 35)],
			[0.10, Rect2i(9, 10, 3, 8)], [0.18, Rect2i(26, 15, 11, 3)],
			[0.13, Rect2i(-20, 19, 80, 5)], [0.13, Rect2i(23, 22, 5, 38)], [0.30, Rect2i(19, 8, 5, 12)],
			[0.12, Rect2i(9, 28, 3, 9)],
		],
		buildings = [["apartment_block", 3, 4], ["corner_shop", 27, 10], ["ger_a", 5.6, 32.4], ["ger_b", 14.6, 33.0], ["ger_a", 35.4, 30.0], ["ger_b", 33.8, 35.4]],
		## [axis, x, y, length]: n runs along +x, w runs along +y.
		fences = [
			["n", 1, 26, 4], ["n", 7, 26, 13], ["w", 1, 26, 12], ["n", 1, 38, 19], ["w", 11, 26, 12],
			["w", 20, 26, 4], ["w", 20, 32, 6],
			["w", 30, 26, 4], ["w", 30, 32, 6], ["n", 30, 26, 9], ["w", 39, 26, 12], ["n", 30, 38, 9],
			["n", 24, 1, 15], ["w", 39, 1, 9],
		],
		props = [
			# Courtyard
			["swing_set", 5.0, 13.6], ["bench", 8.0, 11.4], ["bench", 12.4, 11.4], ["dumpster", 16.4, 15.4], ["street_lamp", 11.6, 16.4],
			["tree_a", 3.0, 11.6], ["tree_b", 7.4, 15.6], ["tree_a", 13.8, 13.4], ["tree_b", 1.2, 15.8], ["pine_b", 15.8, 11.2],
			# Driveway and street
			["car_white_y", 19.9, 12.0], ["van_y", 22.0, 10.4], ["car_blue_x", 6.4, 19.7], ["car_wreck_x", 16.0, 21.9], ["van_x", 31.2, 22.0],
			["car_red_y", 24.0, 29.6], ["car_white_x", 35.6, 19.8], ["car_blue_y", 26.0, 36.2],
			["street_lamp", 3.0, 18.5], ["street_lamp", 24.6, 18.4], ["street_lamp", 37.4, 18.4], ["street_lamp", 22.4, 27.6], ["street_lamp", 27.6, 34.0],
			["utility_pole", 2.4, 24.6], ["utility_pole", 11.0, 24.6], ["utility_pole", 19.6, 24.6], ["utility_pole", 30.6, 24.6], ["utility_pole", 38.2, 24.6],
			# Around the shop
			["dumpster", 36.0, 11.6], ["crates", 34.8, 13.2, "shop_stock", 0.5], ["barrel", 34.9, 10.6], ["barrel", 35.5, 10.2], ["pine_a", 26.0, 4.0], ["pine_b", 29.4, 6.2],
			["pine_a", 33.6, 4.6], ["pine_b", 37.0, 6.6], ["tree_a", 24.8, 7.4], ["bench", 25.4, 16.4], ["tree_b", 38.4, 15.4],
			# Yard one
			["outhouse", 2.4, 36.4], ["woodpile", 9.3, 27.4], ["crates", 9.9, 36.6, "yard_box"], ["barrel", 2.0, 28.0], ["tree_b", 9.6, 32.0],
			# Yard two
			["woodpile", 13.0, 27.4], ["outhouse", 18.6, 36.4], ["car_wreck_x", 17.2, 28.2], ["barrel", 18.8, 33.4], ["barrel", 12.0, 37.0],
			# Yard three
			["outhouse", 37.8, 36.8], ["woodpile", 36.8, 33.2], ["crates", 31.2, 27.2, "yard_box"], ["utility_pole", 31.4, 37.2],
			# Somebody kept warm here
			["fire_barrel", 12.9, 17.4], ["fire_barrel", 28.4, 24.4], ["fire_barrel", 32.6, 32.6],
			# Road closures at the edge of the test area
			["road_block", 1.0, 20.0], ["road_block", 1.2, 22.0], ["road_block", 38.8, 20.2], ["road_block", 38.6, 21.9], ["road_block", 24.0, 38.8], ["road_block", 26.0, 38.6],
		],
		## Tyre tracks: [axis, x, y, length]
		tracks = [["x", -20, 19, 34], ["x", 8, 22, 13], ["x", 29, 22, 31], ["y", 23, 26, 34], ["y", 21, 9, 10]],
		decals = [
			["steps_y", 9, 11], ["steps_y", 9, 13], ["steps_x", 13, 12], ["blood_drag", 8, 10], ["blood", 7, 10], ["blood", 17, 20], ["blood_drag", 18, 20],
			["litter", 14, 15], ["litter", 29, 15], ["litter", 33, 16], ["litter", 10, 18], ["rubble", 36, 21], ["manhole", 12, 20], ["manhole", 24, 26], ["blood", 32, 13],
			["steps_x", 5, 27], ["steps_y", 6, 28], ["steps_y", 6, 25], ["steps_x", 31, 31], ["steps_x", 32, 31], ["blood", 33, 31],
		],
		player = Vector2(10.0, 12.6),
		# Needed zombie_amount -> places. Each level adds to the ones before it.
		zombies = {
			0.25: [Vector2(14.5, 20.6), Vector2(33.5, 7.8), Vector2(8.2, 34.6), Vector2(24.6, 33.0), Vector2(31.8, 32.6)],
			1.0: [Vector2(36.5, 21.0), Vector2(23.5, 4.5), Vector2(15.6, 30.5), Vector2(3.0, 22.5)],
			1.5: [Vector2(25.0, 28.0), Vector2(37.0, 14.5), Vector2(36.8, 36.8), Vector2(15.5, 37.2), Vector2(28.0, 21.5), Vector2(24.0, 11.0), Vector2(37.5, 2.5)],
		},
	}
