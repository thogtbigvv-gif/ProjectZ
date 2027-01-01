class_name BlockFloors
extends RefCounted
## Plans of the four floors above the ground floor of block 14, in the format of Blueprints. All have
## the same shell: stairs in the middle of the north side, a corridor along the whole house, flats on
## both sides of it, and windows where Blueprints.apartment_block() shows them from outside. What
## became of the flats is different on every floor.
##
## Everything here is known to saved games by what it is and where it stands. Do not move it.

const BLOCK := Vector2(3, 4)
const SIZE := Vector2i(14, 6)
## Tiles in front of the two flights, see Storeys.
const HEAD_OF_DOWN := Vector2(6.5, 2.42)
const FOOT_OF_UP := Vector2(7.5, 2.42)
const FOOT_ON_GROUND := Vector2(7.5, 4.28)


static func all() -> Array[Dictionary]:
	return [second(), third(), fourth(), fifth()]


static func get_id(plan: Dictionary) -> String:
	return "apartment_floor_%d" % (plan.level + 1)


static func get_ground_plan() -> StoreyPlan:
	var plan := StoreyPlan.new()
	plan.entity_id = EntityId.at("apartment_block", BLOCK)
	plan.name_key = "STOREY_1"
	plan.origin = BLOCK
	plan.from_above = FOOT_ON_GROUND
	return plan


static func get_storey_plan(plan: Dictionary, folder: String) -> StoreyPlan:
	var result := StoreyPlan.new()
	result.level = plan.level
	result.scene = folder + get_id(plan) + ".tscn"
	result.entity_id = EntityId.at(get_id(plan), BLOCK)
	result.name_key = "STOREY_%d" % (plan.level + 1)
	result.origin = BLOCK + Vector2(Storeys.APART * plan.level, 0)
	result.from_below = HEAD_OF_DOWN
	if plan.level < all().size():
		result.from_above = FOOT_OF_UP
	for amount: float in plan.zombies:
		for at: Vector2 in plan.zombies[amount]:
			var id := StringName("%s/%s" % [get_id(plan), EntityId.at("walker", at)])
			result.residents[id] = at
			result.resident_amounts[id] = amount
	for door: Array in plan.doors:
		var id := EntityId.at("door", Vector2(door[2], door[3]))
		result.doors[id] = Vector2(door[2], door[3]) + (Vector2(0.5, 0) if door[1] == "n" else Vector2(0, 0.5))
		if door.size() > 4 and door[4] in ["open", "broken"]:
			result.open_doors.append(id)
	return result


## Shell and stairs. `floor_plan` adds the rest; lists are joined.
static func _with_shell(level: int, floor_plan: Dictionary) -> Dictionary:
	var shell := {
		level = level, size = SIZE, storeys = 1, skin = "panel", is_storey = true, holds_warmth_for = 120.0,
		rooms = [{rect = Rect2i(0, 0, 14, 6), skin = "stair", floor = "screed"}],
		openings = {"n 7 0": "window"},
		front_n = ["solid", "window", "solid", "window", "window", "solid", "window", "solid", "solid", "window", "window", "solid", "window", "solid"],
		front_w = ["solid", "window", "solid", "solid", "window", "solid"],
		ledges = [["balcony_open_n", 3, 6], ["balcony_open_n", 9, 6], ["balcony_open_w", 14, 4]],
		hangings = [["meter_box_n", 6, 0]],
		furniture = [["stairs_down", 6.5, 1.0]],
	}
	for key: String in floor_plan:
		if shell.get(key) is Array and not key.begins_with("front"):
			shell[key] = shell[key] + floor_plan[key]
		elif shell.get(key) is Dictionary:
			(shell[key] as Dictionary).merge(floor_plan[key], true)
		else:
			shell[key] = floor_plan[key]
	if level < 4:
		shell.furniture.append(["stairs_up", 7.5, 1.0])
	return shell


## Those who left within an hour. The table is laid, and somebody counted the children twice.
static func second() -> Dictionary:
	return _with_shell(1, {
		rooms = [
			{rect = Rect2i(0, 0, 3, 3), skin = "blue", floor = "boards"},          # 3: the twins
			{rect = Rect2i(3, 0, 3, 3), skin = "olive", floor = "lino"},
			{rect = Rect2i(8, 0, 3, 3), skin = "cosy", floor = "boards"},          # 4: the teacher
			{rect = Rect2i(11, 0, 3, 3), skin = "flat", floor = "boards"},
			{rect = Rect2i(0, 4, 2, 2), skin = "store", floor = "lino"},           # 5
			{rect = Rect2i(2, 4, 5, 2), skin = "flat", floor = "boards"},
			{rect = Rect2i(7, 4, 4, 2), skin = "olive", floor = "boards"},         # 6
			{rect = Rect2i(11, 4, 3, 2), skin = "blue", floor = "boards"},
		],
		rugs = [Rect2i(1, 1, 1, 1), Rect2i(9, 1, 1, 1), Rect2i(8, 5, 1, 1)],
		openings = {
			"n 1 0": "window", "n 4 0": "window", "n 9 0": "window", "n 12 0": "window", "w 0 1": "window",
			"n 5 3": "door", "w 3 1": "door", "n 8 3": "door", "w 11 1": "door", "n 4 4": "door", "w 2 4": "door", "n 9 4": "door", "w 11 4": "door",
		},
		front_n = ["solid", "boarded", "solid", "window", "window", "solid", "window", "solid", "solid", "window", "window", "solid", "window", "solid"],
		front_w = ["solid", "boarded", "solid", "solid", "window", "solid"],
		doors = [["wood", "n", 5, 3, "open"], ["wood", "w", 3, 1], ["wood", "n", 8, 3, "locked"], ["wood", "w", 11, 1], ["wood", "n", 4, 4, "broken"], ["wood", "w", 2, 4],
			["wood", "n", 9, 4], ["wood", "w", 11, 4]],
		places = [["flat_3", "flat_left_early", [Rect2i(0, 0, 6, 3)]], ["flat_4", "flat_left_early", [Rect2i(8, 0, 6, 3)]], ["flat_5", "flat_stripped", [Rect2i(0, 4, 7, 2)]],
			["flat_6", "flat_left_early", [Rect2i(7, 4, 7, 2)]]],
		hangings = [["photo_wall_n", 2, 0], ["calendar_n", 3, 0], ["wall_carpet_n", 13, 0], ["photo_wall_n", 10, 0]],
		stains = [["litter", 3, 3], ["litter", 11, 3], ["litter", 5, 5]],
		furniture = [
			["child_bed", 0.75, 0.42, "under_bed"], ["child_bed", 2.25, 0.42, "under_bed"], ["wardrobe_y", 0.3, 2.3], ["toys_floor", 1.6, 1.6],
			["kitchen_cabinet_x", 3.75, 0.3], ["fridge", 5.62, 0.36], ["table", 4.55, 1.35], ["chair_x", 4.55, 1.85], ["chair_y", 5.2, 1.3], ["suitcase", 3.5, 2.45], ["note", 3.4, 1.0, "NOTE_TWINS"],
			["bookshelf_x", 8.42, 0.2], ["desk_x", 9.55, 0.27], ["chair_x", 9.5, 0.78], ["bookshelf_x", 10.5, 0.2], ["armchair_x", 10.55, 2.5], ["note", 9.95, 1.6, "NOTE_TEACHER"], ["book_pile", 8.32, 1.55, "books_patterns"],
			["wardrobe_x", 11.55, 0.3], ["nightstand", 12.75, 0.24], ["bed_y", 13.55, 1.05],
			["washer", 0.36, 4.32], ["washstand", 0.98, 4.26], ["toilet_y", 0.33, 5.45],
			["tv_stand", 6.4, 4.28], ["bed_x", 5.75, 5.58], ["cabinet_x", 3.05, 4.26, "sideboard", 0.6], ["tins_floor", 3.4, 5.3],
			["cabinet_x", 7.7, 4.26, "sideboard"], ["table", 7.95, 5.5], ["armchair_y", 10.4, 5.45],
			["wardrobe_x", 13.3, 4.3], ["bed_x", 13.1, 5.58], ["suitcase", 11.6, 5.55],
			["sled", 0.42, 3.42], ["trash_bin", 13.6, 3.4],
		],
		zombies = {0.25: [Vector2(12.4, 4.9)], 1.0: [Vector2(1.7, 3.5)], 1.5: [Vector2(5.0, 4.9)]},
	})


## Those who stayed. The west end of the corridor is nailed up from the inside, the furniture of the
## flats across from it went into the stove, and there is another way out.
static func third() -> Dictionary:
	return _with_shell(2, {
		rooms = [
			{rect = Rect2i(0, 3, 5, 1), skin = "stair", floor = "screed"},         # behind the planks
			{rect = Rect2i(0, 0, 3, 3), skin = "sooty", floor = "boards"},         # where they slept
			{rect = Rect2i(3, 0, 3, 3), skin = "sooty", floor = "lino"},
			{rect = Rect2i(0, 4, 3, 2), skin = "store", floor = "boards"},         # the store
			{rect = Rect2i(3, 4, 4, 2), skin = "olive", floor = "boards"},         # the balcony with the rope
			{rect = Rect2i(8, 0, 3, 3), skin = "cosy", floor = "boards"},          # 8
			{rect = Rect2i(11, 0, 3, 3), skin = "store", floor = "lino"},
			{rect = Rect2i(7, 4, 4, 2), skin = "sooty", floor = "boards"},         # 10: empty
			{rect = Rect2i(11, 4, 3, 2), skin = "sooty", floor = "screed"},
		],
		rugs = [Rect2i(9, 1, 1, 1), Rect2i(1, 2, 1, 1)],
		openings = {
			"n 1 0": "window_boarded", "w 0 1": "window_boarded", "n 4 0": "window", "n 9 0": "window", "n 12 0": "window",
			"w 5 3": "door", "n 2 3": "door", "w 3 1": "door", "n 4 3": "door", "n 1 4": "door", "n 3 4": "door", "n 9 3": "door", "w 11 1": "door", "n 10 4": "door", "w 11 5": "door",
		},
		front_n = ["solid", "window", "solid", "window", "boarded", "solid", "window", "solid", "solid", "window", "window", "solid", "window", "solid"],
		broken = ["n 10 6"],
		doors = [["wood", "w", 5, 3, "boarded"], ["wood", "n", 2, 3, "open"], ["wood", "n", 4, 3], ["wood", "n", 1, 4, "locked", -1], ["wood", "n", 3, 4], ["steel", "n", 9, 3, "locked"],
			["wood", "w", 11, 1], ["wood", "n", 10, 4, "broken"]],
		places = [["shared", "flat_kept", [Rect2i(0, 0, 6, 6), Rect2i(6, 4, 1, 2)]], ["flat_8", "flat_left_early", [Rect2i(8, 0, 6, 3)]], ["flat_10", "flat_stripped", [Rect2i(7, 4, 7, 2)]]],
		hangings = [["calendar_n", 3, 0], ["photo_wall_n", 5, 0], ["wall_carpet_n", 8, 0]],
		stains = [["litter", 3, 3], ["rubble", 12, 5], ["litter", 8, 5], ["litter", 11, 3]],
		furniture = [
			["bedding", 0.95, 0.85], ["stove", 2.5, 0.4], ["mattress", 0.9, 2.52], ["chair_x", 2.1, 1.0], ["tins_floor", 2.1, 1.75],
			["kitchen_cabinet_x", 3.75, 0.3], ["fridge", 5.62, 0.36, "", 0.4], ["table", 4.4, 1.45], ["barrel", 5.6, 1.4], ["barrel", 5.6, 1.95], ["note", 3.55, 1.6, "NOTE_WATER_LIST"],
			["crates", 0.5, 5.6, "shared_store", 1.3], ["shelf_x", 2.4, 4.24, "shared_store", 1.2], ["woodpile", 1.95, 5.65],
			["rope_end", 3.5, 5.86], ["note", 4.5, 5.2, "NOTE_ROPE"], ["bed_x", 6.1, 5.58], ["cabinet_x", 6.2, 4.26, "sideboard", 0.5], ["toys_floor", 5.0, 4.6],
			["wardrobe_x", 8.45, 0.3], ["tv_stand", 10.4, 0.24], ["bed_y", 8.4, 2.1], ["armchair_x", 10.45, 2.45], ["bookshelf_x", 9.5, 0.17],
			["kitchen_cabinet_x", 11.6, 0.32], ["fridge", 13.6, 0.36], ["table", 12.5, 1.6], ["washstand", 13.7, 2.4],
			["trash_heap", 7.7, 5.25], ["snow_drift", 10.4, 5.6], ["toilet_x", 13.5, 4.33], ["washer", 12.7, 4.32], ["tins_floor", 9.2, 5.5],
		],
		zombies = {0.25: [Vector2(0.9, 4.9)], 1.0: [Vector2(12.6, 3.5), Vector2(8.6, 4.7)], 1.5: [Vector2(10.8, 3.5)]},
	})


## What became of it. The sick were brought up here, and somebody turned the bolt behind them.
static func fourth() -> Dictionary:
	return _with_shell(3, {
		rooms = [
			{rect = Rect2i(0, 0, 4, 3), skin = "olive", floor = "boards"},         # 11: those who nursed them
			{rect = Rect2i(4, 0, 2, 3), skin = "store", floor = "lino"},
			{rect = Rect2i(8, 0, 6, 3), skin = "blue", floor = "boards"},          # 13: the sick
			{rect = Rect2i(0, 4, 3, 2), skin = "flat", floor = "boards"},          # 12
			{rect = Rect2i(3, 4, 4, 2), skin = "store", floor = "lino"},
			{rect = Rect2i(7, 4, 4, 2), skin = "sooty", floor = "screed"},         # 14: burnt out
			{rect = Rect2i(11, 4, 3, 2), skin = "sooty", floor = "screed"},
		],
		openings = {
			"n 1 0": "window", "n 4 0": "window", "n 9 0": "window", "n 12 0": "window", "w 0 1": "window",
			"n 2 3": "door", "w 4 1": "door", "n 11 3": "door", "n 4 4": "door", "w 3 4": "door", "n 8 4": "door", "w 11 5": "door",
		},
		broken = ["n 1 6", "n 10 6", "n 12 6", "w 14 1", "w 0 1"],
		doors = [["wood", "n", 2, 3], ["wood", "w", 4, 1, "locked"], ["steel", "n", 11, 3, "locked", 1], ["wood", "n", 4, 4, "broken"], ["wood", "w", 3, 4], ["wood", "n", 8, 4, "broken"]],
		places = [["flat_11", "flat_poor", [Rect2i(0, 0, 4, 3)]], ["nurse", "flat_kept", [Rect2i(4, 0, 2, 3)]], ["flat_13", "flat_kept", [Rect2i(8, 0, 6, 3)]],
			["rest", "flat_stripped", [Rect2i(0, 4, 14, 2)]]],
		hangings = [["photo_wall_n", 0, 0], ["calendar_n", 3, 0]],
		stains = [["blood_drag", 10, 3], ["blood", 5, 5], ["litter", 1, 3], ["rubble", 8, 4], ["rubble", 9, 5], ["rubble", 12, 5], ["rubble", 13, 3], ["litter", 12, 1]],
		furniture = [
			["stove", 0.6, 0.4], ["mattress", 1.2, 2.3], ["chair_x", 1.6, 0.9], ["chair_y", 0.5, 1.4], ["table", 2.7, 1.2], ["note", 3.4, 0.7, "NOTE_NURSE"], ["snow_drift", 0.6, 1.65],
			["medical_cabinet_x", 4.5, 0.26, "clinic_cabinet"], ["washstand", 5.5, 0.27], ["bed_y", 5.5, 2.2],
			["bed_y", 8.45, 1.05], ["bed_y", 9.75, 1.05], ["mattress", 12.8, 0.55], ["mattress", 13.0, 1.5], ["nightstand", 9.1, 0.24, "sick_room"], ["crates", 11.1, 0.42, "sick_room", 1.2], ["tins_floor", 9.2, 2.4],
			["wardrobe_x", 0.7, 4.3, "", 0.5], ["bed_x", 1.0, 5.58], ["snow_drift", 1.9, 5.3],
			["kitchen_cabinet_x", 5.4, 4.32, "", 0.5], ["fridge", 6.6, 4.38, "", 0.4], ["table", 4.2, 5.3],
			["trash_heap", 10.2, 4.45], ["snow_drift", 10.2, 5.55], ["snow_drift", 12.4, 5.6], ["shelf_x", 13.2, 4.26, "", 0.3],
		],
		zombies = {0.25: [Vector2(11.2, 1.9)], 1.0: [Vector2(10.7, 1.8), Vector2(13.2, 3.5), Vector2(1.7, 4.8)], 1.5: [Vector2(12.0, 2.4), Vector2(9.4, 5.2)]},
	})


## The last of them, right under the sky. One listened to the world until it stopped answering.
static func fifth() -> Dictionary:
	return _with_shell(4, {
		rooms = [
			{rect = Rect2i(0, 0, 3, 3), skin = "cosy", floor = "boards"},          # 17: the radio
			{rect = Rect2i(3, 0, 3, 3), skin = "olive", floor = "lino"},
			{rect = Rect2i(8, 0, 6, 3), skin = "flat", floor = "boards"},          # 18
			{rect = Rect2i(0, 4, 4, 2), skin = "olive", floor = "boards"},         # 15
			{rect = Rect2i(4, 4, 3, 2), skin = "store", floor = "lino"},
			{rect = Rect2i(7, 4, 4, 2), skin = "blue", floor = "boards"},          # 16: the sign in the window
			{rect = Rect2i(11, 4, 3, 2), skin = "blue", floor = "boards"},
		],
		rugs = [Rect2i(1, 1, 1, 1), Rect2i(12, 5, 1, 1)],
		openings = {
			"n 7 0": "solid", "n 1 0": "window", "n 4 0": "window", "n 9 0": "window", "n 12 0": "window", "w 0 1": "window",
			"n 5 3": "door", "w 3 1": "door", "n 9 3": "door", "n 5 4": "door", "w 4 5": "door", "n 7 4": "door", "w 11 4": "door",
		},
		front_n = ["solid", "window", "solid", "window", "window", "solid", "window", "solid", "solid", "window", "boarded", "solid", "window", "solid"],
		broken = ["n 4 6"],
		doors = [["steel", "n", 5, 3, "keyed"], ["wood", "w", 3, 1], ["wood", "n", 9, 3], ["wood", "n", 5, 4, "broken"], ["wood", "n", 7, 4, "locked"], ["wood", "w", 11, 4]],
		places = [["flat_17", "flat_rare", [Rect2i(0, 0, 6, 3)]], ["flat_18", "flat_poor", [Rect2i(8, 0, 6, 3)]], ["flat_15", "flat_stripped", [Rect2i(0, 4, 7, 2)]],
			["flat_16", "flat_poor", [Rect2i(7, 4, 7, 2)]]],
		hangings = [["roof_ladder_n", 7, 0], ["photo_wall_n", 2, 0], ["calendar_n", 5, 0], ["photo_wall_n", 10, 0]],
		stains = [["litter", 9, 3], ["rubble", 5, 5], ["blood", 11, 2], ["litter", 2, 5]],
		furniture = [
			["ham_desk", 1.4, 0.42, "radio_desk"], ["chair_x", 1.4, 1.0], ["bed_y", 0.42, 2.1], ["bookshelf_x", 2.62, 0.2], ["note", 1.95, 1.65, "NOTE_LOG"], ["book_pile", 0.34, 0.9, "books_electric"],
			["stove", 3.5, 0.4], ["kitchen_cabinet_x", 4.45, 0.32], ["cabinet_x", 5.45, 0.27, "radio_cabinet"], ["armchair_x", 3.45, 2.4], ["table", 4.95, 1.5],
			["bed_y", 8.42, 1.05], ["wardrobe_x", 10.4, 0.3], ["mattress", 12.2, 2.4], ["cabinet_x", 12.4, 0.27, "sideboard"], ["tins_floor", 11.6, 1.2], ["tv_stand", 13.45, 0.26],
			["cabinet_x", 0.7, 4.27, "sideboard", 0.5], ["armchair_y", 0.45, 5.4], ["bed_x", 1.9, 5.58], ["washer", 4.42, 4.32], ["snow_drift", 4.8, 5.6], ["toilet_x", 6.55, 4.33],
			["child_bed", 13.35, 5.55, "under_bed"], ["note", 12.4, 4.55, "NOTE_SIGN"], ["wardrobe_x", 8.9, 4.3], ["table", 9.9, 5.4], ["toys_floor", 12.0, 5.5], ["suitcase", 8.0, 5.55],
		],
		zombies = {0.25: [Vector2(10.6, 1.6)], 1.0: [Vector2(1.3, 3.5), Vector2(2.2, 4.8)], 1.5: [Vector2(13.0, 3.5)]},
	})
