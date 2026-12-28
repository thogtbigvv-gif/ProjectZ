class_name Blueprints
extends RefCounted
## Floor plans and the test district layout, as plain data. All units are tiles.
##
## Building plan:
##   rooms     rect, wall skin and floor material; interior walls appear between rooms.
##             A later room cuts its piece out of the ones before it. Their order is part
##             of saved games (room temperatures): add new rooms at the end
##   openings  "<axis> <x> <y>" -> "door" | "window", on the tile's far edge
##             (axis n = up-right side, w = up-left side)
##   front_n   facade along the lower-left side, front_w along the lower-right side
##   upper_*   facade pattern repeated on every storey above ground
##   furniture [prop, x, y, loot table, stock]; the last two are optional: what is found in
##             it if not the usual, and how much others have left of it (1 = untouched).
##             For a "note" the 4th is the translation key of its text
##   doors     [style, axis, x, y, "locked" | "boarded", side it can be unbolted from];
##             the last two are optional, see Door
##
## Things that remember something - containers, doors, windows, fires, zombies - are known
## to saved games by what they are and where they stand. Do not move those.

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
			# Two bathrooms, and the caretaker's room behind the stairs.
			{rect = Rect2i(4, 5, 2, 1), skin = "store", floor = "lino"},
			{rect = Rect2i(10, 3, 2, 1), skin = "store", floor = "lino"},
			{rect = Rect2i(6, 0, 2, 2), skin = "stair", floor = "screed"},
		],
		rugs = [Rect2i(2, 4, 2, 1), Rect2i(10, 4, 2, 1)],
		openings = {
			"n 1 0": "window", "n 4 0": "window", "n 9 0": "window", "n 12 0": "window", "n 7 0": "window",
			"w 0 1": "window", "w 0 4": "window",
			"n 1 3": "door", "n 4 3": "door", "n 9 3": "door", "n 12 3": "door",
			"w 6 4": "door", "w 8 4": "door", "n 5 5": "door", "n 11 4": "door", "n 6 2": "door",
		},
		front_n = ["solid", "window", "solid", "window", "window", "solid", "door", "solid", "solid", "window", "window", "solid", "window", "solid"],
		front_w = ["solid", "window", "solid", "solid", "window", "solid"],
		upper_n = ["solid", "window", "solid", "balcony", "window", "solid", "window", "solid", "solid", "balcony", "window", "solid", "window", "solid"],
		upper_w = ["solid", "window", "solid", "solid", "balcony", "solid"],
		doors = [["steel", "n", 6, 6], ["wood", "w", 6, 4], ["wood", "w", 8, 4], ["wood", "n", 1, 3], ["wood", "n", 9, 3],
			["wood", "n", 5, 5], ["wood", "n", 11, 4], ["wood", "n", 6, 2, "boarded"]],
		fixtures = [["canopy_n", 6, 6], ["sign_block", 14, 3]],
		furniture = [
			# West: a family that left in a hurry. The door stood open, so others have been here.
			["bed_y", 5.45, 1.05], ["cabinet_x", 3.75, 0.3, "sideboard", 0.8], ["fridge", 0.35, 0.35, "", 0.8], ["kitchen_cabinet_x", 1.4, 0.32, "", 0.8], ["wardrobe_y", 3.27, 1.75], ["table", 1.6, 1.75], ["stove", 2.55, 0.4],
			["cabinet_y", 0.3, 3.9, "sideboard", 0.8], ["table", 3.0, 5.35], ["bed_x", 1.1, 5.55],
			["desk_x", 4.66, 0.27, "", 0.8], ["armchair_x", 2.62, 3.36], ["note", 2.2, 4.75, "NOTE_FAMILY"],
			["toilet_y", 4.3, 5.36], ["washer", 5.6, 3.25],
			# East: a builder, about to move out.
			["bed_y", 8.5, 1.05], ["fridge", 13.55, 0.35], ["stove", 11.5, 0.4], ["kitchen_cabinet_x", 12.6, 0.32], ["wardrobe_x", 10.35, 0.3, "wardrobe_worker"], ["medical_cabinet_x", 11.5, 3.28],
			["cabinet_y", 13.7, 4.0, "sideboard"], ["bed_x", 12.8, 5.55], ["crates", 9.0, 5.4, "moving_box"],
			["nightstand", 9.1, 0.24], ["armchair_x", 8.42, 3.36], ["toilet_y", 10.3, 3.5],
			# The stairs are blocked. What the caretaker saved for the winter is behind the planks.
			["stair_block", 7.5, 3.02], ["note", 6.4, 3.0, "NOTE_CARETAKER"],
			["woodpile", 6.75, 0.38], ["crates", 7.55, 1.12, "yard_box", 1.5],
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
		# Both ways into the stock are locked; from inside a hand is enough.
		doors = [["steel", "n", 3, 5], ["wood", "n", 2, 2, "locked", -1], ["steel", "n", 5, 0, "locked", 1]],
		fixtures = [["sign_shop", 1, 5], ["sign_bread", 7, 3]],
		furniture = [
			# The sales floor was plundered in the first days, the rooms behind it less so.
			["shelf_x", 0.9, 2.3, "", 0.6], ["shelf_x", 4.6, 2.3, "shop_drinks", 0.6], ["shelf_x", 5.7, 2.3, "shop_household", 0.7], ["shelf_y", 0.45, 3.6, "", 0.5], ["shelf_y", 2.0, 3.75, "shop_drinks", 0.5],
			["counter_y", 5.4, 4.02], ["crates", 0.6, 0.6, "shop_stock"], ["crates", 3.2, 0.7, "shop_stock"], ["shelf_x", 2.0, 0.3, "shop_household"], ["washstand", 6.6, 0.24], ["medical_cabinet_x", 4.42, 0.26, "medical_shop"], ["fireplace", 3.58, 2.33],
			["note", 4.75, 3.35, "NOTE_SHOP"], ["mattress", 5.86, 1.55],
		],
	}


## A row of two garages. One was a workshop until the last evening, the other is locked.
static func garages() -> Dictionary:
	return {
		size = Vector2i(8, 4), storeys = 1, skin = "garage", holds_warmth_for = 60.0,
		rooms = [
			{rect = Rect2i(0, 0, 4, 4), skin = "garage", floor = "screed"},
			{rect = Rect2i(4, 0, 4, 4), skin = "garage", floor = "screed"},
		],
		openings = {"w 0 1": "window", "n 6 0": "window"},
		front_n = ["gate", "gate", "door", "solid", "gate", "gate", "door", "solid"],
		front_w = ["solid", "solid", "solid", "solid"],
		doors = [["steel", "n", 2, 4], ["steel", "n", 6, 4, "locked", -1]],
		furniture = [
			["car_red_y", 0.76, 1.95], ["workbench", 2.75, 0.3], ["fire_barrel", 3.6, 1.35], ["mattress", 3.22, 2.45], ["note", 2.2, 1.6, "NOTE_GARAGE"],
			["shelf_x", 4.75, 0.3, "garage_shelf"], ["shelf_x", 5.85, 0.3, "garage_shelf"], ["woodpile", 7.05, 0.42], ["coal_bin", 7.4, 2.1], ["crates", 4.7, 1.9],
		],
	}


## Every ger has its stove in the middle, the beds to either side and the painted chest
## opposite the door. The rest tells who lived there. `look` is the letter in the names of
## its pictures and goes with the door: "a" opens down-left, "b" down-right.
static func gers() -> Dictionary:
	return {
		# Left in good order: they meant to come back.
		ger_a = {look = "a", door = "n", furniture = [["ger_stove", 0, 0], ["bed_y", -1.13, 0.1], ["bed_y", 1.13, 0.1], ["cabinet_x", 0, -1.42],
			["ger_shelf_x", -0.86, -1.1], ["nightstand", 0.86, -1.1], ["note", 0.45, 0.95, "NOTE_GER"]]},
		# A driver's home, half packed.
		ger_b = {look = "b", door = "w", furniture = [["ger_stove", 0, 0], ["bed_x", -0.1, -1.08], ["bed_x", -0.1, 1.08], ["cabinet_y", -1.42, 0],
			["ger_shelf_y", -1.1, -0.86, "", 0.6], ["crates", 1.02, -0.72, "moving_box"]]},
		# Ransacked. Somebody slept on the floor since.
		ger_c = {look = "a", door = "n", furniture = [["ger_stove", 0, 0], ["bed_y", -1.13, 0.1], ["cabinet_x", 0, -1.42, "", 0.4],
			["ger_shelf_x", 0.86, -1.1, "", 0.3], ["mattress", 0.95, 0.55]]},
		# Nailed up from the outside. They had everything they needed for the winter but time.
		ger_d = {look = "b", door = "w", lock = "boarded", furniture = [["ger_stove", 0, 0], ["woodpile", 0.1, -1.12], ["bed_x", -0.1, 1.08], ["cabinet_y", -1.42, 0, "", 1.4],
			["ger_shelf_y", -1.1, -0.86, "", 1.4], ["ger_shelf_y", -1.1, 0.86, "", 1.4], ["note", 0.85, 0.15, "NOTE_NAILED"]]},
	}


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
			# Where nobody shovels, the wind piles it up.
			["drift", Rect2i(-3, -6, 21, 9)], ["drift", Rect2i(-1, 3, 3, 7)], ["drift", Rect2i(23, 1, 6, 5)], ["drift", Rect2i(28, -3, 13, 5)],
			["drift", Rect2i(1, 34, 3, 4)], ["drift", Rect2i(12, 35, 7, 3)], ["drift", Rect2i(36, 34, 3, 4)], ["drift", Rect2i(1, 27, 2, 3)],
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
			[0.12, Rect2i(9, 28, 3, 9)], [0.25, Rect2i(29, 6, 9, 3)],
		],
		## [scene, x, y, name in saved games if it is not that of the scene]
		buildings = [["apartment_block", 3, 4], ["corner_shop", 27, 10], ["ger_a", 5.6, 32.4], ["ger_b", 14.6, 33.0], ["ger_c", 35.4, 30.0, "ger_a"], ["ger_d", 33.8, 35.4, "ger_b"],
			["garages", 29, 2]],
		## [axis, x, y, length, tile]: n runs along +x, w runs along +y. Later ones replace
		## earlier ones, which is how a gap gets into a fence.
		fences = [
			["n", 1, 26, 4], ["n", 7, 26, 13], ["w", 1, 26, 12], ["n", 1, 38, 19], ["w", 11, 26, 12],
			["w", 20, 26, 4], ["w", 20, 32, 6],
			["w", 30, 26, 4, "fence_metal"], ["w", 30, 32, 6, "fence_metal"], ["n", 30, 26, 9, "fence_low"], ["w", 39, 26, 12, "fence_metal"], ["n", 30, 38, 9, "fence_metal"],
			["n", 24, 1, 15], ["w", 39, 1, 9],
			# Shortcuts, if one knows them.
			["w", 11, 32, 1, "fence_gap"], ["n", 15, 26, 1, "fence_gap"], ["w", 30, 35, 1, "fence_gap"],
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
			["dumpster", 36.0, 11.6], ["crates", 34.8, 13.2, "shop_stock", 0.5], ["barrel", 34.9, 10.6], ["barrel", 35.5, 10.2], ["pine_a", 26.0, 4.0], ["pine_b", 28.0, 6.6],
			["pine_a", 38.2, 4.2], ["pine_b", 38.0, 6.8], ["tree_a", 24.8, 7.4], ["bench", 25.4, 16.4], ["tree_b", 38.4, 15.4],
			# Yard one
			["outhouse", 2.4, 36.4], ["woodpile", 9.3, 27.4], ["crates", 9.9, 36.6, "yard_box"], ["barrel", 2.0, 28.0], ["tree_b", 9.6, 32.0],
			# Yard two
			["woodpile", 13.0, 27.4], ["outhouse", 18.6, 36.4], ["car_wreck_x", 17.2, 28.2], ["barrel", 18.8, 33.4], ["barrel", 12.0, 37.0],
			# Yard three
			["outhouse", 37.8, 36.8], ["woodpile", 36.8, 33.2], ["crates", 31.2, 27.2, "yard_box"], ["utility_pole", 31.4, 37.2],
			# Somebody kept warm here
			["fire_barrel", 12.9, 17.4], ["fire_barrel", 28.4, 24.4], ["fire_barrel", 32.6, 32.6],
			# The bus stop: a roof, a seat and no wind. The kiosk across the crossing.
			["bus_stop", 16.2, 17.62], ["bus_stop_roof", 16.2, 18.15], ["trash_bin", 18.0, 18.3], ["note", 15.6, 17.75, "NOTE_BUS"], ["kiosk", 30.4, 17.7], ["trash_bin", 31.7, 18.2],
			# What the yards are for
			["shed", 9.85, 34.5], ["doghouse", 3.4, 28.6], ["water_cart", 7.6, 29.0],
			["shed", 12.05, 30.0], ["coal_bin", 18.9, 29.7], ["trash_heap", 13.4, 36.2],
			["shed", 38.1, 27.8], ["water_cart", 31.7, 28.6], ["doghouse", 38.2, 31.4],
			# Behind the garages and the block
			["trash_heap", 27.9, 2.9], ["barrel", 37.6, 5.3], ["trash_heap", 18.0, 9.0], ["bench", 5.6, 11.4],
			# Road closures at the edge of the test area
			["road_block", 1.0, 20.0], ["road_block", 1.2, 22.0], ["road_block", 38.8, 20.2], ["road_block", 38.6, 21.9], ["road_block", 24.0, 38.8], ["road_block", 26.0, 38.6],
		],
		## Tyre tracks: [axis, x, y, length]
		tracks = [["x", -20, 19, 34], ["x", 8, 22, 13], ["x", 29, 22, 31], ["y", 23, 26, 34], ["y", 21, 9, 10]],
		decals = [
			["steps_y", 9, 11], ["steps_y", 9, 13], ["steps_x", 13, 12], ["blood_drag", 8, 10], ["blood", 7, 10], ["blood", 17, 20], ["blood_drag", 18, 20],
			["litter", 14, 15], ["litter", 29, 15], ["litter", 33, 16], ["litter", 10, 18], ["rubble", 36, 21], ["manhole", 12, 20], ["manhole", 24, 26], ["blood", 32, 13],
			["steps_x", 5, 27], ["steps_y", 6, 28], ["steps_y", 6, 25], ["steps_x", 31, 31], ["steps_x", 32, 31], ["blood", 33, 31],
			["blood", 16, 18], ["blood_drag", 17, 18], ["litter", 15, 18], ["litter", 30, 18], ["litter", 31, 19], ["blood", 37, 31], ["blood_drag", 36, 32], ["steps_y", 32, 7], ["steps_y", 32, 8], ["steps_y", 29, 7],
			["rubble", 34, 7], ["litter", 27, 4], ["steps_x", 11, 32], ["steps_x", 10, 32], ["steps_y", 15, 25], ["steps_y", 15, 26], ["steps_y", 15, 27],
		],
		player = Vector2(10.0, 12.6),
		# Needed zombie_amount -> places. Each level adds to the ones before it.
		zombies = {
			0.25: [Vector2(14.5, 20.6), Vector2(33.5, 7.8), Vector2(8.2, 34.6), Vector2(24.6, 33.0), Vector2(31.8, 32.6)],
			# The last of these is behind a nailed door.
			1.0: [Vector2(36.5, 21.0), Vector2(23.5, 4.5), Vector2(15.6, 30.5), Vector2(3.0, 22.5), Vector2(34.45, 35.75)],
			1.5: [Vector2(25.0, 28.0), Vector2(37.0, 14.5), Vector2(36.8, 36.8), Vector2(15.5, 37.2), Vector2(28.0, 21.5), Vector2(24.0, 11.0), Vector2(37.5, 2.5)],
		},
	}
