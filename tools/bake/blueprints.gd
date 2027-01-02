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
##   places    [name, kind, areas]: which containers share a fate, see LootPlace. The kind is
##             the name of a file in data/places/, no areas mean all the rest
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
		# The panels around the stairs and behind the balconies were cast in another year.
		upper_skins = {"n 6": "grey", "n 7": "grey", "n 3": "green", "n 9": "green", "w 4": "green", "n 0": "grey", "n 13": "grey"},
		upper_broken = ["n 10 2", "n 1 3", "n 10 3", "n 12 3", "w 1 3", "n 4 4"],
		# Somebody left by the balcony of the third floor, and somebody on the fifth wanted to be found.
		fixtures = [["canopy_n", 6, 6], ["sign_block", 14, 3], ["sheet_rope_n", 3, 6, 2], ["window_sign_n", 12, 6, 4]],
		places = [["west", "house", [Rect2i(0, 0, 6, 6)]], ["east", "house", [Rect2i(8, 0, 6, 6)]], ["caretaker", "cache", [Rect2i(6, 0, 2, 2)]], ["entrance", "flat_poor", [Rect2i(6, 2, 2, 4)]]],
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
			["mailboxes_y", 6.13, 3.45, "mailboxes"],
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
		places = [["sales", "shop", [Rect2i(0, 2, 7, 3)]], ["back", "cache", [Rect2i(0, 0, 7, 2)]]],
		furniture = [
			# The sales floor was plundered in the first days, the rooms behind it less so.
			["shelf_x", 0.9, 2.3, "", 0.6], ["shelf_x", 4.6, 2.3, "shop_drinks", 0.6], ["shelf_x", 5.7, 2.3, "shop_household", 0.7], ["shelf_y", 0.45, 3.6, "", 0.5], ["shelf_y", 2.0, 3.75, "shop_drinks", 0.5],
			["counter_y", 5.4, 4.02], ["crates", 0.6, 0.6, "shop_stock"], ["crates", 3.2, 0.7, "shop_stock"], ["shelf_x", 2.0, 0.3, "shop_household"], ["washstand", 6.6, 0.24, "", 0.6], ["medical_cabinet_x", 4.42, 0.26, "medical_shop", 0.6], ["fireplace", 3.58, 2.33],
			["note", 4.75, 3.35, "NOTE_SHOP"], ["mattress", 5.86, 1.55], ["book_pile", 6.4, 4.5, "books_builder"],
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
		places = [["workshop", "workshop", [Rect2i(0, 0, 4, 4)]], ["store", "cache", [Rect2i(4, 0, 4, 4)]]],
		furniture = [
			["car_red_y", 0.76, 1.95], ["workbench", 2.75, 0.3], ["fire_barrel", 3.6, 1.35], ["mattress", 3.22, 2.45], ["note", 2.2, 1.6, "NOTE_GARAGE"], ["book_pile", 3.55, 0.3, "books_carpentry"],
			["shelf_x", 4.75, 0.3, "garage_shelf"], ["shelf_x", 5.85, 0.3, "garage_shelf"], ["woodpile", 7.05, 0.42], ["coal_bin", 7.4, 2.1], ["crates", 4.7, 1.9],
		],
	}


## The settlement's clinic: a waiting room, and behind a locked door what everybody would want.
static func clinic() -> Dictionary:
	return {
		size = Vector2i(4, 3), storeys = 1, skin = "home", holds_warmth_for = 90.0,
		rooms = [
			{rect = Rect2i(0, 0, 2, 3), skin = "store", floor = "lino"},
			{rect = Rect2i(2, 0, 2, 3), skin = "store", floor = "lino"},
		],
		openings = {"n 0 0": "window", "w 2 1": "door"},
		front_n = ["window", "door", "solid", "window"],
		front_w = ["solid", "solid", "solid"],
		doors = [["wood", "n", 1, 3], ["wood", "w", 2, 1, "locked", 1]],
		fixtures = [["sign_clinic", 0, 3]],
		places = [["clinic", "clinic", []]],
		furniture = [
			["desk_x", 0.6, 0.27, "clinic_desk"], ["washstand", 1.62, 0.24, "", 0.6], ["chair_y", 0.24, 1.4], ["chair_y", 0.24, 1.9], ["chair_y", 0.24, 2.4],
			["medical_cabinet_x", 2.42, 0.26, "clinic_cabinet"], ["medical_cabinet_x", 3.2, 0.26, "clinic_cabinet"], ["crates", 3.55, 1.5, "clinic_stock"], ["bed_x", 3.2, 2.62], ["book_pile", 1.78, 2.25, "books_first_aid"],
		],
	}


## At the end of the driveway: what the shop and the builders ordered before winter.
static func warehouse() -> Dictionary:
	return {
		size = Vector2i(5, 4), storeys = 1, skin = "garage", holds_warmth_for = 60.0,
		rooms = [{rect = Rect2i(0, 0, 5, 4), skin = "garage", floor = "screed"}],
		openings = {"w 0 2": "window"},
		front_n = ["gate", "gate", "door", "solid", "solid"],
		front_w = ["solid", "window", "solid", "solid"],
		doors = [["steel", "n", 2, 4, "locked", -1]],
		fixtures = [["sign_warehouse", 0, 4]],
		places = [["hall", "warehouse", []]],
		furniture = [
			["shelf_x", 0.75, 0.3, "warehouse_shelf"], ["shelf_x", 1.85, 0.3, "warehouse_shelf"], ["shelf_x", 2.95, 0.3, "warehouse_goods"], ["crates", 4.4, 0.45, "warehouse_goods"],
			["crates", 4.45, 1.75, "warehouse_materials"], ["crates", 4.45, 2.55, "warehouse_materials"], ["woodpile", 0.85, 1.9, "warehouse_timber"], ["barrel", 4.65, 3.6], ["barrel", 0.3, 3.0], ["book_pile", 3.65, 3.6, "books_smith"],
		],
	}


## Where the story begins: the house of two siblings and their parents, at the eastern edge of
## the settlement. One big room around the stove, a kitchen, the children's room, a cold
## vestibule against the wind and a storeroom.
##   hangings  [prop, x, y] on the far walls
##   spots     [what for, x, y, facing, height of the seat in pixels], see ActivitySpot
##   upgrades  [upgrade, from which level on, prop, x, y], see UpgradePart
##   better_*  what becomes of the roof, the outer walls and the floors, see UpgradeRoof and UpgradeTiles
static func family_house() -> Dictionary:
	return {
		size = Vector2i(8, 6), storeys = 1, skin = "home", holds_warmth_for = 150.0, is_home = true,
		roof = "house_roof", roof_height_px = 46, smoke_from = "home_stove", chimney = Vector2(-12, -34),
		rooms = [
			{rect = Rect2i(0, 3, 6, 3), skin = "cosy", floor = "boards"},
			{rect = Rect2i(3, 0, 3, 3), skin = "cosy", floor = "lino"},
			{rect = Rect2i(0, 0, 3, 3), skin = "cosy", floor = "boards"},
			{rect = Rect2i(6, 3, 2, 3), skin = "store", floor = "screed"},
			{rect = Rect2i(6, 0, 2, 3), skin = "store", floor = "screed"},
		],
		rugs = [Rect2i(1, 4, 2, 1), Rect2i(3, 4, 2, 1)],
		openings = {
			"n 1 0": "window", "n 4 0": "window", "w 0 4": "window",
			"n 1 3": "door", "n 4 3": "door", "w 6 4": "door", "w 6 1": "door",
		},
		front_n = ["solid", "window", "solid", "solid", "window", "solid", "window", "solid"],
		front_w = ["solid", "solid", "solid", "solid", "door", "solid"],
		doors = [["wood", "w", 8, 4], ["wood", "w", 6, 4], ["wood", "n", 1, 3], ["wood", "w", 6, 1]],
		hangings = [["family_photos_w", 0, 3], ["drawings_n_1", 0, 0], ["drawings_n_2", 0, 0], ["drawings_n_3", 0, 0]],
		furniture = [
			["home_stove", 3.05, 3.31], ["wood_box", 2.1, 3.26], ["cabinet_y", 0.28, 3.62, "home_chest"], ["armchair_y", 0.4, 4.6], ["bed_x", 1.05, 5.58],
			["table", 3.3, 5.1], ["chair_x", 3.3, 4.64], ["chair_y", 2.74, 5.12], ["letter", 3.42, 5.02, "NOTE_MOTHER"], ["oil_lamp", 3.14, 5.16], ["radio_table_x", 5.5, 3.24], ["telephone", 5.7, 5.68],
			["kitchen_cabinet_x", 4.5, 0.32, "home_kitchen"], ["washstand", 3.4, 0.24], ["fridge", 5.62, 0.35, "home_fridge"],
			["child_bed", 0.74, 0.38], ["bed_y", 0.42, 2.22], ["bookshelf_y", 0.2, 1.1], ["desk_x", 2.25, 0.27, "home_desk"], ["play_corner", 2.05, 1.72],
			["coat_rack", 6.4, 3.32], ["toolbox", 7.5, 3.26], ["shoe_rack", 6.98, 3.2], ["foot_mat", 7.42, 4.5], ["prep_table", 3.5, 2.62], ["water_cans", 5.58, 2.7],
			["pantry_shelf", 6.5, 0.24, "home_pantry"], ["workbench", 7.38, 0.3, "home_tools"], ["crates", 7.5, 2.45, "home_materials"],
		],
		upgrades = [
			["insulation", 1, "wall_felt_w", 0, 5], ["insulation", 1, "wall_felt_w", 0, 2], ["insulation", 1, "wall_felt_n", 5, 0], ["insulation", 1, "wall_felt_n", 2, 0],
			["bench", 1, "tool_wall_n", 7, 0], ["rack", 1, "drying_rack", 7.4, 5.55], ["jars", 1, "onion_jars", 5.0, 5.68],
			["chest", 1, "big_chest", 6.75, 2.6], ["stove", 1, "stove_box", 3.68, 3.22],
			["beds", 1, "bed_cover_x", 1.06, 5.59], ["beds", 1, "bed_cover_y", 0.43, 2.23], ["beds", 1, "child_bed_cover", 0.75, 0.39],
			["stove", 2, "stove_wall", 3.05, 3.07], ["beds", 2, "bed_canopy", 0.74, 0.36],
			# What the great cold does to it, see SnowCover.
			["frost", 1, "frost_n", 1, 0, 2], ["frost", 1, "frost_n", 4, 0, 2], ["frost", 1, "frost_w", 0, 4, 2], ["frost", 2, "frost_thick_n", 1, 0], ["frost", 2, "frost_thick_n", 4, 0], ["frost", 2, "frost_thick_w", 0, 4],
			["hoar", 1, "hoar_n", 6, 0], ["hoar", 1, "hoar_n", 7, 0],
			["cosy", 1, "curtain_n", 1, 0], ["cosy", 1, "curtain_n", 4, 0], ["cosy", 1, "curtain_w", 0, 4], ["cosy", 1, "table_cloth", 3.3, 5.11],
			["cosy", 2, "garland_w", 0, 0], ["cosy", 2, "garland_w", 0, 1], ["cosy", 2, "garland_n", 0, 0], ["cosy", 2, "bowl_shelf_n", 3, 0],
			["stove", 1, "fire_tools", 2.5, 3.5], ["stove", 2, "pan_rack", 3.02, 3.12], ["stove", 3, "stove_tiles", 3.06, 3.33],
			["stove", 4, "boiler", 3.72, 3.26], ["stove", 4, "radiator_n", 1, 0], ["stove", 4, "radiator_n", 4, 0], ["stove", 4, "radiator_w", 0, 4],
			["bench", 2, "master_bench", 7.39, 0.32], ["bench", 2, "weapon_rack", 6.17, 5.36], ["chest", 2, "wood_rack_y", 3.3, 1.45], ["power", 1, "battery_bank", 7.72, 1.3], ["beds", 3, "bed_fine_x", 1.06, 5.60], ["beds", 3, "bed_fine_y", 0.43, 2.24], ["beds", 3, "child_bed_fine", 0.75, 0.40],
			["inner", 1, "felt_drape_x", 4.5, 3.0, 2], ["inner", 1, "felt_drape_y", 6.0, 4.5, 2], ["inner", 2, "quilt_drape_x", 4.5, 3.0], ["inner", 2, "quilt_drape_y", 6.0, 4.5], ["inner", 2, "quilt_drape_x", 1.5, 3.0], ["inner", 2, "quilt_drape_y", 6.0, 1.5],
			["water", 1, "water_barrel", 5.66, 2.3, 2], ["water", 2, "water_tank", 5.66, 2.3], ["larder", 1, "kitchen_rail", 3.5, 2.63], ["larder", 2, "jar_rack", 6.14, 2.14], ["larder", 3, "cook_block", 3.5, 2.64],
			["medicine", 1, "medicine_chest", 0.76, 3.14], ["medicine", 2, "care_stand", 1.54, 0.27], ["bench", 3, "parts_cabinet", 6.14, 0.74],
			["cosy", 3, "khuur_stand", 2.3, 5.72], ["cosy", 3, "flower_stand", 3.9, 5.74],
			["power", 1, "floor_lamp", 5.72, 5.14], ["power", 2, "bulbs_w", 0, 3], ["power", 2, "bulbs_w", 0, 5], ["power", 2, "bulbs_n", 2, 0], ["power", 2, "bulbs_n", 5, 0],
		],
		better_roof = [["shell", 1, "house_roof_mended"], ["shell", 3, "house_roof_fine"]],
		## The same, for what lies on top of it.
		on_roof = [["power", 2, "roof_panels"], ["power", 3, "roof_panels_more"], ["winter", 2, "roof_snow", 5.0]],
		better_walls = [["shell", 2, "clad"], ["shell", 3, "ornate"]],
		## [upgrade, from which level on, skin of the rooms now, and then]
		better_rooms = [["insulation", 3, "cosy", "fine"]],
		## [upgrade, from which level on, material, where]
		better_floors = [["insulation", 2, "shirdeg", Rect2i(1, 1, 2, 2)], ["insulation", 2, "shirdeg", Rect2i(0, 4, 1, 1)], ["insulation", 2, "shirdeg", Rect2i(2, 5, 3, 1)],
			["insulation", 3, "parquet", Rect2i(0, 3, 6, 1)], ["insulation", 3, "parquet", Rect2i(5, 4, 1, 2)], ["insulation", 3, "parquet", Rect2i(0, 5, 2, 1)],
			["insulation", 3, "parquet", Rect2i(0, 0, 3, 1)], ["insulation", 3, "parquet", Rect2i(0, 1, 1, 2)],
			["cosy", 3, "ulzii", Rect2i(1, 4, 4, 1)]],
		spots = [
			["bed", 0.74, 0.62, "se", 16.0], ["chair", 3.3, 4.68, "sw", 0.0], ["chair_brother", 2.78, 5.12, "se", 0.0], ["armchair", 0.46, 4.6, "se", 0.0],
			["shelf", 0.95, 1.15, "se"], ["toys", 1.75, 1.95, "e"], ["rug", 1.9, 4.45, "s"], ["rug", 4.0, 4.4, "sw"], ["stove", 3.55, 3.95, "nw"], ["stove", 2.55, 3.95, "n"],
			["window", 1.5, 0.5, "ne"], ["window", 4.5, 5.72, "sw"], ["photos", 0.8, 3.95, "nw"], ["door", 5.5, 4.45, "se"], ["hide", 2.75, 0.62, "sw"], ["hide", 0.98, 2.72, "se"],
			["kitchen", 4.5, 0.85, "ne"], ["sweep", 1.7, 4.9, "sw"], ["sweep", 4.8, 4.6, "se"], ["sweep", 4.5, 1.8, "s"], ["coats", 6.6, 3.8, "n"],
		],
	}


## Every ger has its stove in the middle, the beds to either side and the painted chest
## opposite the door. The rest tells who lived there. `look` is the letter in the names of
## its pictures and goes with the door: "a" opens down-left, "b" down-right.
static func gers() -> Dictionary:
	return {
		# Left in good order: they meant to come back.
		ger_a = {look = "a", door = "n", places = [["ger", "house", []]], furniture = [["ger_stove", 0, 0], ["bed_y", -1.13, 0.1], ["bed_y", 1.13, 0.1], ["cabinet_x", 0, -1.42, "herders_chest"],
			["ger_shelf_x", -0.86, -1.1], ["nightstand", 0.86, -1.1], ["note", 0.45, 0.95, "NOTE_GER"]]},
		# A driver's home, half packed.
		ger_b = {look = "b", door = "w", places = [["ger", "house", []]], furniture = [["ger_stove", 0, 0], ["bed_x", -0.1, -1.08], ["bed_x", -0.1, 1.08], ["cabinet_y", -1.42, 0],
			["ger_shelf_y", -1.1, -0.86, "", 0.6], ["crates", 1.02, -0.72, "moving_box"]]},
		# Ransacked. Somebody slept on the floor since.
		ger_c = {look = "a", door = "n", places = [["ger", "house", []]], furniture = [["ger_stove", 0, 0], ["bed_y", -1.13, 0.1], ["cabinet_x", 0, -1.42, "", 0.4],
			["ger_shelf_x", 0.86, -1.1, "", 0.3], ["mattress", 0.95, 0.55], ["book_pile", -0.86, -1.08, "books_stoves"]]},
		# Nailed up from the outside. They had everything they needed for the winter but time.
		ger_d = {look = "b", door = "w", lock = "boarded", places = [["ger", "cache", []]], furniture = [["ger_stove", 0, 0], ["woodpile", 0.1, -1.12], ["bed_x", -0.1, 1.08], ["cabinet_y", -1.42, 0, "", 1.4],
			["ger_shelf_y", -1.1, -0.86, "", 1.4], ["ger_shelf_y", -1.1, 0.86, "", 1.4], ["note", 0.85, 0.15, "NOTE_NAILED"]]},
		# Somebody is at home, and does not open.
		ger_e = {look = "a", door = "n", lock = "sealed", furniture = []},
	}


## Test district. Playable area is 56 x 40; the ground is painted well beyond it so
## the camera never sees an edge.
static func test_district() -> Dictionary:
	return {
		size = Vector2i(56, 40), margin = 20,
		## Later entries paint over earlier ones.
		ground = [
			["trampled", Rect2i(-20, 11, 96, 7)],
			["trampled", Rect2i(-20, 25, 96, 35)],
			["trampled", Rect2i(24, 2, 16, 8)],
			# Where nobody shovels, the wind piles it up.
			["drift", Rect2i(-3, -6, 21, 9)], ["drift", Rect2i(-1, 3, 3, 7)], ["drift", Rect2i(23, 1, 6, 5)], ["drift", Rect2i(28, -3, 13, 5)],
			["drift", Rect2i(43, 26, 7, 1)], ["drift", Rect2i(42, 33, 2, 5)], ["drift", Rect2i(44, 2, 6, 4)], ["drift", Rect2i(52, 1, 6, 6)], ["trampled", Rect2i(46, 14, 6, 3)], ["trampled", Rect2i(51, 26, 3, 9)],
			["drift", Rect2i(1, 34, 3, 4)], ["drift", Rect2i(12, 35, 7, 3)], ["drift", Rect2i(36, 34, 3, 4)], ["drift", Rect2i(1, 27, 2, 3)],
			["pavers", Rect2i(-20, 17, 96, 8)],
			["pavers", Rect2i(21, 25, 8, 35)],
			["pavers", Rect2i(9, 10, 2, 7)],
			["pavers", Rect2i(26, 15, 10, 2)],
			["asphalt", Rect2i(-20, 19, 96, 4)],
			["asphalt", Rect2i(23, 23, 4, 37)],
			["asphalt", Rect2i(19, 8, 4, 11)],
		],
		## Snow is cleared (0) or patchy (chance) on these; everything else is covered.
		snow = [
			[0.62, Rect2i(-20, 11, 96, 6)], [0.66, Rect2i(-20, 25, 96, 35)], [0.62, Rect2i(24, 2, 16, 8)],
			[0.34, Rect2i(-20, 17, 96, 9)], [0.34, Rect2i(21, 25, 9, 35)],
			[0.10, Rect2i(9, 10, 3, 8)], [0.18, Rect2i(26, 15, 11, 3)],
			[0.13, Rect2i(-20, 19, 96, 5)], [0.13, Rect2i(23, 22, 5, 38)], [0.30, Rect2i(19, 8, 5, 12)],
			[0.45, Rect2i(51, 26, 3, 9)], [0.12, Rect2i(9, 28, 3, 9)], [0.25, Rect2i(29, 6, 9, 3)],
		],
		## [scene, x, y, name in saved games if it is not that of the scene]
		buildings = [["apartment_block", 3, 4], ["corner_shop", 27, 10], ["ger_a", 5.6, 32.4], ["ger_b", 14.6, 33.0], ["ger_c", 35.4, 30.0, "ger_a"], ["ger_d", 33.8, 35.4, "ger_b"],
			["garages", 29, 2], ["family_house", 43, 27], ["ger_e", 49.4, 12.2], ["clinic", 38.9, 13.5], ["warehouse", 18, 1]],
		## Like those of a building, for all that stands outdoors. In their own yard the family knows what there is.
		places = [["yard", "own", [Rect2i(42, 26, 12, 12)]], ["street", "street", []]],
		## [axis, x, y, length, tile]: n runs along +x, w runs along +y. Later ones replace
		## earlier ones, which is how a gap gets into a fence.
		fences = [
			["n", 1, 26, 4], ["n", 7, 26, 13], ["w", 1, 26, 12], ["n", 1, 38, 19], ["w", 11, 26, 12],
			["w", 20, 26, 4], ["w", 20, 32, 6],
			["w", 30, 26, 4, "fence_metal"], ["w", 30, 32, 6, "fence_metal"], ["n", 30, 26, 9, "fence_low"], ["w", 39, 26, 12, "fence_metal"], ["n", 30, 38, 9, "fence_metal"],
			["n", 24, 1, 15], ["w", 39, 1, 9],
			# The family's yard, and the neighbours' across the street. The gates are below.
			["n", 42, 26, 10], ["n", 53, 26, 1], ["w", 42, 26, 9], ["w", 42, 36, 2], ["w", 54, 26, 12], ["n", 42, 38, 12],
			["n", 43, 16, 5], ["n", 49, 16, 6], ["w", 43, 9, 7], ["w", 55, 9, 7], ["n", 43, 9, 12],
			# Shortcuts, if one knows them.
			["w", 11, 32, 1, "fence_gap"], ["n", 15, 26, 1, "fence_gap"], ["w", 30, 35, 1, "fence_gap"],
		],
		## [axis, x, y, "broken"]: gates in the fences. The last is optional.
		gates = [["n", 52, 26], ["w", 42, 35, "broken"]],
		## Which of them belong to the family, and what becomes of those: [upgrade, from which level on, wall].
		own_fences = [["n", 42, 26, 10], ["n", 53, 26, 1], ["w", 42, 26, 9], ["w", 42, 36, 2], ["w", 54, 26, 12], ["n", 42, 38, 12]],
		better_fence = [["fence", 1, "fence_high"], ["fence", 2, "fence_iron"], ["fence", 3, "fence_fort"]],
		## Like those of a building, see family_house().
		upgrades = [
			["nails", 1, "nail_board", 52.5, 25.35], ["nails", 2, "nail_board", 41.35, 35.5],
			["tins", 1, "tin_line_x", 51.0, 28.2], ["tins", 1, "tin_line_y", 45.2, 35.6],
			["snares", 1, "snare", 55.35, 33.2], ["snares", 2, "snare", 50.8, 6.2], ["snares", 3, "snare", 47.6, 3.3], ["snares", 4, "snare", 40.6, 7.4], ["snares", 5, "snare", 12.5, 30.6],
			["spikes", 1, "spike_row", 52.5, 24.75, 3], ["spikes", 2, "spike_row", 40.7, 35.5, 3], ["spikes", 3, "spike_row_iron", 52.5, 24.75], ["spikes", 3, "spike_row_iron", 40.7, 35.5],
			["door", 2, "sandbags_x", 52.15, 30.2], ["fence", 3, "hedgehog", 51.3, 24.95], ["fence", 3, "hedgehog", 53.75, 24.95], ["watch", 1, "lookout", 53.3, 29.0, 2], ["watch", 2, "lookout_fort", 53.3, 29.0],
			["power", 3, "live_wire_x", 52.5, 26.7], ["power", 3, "live_wire_y", 42.75, 35.5],
			# The great cold, see SnowCover: against the walls of the house, in front of its door, and along the fence.
			["winter", 1, "drift_x", 44.3, 33.36, 2], ["winter", 1, "drift_x", 48.9, 33.36, 2], ["winter", 1, "drift_y", 51.36, 28.4, 2],
			["winter", 2, "drift_deep_x", 44.0, 33.45], ["winter", 2, "drift_x", 45.9, 33.36], ["winter", 2, "drift_deep_x", 47.6, 33.45], ["winter", 2, "drift_x", 49.9, 33.36],
			["winter", 2, "drift_deep_y", 51.45, 28.1], ["winter", 2, "drift_y", 51.36, 29.8], ["winter", 3, "drift_door", 51.62, 31.5],
			["winter", 2, "drift_y", 42.38, 28.8], ["winter", 2, "drift_y", 42.38, 32.0], ["winter", 2, "drift_x", 45.0, 38.38], ["winter", 2, "drift_x", 51.0, 38.38],
			["signal", 1, "letter_in_van", 30.5, 23.05],        # a flag of the story, not an upgrade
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
			# Beside every ger, where the sun gets to them
			["solar_stand", 6.2, 35.5], ["solar_stand", 16.0, 36.3], ["solar_stand", 37.5, 30.0], ["solar_stand", 31.3, 34.2], ["solar_stand", 51.8, 13.7],
			# For a wall that nobody built
			["brick_pile", 26.6, 1.6], ["brick_pile", 14.0, 27.6], ["brick_pile", 37.6, 34.6],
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
			# The family's yard
			["woodpile", 52.2, 32.3], ["outhouse", 53.2, 37.0], ["swing_set", 47.6, 35.5], ["shed", 44.6, 36.2], ["water_cart", 51.7, 36.4], ["barrel", 51.5, 33.6], ["tree_a", 50.4, 37.2], ["bench", 45.6, 33.6],
			# Across the street
			["outhouse", 54.0, 10.4], ["doghouse", 45.0, 14.8], ["tree_b", 44.6, 11.0], ["barrel", 53.6, 15.0], ["basket", 50.35, 14.55],
			# The last lamps, and what grows behind them
			["street_lamp", 48.2, 18.5], ["utility_pole", 46.0, 24.6], ["utility_pole", 54.4, 24.6], ["car_white_x", 44.0, 19.8], ["trash_heap", 41.0, 12.6], ["bench", 46.2, 24.4],
			["pine_a", 42.0, 3.4], ["pine_b", 44.2, 5.6], ["pine_a", 46.6, 2.6], ["tree_a", 48.4, 5.4], ["pine_b", 50.6, 3.2], ["pine_a", 53.0, 5.0], ["pine_a", 54.6, 2.2], ["tree_b", 51.6, 7.0], ["pine_b", 41.2, 7.4], ["tree_a", 45.4, 7.8],
			["tree_b", 55.0, 29.0], ["tree_a", 40.6, 34.6], ["pine_b", 55.4, 38.8],
			# Road closures at the edge of the test area
			["road_block", 1.0, 20.0], ["road_block", 1.2, 22.0], ["road_block", 54.8, 20.2], ["road_block", 54.6, 21.9], ["road_block", 24.0, 38.8], ["road_block", 26.0, 38.6],
		],
		## Tyre tracks: [axis, x, y, length]
		tracks = [["x", -20, 19, 34], ["x", 8, 22, 13], ["x", 29, 22, 31], ["y", 23, 26, 34], ["y", 21, 9, 10], ["y", 52, 23, 3], ["x", 34, 22, 20], ["y", 20, 5, 4], ["y", 21, 5, 4]],
		decals = [
			["steps_y", 9, 11], ["steps_y", 9, 13], ["steps_x", 13, 12], ["blood_drag", 8, 10], ["blood", 7, 10], ["blood", 17, 20], ["blood_drag", 18, 20],
			["litter", 14, 15], ["litter", 29, 15], ["litter", 33, 16], ["litter", 10, 18], ["rubble", 36, 21], ["manhole", 12, 20], ["manhole", 24, 26], ["blood", 32, 13],
			["steps_x", 5, 27], ["steps_y", 6, 28], ["steps_y", 6, 25], ["steps_x", 31, 31], ["steps_x", 32, 31], ["blood", 33, 31],
			["blood", 16, 18], ["blood_drag", 17, 18], ["litter", 15, 18], ["litter", 30, 18], ["litter", 31, 19], ["blood", 37, 31], ["blood_drag", 36, 32], ["steps_y", 32, 7], ["steps_y", 32, 8], ["steps_y", 29, 7],
			["rubble", 34, 7], ["litter", 27, 4], ["steps_x", 11, 32], ["steps_x", 10, 32], ["steps_y", 15, 25], ["steps_y", 15, 26], ["steps_y", 15, 27],
			["steps_y", 52, 27], ["steps_y", 52, 29], ["steps_y", 51, 30], ["steps_x", 40, 35], ["steps_x", 43, 35], ["steps_y", 48, 14], ["litter", 50, 22],
		],
		player = Vector2(4.35 + 43.0, 4.4 + 27.0),
		## Places that events know by name, see EventWork. The first four are where the roads end.
		marks = {east = Vector2(53.6, 22.6), west = Vector2(2.4, 21.0), south = Vector2(25.0, 37.8), north = Vector2(20.6, 9.6),
			behind_the_kiosk = Vector2(31.8, 16.7), bus_stop = Vector2(14.8, 18.2), swings = Vector2(6.4, 13.4), garages = Vector2(31.0, 7.4), clinic = Vector2(41.6, 21.8)},
		# Needed zombie_amount -> places. Each level adds to the ones before it. Do not move them.
		zombies = {
			0.25: [Vector2(14.5, 20.6), Vector2(33.5, 7.8), Vector2(8.2, 34.6), Vector2(24.6, 33.0), Vector2(31.8, 32.6)],
			# The last of these is behind a nailed door.
			1.0: [Vector2(36.5, 21.0), Vector2(23.5, 4.5), Vector2(15.6, 30.5), Vector2(3.0, 22.5), Vector2(34.45, 35.75), Vector2(47.0, 4.4), Vector2(39.9, 15.4)],
			1.5: [Vector2(25.0, 28.0), Vector2(37.0, 14.5), Vector2(36.8, 36.8), Vector2(15.5, 37.2), Vector2(28.0, 21.5), Vector2(24.0, 11.0), Vector2(37.5, 2.5), Vector2(41.0, 23.0), Vector2(20.4, 3.4)],
		},
		# Where others may turn up later, besides the places above. See Population.
		arrivals = [
			# The ends of the roads, and out of the forest
			Vector2(0.8, 18.2), Vector2(0.9, 23.6), Vector2(55.3, 18.2), Vector2(55.3, 21.4), Vector2(22.6, 39.3), Vector2(27.6, 39.3),
			Vector2(41.0, 0.9), Vector2(49.0, 0.9), Vector2(55.2, 7.6), Vector2(20.0, 0.5), Vector2(1.2, 1.4), Vector2(0.8, 12.8), Vector2(36.4, 39.2),
			# Streets and yards
			Vector2(9.0, 22.6), Vector2(12.0, 18.4), Vector2(10.0, 14.2), Vector2(18.4, 16.4), Vector2(21.6, 7.0), Vector2(27.6, 8.4), Vector2(33.0, 8.6), Vector2(29.0, 20.4),
			Vector2(36.6, 16.6), Vector2(41.4, 10.4), Vector2(25.0, 31.4), Vector2(4.4, 30.0), Vector2(16.8, 35.4), Vector2(35.9, 27.9), Vector2(48.6, 7.4),
			# Houses, if a door stands open: the stairs, both flats, the shop, the workshop, the gers
			Vector2(10.0, 8.6), Vector2(5.6, 8.4), Vector2(13.6, 8.6), Vector2(30.6, 13.8), Vector2(31.2, 4.2), Vector2(6.0, 33.4), Vector2(15.4, 33.2),
		],
	}
