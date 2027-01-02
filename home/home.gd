class_name Home
extends Node
## What makes a building the siblings' home: what has been built in it, what is in its
## cupboards, how warm it is and how well it holds. Child of the building.

signal changed
## A new part of the house is finished.
signal built(upgrade: HomeUpgrade)

const UPGRADES := "res://data/home/upgrades/"
const USUAL_STOVE: HeatSourceType = preload("res://data/heat/home_stove.tres")
## The room with the stove is the first in the blueprint.
const LIVING_ROOM := 0
## In the story's first hours the stove still remembers the parents.
const WARMTH_AT_START := 15.0
const FUEL_AT_START := 70.0
const NOTEBOOK := &"book_kitchen"
## Blows that are left in it. Tape makes it last longer, as with any other tool.
const AXE_AT_START := 28.0
const PICTURE_MEND_DOOR := preload("res://assets/prototype/ui/works/mend_door.png")
const PICTURE_MEND_WINDOW := preload("res://assets/prototype/ui/works/mend_window.png")
const PICTURE_MEND_TRAP := preload("res://assets/prototype/ui/works/mend_trap.png")
## What one does against the great cold with what there is, each once: [ID, costs, seconds, upgrade whose
## picture it has]. For a house that is not ready it is the difference between freezing and not.
const MAKESHIFT: Array[Array] = [
	[&"stuffed", {&"rag": 3}, 7.0, &"insulation"],
	[&"one_room", {}, 8.0, &"cosy"],
]
const MAKESHIFT_WARMTH: Dictionary[StringName, float] = {&"stuffed": 0.25, &"one_room": 0.45}
## Degrees that it is warmer between the blankets for a child.
const ONE_ROOM_DEGREES := 6.0
## Less than this of what the walls are worth is never left.
const LEAST_INSULATION := 0.4
## What doors, windows and nail boards are mended with.
const REPAIR_WITH: Array[StringName] = [&"wooden_plank", &"nails"]
## Pictures on her wall, see the props "drawings_n_<stage>".
const DRAWINGS_PER_STAGE := 2
## No house can take more of a child's fear than this.
const MOST_CALM := 20.0

## Everything that is protected by the fence, in tiles from the building's position.
@export var yard := Rect2i(-1, -1, 12, 12)

## HomeUpgrade.id -> how often it was built.
var levels: Dictionary[StringName, int] = {}
## How many pictures she has drawn so far.
var drawings := 0
## IDs of MAKESHIFT that are done. They last for one winter.
var makeshift: Array[StringName] = []
## Share of the warmth that gets out through a hole in the roof or a gap in the door.
var draught := 0.0

static var _upgrades: Array[HomeUpgrade] = []

## Shows what is being built, before, while and after.
var site: HomeSite
var power: HomePower
var water: HomeWater

@onready var building: Building = get_parent()


func _ready() -> void:
	for container: LootContainer in building.find_children("*", "LootContainer", true, false):
		container.is_familiar = true            # from the first moment, not only when somebody counts the food
	add_to_group(&"home")
	site = HomeSite.new()
	add_child(site)
	power = HomePower.new()
	add_child(power)
	water = HomeWater.new()
	add_child(water)
	_show_drawings()


## The home of the running session, or null, as in small tests.
static func find(node: Node) -> Home:
	return node.get_tree().get_first_node_in_group(&"home") as Home


static func get_upgrades() -> Array[HomeUpgrade]:
	if _upgrades.is_empty():
		for file in ResourceLoader.list_directory(UPGRADES):
			_upgrades.append(load(UPGRADES + file) as HomeUpgrade)
		_upgrades.sort_custom(func(a: HomeUpgrade, b: HomeUpgrade) -> bool: return a.order < b.order)
	return _upgrades


static func find_upgrade(id: StringName) -> HomeUpgrade:
	for upgrade in get_upgrades():
		if upgrade.id == id:
			return upgrade
	return null


## A new game: there was a fire this morning.
func begin() -> void:
	building.get_climate().temperatures.fill(WARMTH_AT_START)
	var stove := get_stove()
	stove.add_fuel(FUEL_AT_START)
	stove.ignite()
	for container: LootContainer in building.find_children("*", "LootContainer", true, false):
		if container.type.id == &"workbench":     # father's old axe: nothing else fells a tree
			var axe := ItemDatabase.make(&"axe")
			axe.durability = AXE_AT_START
			container.get_grid().add(axe)
	_lay_out_notebook()


## Mother's kitchen notebook lies where it has always been. Nobody needs to go out to begin to learn.
func _lay_out_notebook() -> void:
	var book := ItemDatabase.make(NOTEBOOK)
	for container: LootContainer in building.find_children("*", "LootContainer", true, false):
		if container.type.id == &"kitchen_cabinet" and container.get_grid().add(book):
			return
	if not get_stores().put(book):
		push_warning("No room for mother's notebook")


## How much better medicine does where `who` is: in their house there is a place for the sick.
static func get_care_factor(who: Node2D) -> float:
	var home := find(who)
	return 1.0 + home.get_value(&"healing") if home != null and home.is_inside(who.global_position) else 1.0


# --- what is there ----------------------------------------------------------------------------

func is_inside(point: Vector2) -> bool:
	return building.contains(point)


## The middle of the living room, where somebody can stand.
func get_centre() -> Vector2:
	return building.to_global(Iso.tile_to_screen(Vector2(4.0, 4.4)))


func is_in_yard(point: Vector2) -> bool:
	return Rect2(yard).has_point(Iso.screen_to_tile(point - building.global_position))


## What is in the cupboards, without the bag of the player.
func get_stores() -> Stores:
	var stores := Stores.new()
	for container: LootContainer in get_tree().get_nodes_in_group(&"containers"):
		if building.is_ancestor_of(container):
			container.is_familiar = true
			stores.grids.append(container.get_grid())
	return stores


func get_stove() -> HomeStove:
	for fire: HeatSource in get_tree().get_nodes_in_group(&"heat_sources"):
		if fire is HomeStove and building.is_ancestor_of(fire):
			return fire
	return null


## In the room with the stove.
func get_temperature() -> float:
	return building.get_climate().temperatures[LIVING_ROOM]


## In the room that is furthest from the stove.
func get_coldest() -> float:
	return Array(building.get_climate().temperatures).min()


## How bright it is behind the windows: 1 with the lamp lit, less with only a fire or with curtains.
func get_light() -> float:
	var through := 1.0 - get_value(&"dim")
	for lamp: HomeLamp in get_tree().get_nodes_in_group(&"home_lamps"):
		if lamp.is_lit and building.is_ancestor_of(lamp):
			return through
	var stove := get_stove()
	return WindowGlow.EMBERS * through if stove != null and stove.is_burning else 0.0


## All doors of the house and the gates of the yard.
func get_doors() -> Array[Door]:
	var result: Array[Door] = []
	for door: Door in get_tree().get_nodes_in_group(&"doors"):
		if building.is_ancestor_of(door) or _is_gate(door):
			result.append(door)
	return result


func get_front_door() -> Door:
	for door in get_doors():
		if building.is_ancestor_of(door) and _is_outer(door):
			return door
	return null


## Those between the street and the rooms: the gates and the front door.
func get_outer_doors() -> Array[Door]:
	return get_doors().filter(func(door: Door) -> bool: return _is_gate(door) or _is_outer(door)) as Array[Door]


## Translation key.
func get_door_name(door: Door) -> String:
	if _is_gate(door):
		return "DOOR_GATE" if door.axis == "n" else "DOOR_BACK_GATE"
	return "DOOR_FRONT" if _is_outer(door) else "DOOR_INNER"


func get_windows() -> Array[WindowPane]:
	var result: Array[WindowPane] = []
	for window: WindowPane in get_tree().get_nodes_in_group(&"windows"):
		if building.is_ancestor_of(window):
			result.append(window)
	return result


## Everybody who has no business in the house.
func get_intruders() -> Array[Zombie]:
	var result: Array[Zombie] = []
	for zombie: Zombie in get_tree().get_nodes_in_group(&"zombies"):
		if is_inside(zombie.global_position):
			result.append(zombie)
	return result


## How easily the house is noticed and got into, compared to any other: light behind bare
## windows gives it away, boards, a closed yard, a high fence and a strong door help.
func get_exposure() -> float:
	var factor := 1.0
	var windows := get_windows()
	var bare := windows.filter(func(window: WindowPane) -> bool: return not window.is_boarded).size() / float(maxi(windows.size(), 1))
	factor *= lerpf(0.7, 1.0 + 0.4 * get_light(), bare)
	if is_yard_closed():
		factor *= 0.6
	for upgrade in get_upgrades():
		factor *= 1.0 - upgrade.get_effect(&"hidden", get_level(upgrade.id))
	return factor


## How much there is about the house that keeps a child awake, in points of fear: doors and windows
## that are none any more. What he has built against it takes some away.
func get_worry() -> float:
	var worry := 0.0
	for door in get_outer_doors():
		if door.is_broken:
			worry += 6.0 if _is_gate(door) else 16.0
		elif not _is_gate(door) and door.health.current < door.health.maximum * Door.DAMAGED_BELOW:
			worry += 6.0
	for window in get_windows():
		if window.is_broken:
			worry += 8.0
	return clampf(worry - get_value(&"calm"), -MOST_CALM, 32.0)


func is_yard_closed() -> bool:
	for door in get_doors():
		if _is_gate(door) and (door.is_broken or door.is_open):
			return false
	return true


func _is_gate(door: Door) -> bool:
	return String(door.entity_id).begins_with("gate") and Rect2(yard).grow(0.6).has_point(Iso.screen_to_tile(door.get_centre() - building.global_position))


func _is_outer(door: Door) -> bool:
	var tile := Iso.screen_to_tile(door.position)
	return is_equal_approx(tile.x if door.axis == "w" else tile.y, building.footprint.x if door.axis == "w" else building.footprint.y)


# --- what one can do ----------------------------------------------------------------------------

func get_level(upgrade: StringName) -> int:
	return levels.get(upgrade, 0)


func has(upgrade: StringName) -> bool:
	return get_level(upgrade) > 0


func build(upgrade: HomeUpgrade) -> void:
	levels[upgrade.id] = mini(get_level(upgrade.id) + 1, upgrade.levels)
	apply(upgrade.id)
	if upgrade.id == &"windows":
		for window in get_windows():
			window.board_up()
	site.reveal(upgrade, get_level(upgrade.id))
	built.emit(upgrade)
	changed.emit()


## What everything that has been built adds up to. The effects, each explained where it counts:
##   door, boards     how much longer the outer doors and what is before the windows hold, 1 = twice
##   warmth           how much longer the rooms stay warm
##   bedding          degrees under the blankets
##   hidden           share of those who would find the house and do not, see get_exposure()
##   calm, joy        what it takes from Nomin's fear and gives to her mood
##   dim              share of the light that does not get out
##   watch            metres from the fence at which the bell of the lookout tells who is coming, see HomeWatch
##   kitchen          share of the time that cooking no longer takes
##   current          more than 0: the radio runs on the batteries of the house, see HomePower
##   water            more than 0: the boiler melts snow at once, without wood of its own
##   quality          condition of what he makes, see Crafting
##   upkeep           share of the wear that his tools are spared at work, and a little more when he mends, see Crafting
##   rooms            share of the warmth that no longer gets from room to room through doorways
##   sleep            how much sooner one is rested in the beds, 0.2 = a fifth
##   healing          how much more medicine does at home, and how much sooner Nomin gets over a cold
##   portions         chance of one portion more out of every pot
##   barrel           how many bottles of water there is room for, see WaterBarrel
##   reading          how much faster one reads at home, 0.25 = a quarter
##   space            pockets in chests and cupboards. Only to be told: the things themselves have them
func get_value(effect: StringName) -> float:
	var sum := 0.0
	for upgrade in get_upgrades():
		sum += get_effect(upgrade, effect)
	return sum


## What one upgrade gives now. What runs on electricity gives nothing while there is none.
func get_effect(upgrade: HomeUpgrade, effect: StringName) -> float:
	return 0.0 if upgrade.id == HomePower.ID and not power.is_on else upgrade.get_effect(effect, get_level(upgrade.id))


## The electricity has gone, or is back.
func refresh_power() -> void:
	update_climate()
	changed.emit()


## Everything that keeps the warmth in, and what lets it out.
func update_climate() -> void:
	building.get_climate().insulation = maxf((1.0 + get_value(&"warmth") + makeshift.reduce(func(sum: float, id: StringName) -> float: return sum + MAKESHIFT_WARMTH.get(id, 0.0), 0.0)) * (1.0 - draught), LEAST_INSULATION)
	building.get_climate().separation = clampf(get_value(&"rooms"), 0.0, 0.95)


func set_draught(share: float) -> void:
	draught = clampf(share, 0.0, 0.6)
	update_climate()
	changed.emit()


## Spring has come, or at least the worst is over: nobody lives in one room any longer.
func end_makeshift() -> void:
	makeshift.clear()
	update_climate()
	changed.emit()


## Makes the house what `levels` says. Also after loading, before its things get their state.
func apply(id: StringName) -> void:
	var level := get_level(id)
	var parts: Array[UpgradePart] = []
	parts.assign(get_tree().get_nodes_in_group(&"upgrade_parts").filter(func(part: UpgradePart) -> bool: return part.upgrade == id))
	parts.sort_custom(func(a: UpgradePart, b: UpgradePart) -> bool: return a.from_level < b.from_level)
	for part in parts:                            # each remembers what was there before it, so the last goes first
		if part.from_level <= level:
			part.show_level(level)
	if id == HomePower.ID:
		power.set_level(level)
	parts.reverse()
	for part in parts:
		if part.from_level > level:
			part.show_level(level)
	update_climate()
	if level <= 0:
		return
	var step := find_upgrade(id).get_step(level)
	if step.stove != null:
		get_stove().type = step.stove
	for window in get_windows():
		if window.clad_upgrade == id:
			window.clad(id, level)
	match id:
		&"door":
			for door in get_outer_doors():
				door.reinforce(1.0 + get_value(&"door"), level)
		&"windows":
			for window in get_windows():
				window.reinforce(1.0 + get_value(&"boards"))
		&"beds":
			for spot: RestSpot in building.find_children("*", "RestSpot", true, false):
				spot.extra_bedding = get_value(&"bedding")
				spot.extra_comfort = get_value(&"sleep")


## Whether there is another step of it to build where one can get to now.
func can_reach(upgrade: HomeUpgrade) -> bool:
	var level := get_level(upgrade.id)
	return level < upgrade.levels and not (is_snowed_in() and upgrade.get_step(level + 1).is_outdoors)


## Everything that can be done at the toolbox now: repairs first, then what is new.
func get_work() -> Array[Work]:
	var result: Array[Work] = []
	for door in get_doors():
		if door.is_damaged() and not (_is_gate(door) and is_snowed_in()):
			result.append(_repair_door(door))
	var windows := get_windows().filter(func(window: WindowPane) -> bool: return window.is_broken or (window.is_boarded and window.can_be_boarded()))
	if not windows.is_empty():
		result.append(_repair_window(windows[0], windows.size()))
	var worn: Array[Trap] = []
	worn.assign(get_tree().get_nodes_in_group(&"traps").filter(func(trap: Trap) -> bool: return trap.is_worn_out()))
	if not worn.is_empty() and not is_snowed_in():
		result.append(_mend_trap(worn[0]))
	if get_stove().needs_sweeping():
		result.append(get_stove().get_sweeping())
	if draught > 0.0:
		result.append(_close_gap())
	var season := Season.find(self)
	if season != null and season.is_great_cold():
		for entry in MAKESHIFT:
			if entry[0] not in makeshift:
				result.append(_make_do(entry))
	var finished: Array[Work] = []
	var player := get_tree().get_first_node_in_group(&"player") as Player
	for upgrade in get_upgrades():
		var work := Work.new()
		var level := get_level(upgrade.id)
		work.id = "build_" + upgrade.id
		var wanted := mini(level + 1, upgrade.levels)
		var step := upgrade.get_step(wanted)
		work.upgrade = upgrade
		work.title = tr(upgrade.get_name_key(wanted))
		work.aside = "%d/%d" % [level, upgrade.levels] if upgrade.levels > 1 else ""
		work.text = tr(upgrade.get_text_key(wanted))
		work.icon = step.icon
		work.costs = step.costs
		work.seconds = step.seconds
		work.sound = upgrade.sound
		work.is_done = level >= upgrade.levels
		if not work.is_done:
			work.demand_book(step.book, step.chapter, player)
			work.demand_skill(&"craft", step.craft, player)
			if not can_reach(upgrade):
				work.is_out_of_reach = true
				work.is_unknown = false
				work.problem = tr("NEEDS_THAW")
		work.finish = build.bind(upgrade)
		if upgrade.id == &"rack" or upgrade.id == &"jars":
			work.deed = &"make"
		(finished if work.is_done else result).append(work)
	return result + finished


## The great cold lies before the door: nothing outside can be reached until the thaw.
func is_snowed_in() -> bool:
	var season := Season.find(self)
	return season != null and season.is_shut_in()


## Whether he knows what stands in `chapter` of `book`, or in all of it. Of no book everybody does.
func has_read(book: StringName, chapter := 0) -> bool:
	var player := get_tree().get_first_node_in_group(&"player") as Player
	return book.is_empty() or player != null and player.deeds.knows(book, chapter)


## Every book that something of the house or a recipe needs, in the order of the list.
static func get_books() -> Array[StringName]:
	var result: Array[StringName] = []
	for upgrade in get_upgrades():
		for step in upgrade.steps:
			if not step.book.is_empty() and step.book not in result:
				result.append(step.book)
	for recipe in Recipe.get_everything():
		if not recipe.book.is_empty() and recipe.book not in result:
			result.append(recipe.book)
	return result


## Names of what one can build after reading it and has not built yet, and of what one can make.
## `chapter` counts from 1; 0 means the whole book.
func get_opened_by(book: StringName, chapter := 0) -> PackedStringArray:
	var result := PackedStringArray()
	var last := 0
	if not book.is_empty() and ItemDatabase.get_item(book).find(LessonProperties) != null:
		last = (ItemDatabase.get_item(book).find(LessonProperties) as LessonProperties).chapters
	for upgrade in get_upgrades():
		for level in range(get_level(upgrade.id) + 1, upgrade.levels + 1):
			var step := upgrade.get_step(level)
			if step.book == book and (chapter == 0 or (step.chapter if step.chapter > 0 else last) == chapter):
				result.append(tr(upgrade.get_name_key(level)))
	for recipe in Recipe.get_everything():
		if recipe.book == book and (chapter == 0 or (recipe.chapter if recipe.chapter > 0 else last) == chapter):
			result.append(tr(recipe.get_name_key()))
	return result


## Names of what is still to be built with this item, and of the dishes it goes into.
func get_uses(id: StringName) -> PackedStringArray:
	var result := get_opened_by(id)
	for upgrade in get_upgrades():
		for level in range(get_level(upgrade.id) + 1, upgrade.levels + 1):
			if upgrade.get_step(level).costs.has(id):
				result.append(tr(upgrade.get_name_key(level)))
				break                                 # the next one that needs it is enough to know
	for recipe in HomeStove.get_recipes():
		if recipe.costs.has(id) and has_read(recipe.book, recipe.chapter):
			result.append(tr(recipe.get_name_key()))
	result.append_array(Crafting.get_uses(id))
	if id in REPAIR_WITH:
		result.append(tr("WORK_REPAIRS"))
	return result


func _repair_door(door: Door) -> Work:
	var work := Work.new()
	work.id = "repair_" + door.get_parent().name + door.name + str(door.position)
	work.title = tr("WORK_REPAIR") % tr(get_door_name(door))
	work.short_title = tr(get_door_name(door))
	work.icon = PICTURE_MEND_DOOR
	work.text = tr("WORK_REPAIR_BROKEN" if door.is_broken else "WORK_REPAIR_DAMAGED")
	work.action_key = "ACTION_REPAIR"
	work.deed = &"repair"
	work.costs = {&"wooden_plank": 2 if door.is_broken else 1, &"nails": 1}
	work.seconds = 5.0
	work.sound = &"build"
	work.finish = func() -> void:
		door.repair()
		changed.emit()
	return work


func _repair_window(window: WindowPane, number: int) -> Work:
	var work := Work.new()
	work.id = "window"
	work.title = tr("WORK_BOARD_WINDOW") + ("  %d" % number if number > 1 else "")
	work.short_title = tr("WORK_BOARD_WINDOW")
	work.icon = PICTURE_MEND_WINDOW
	work.text = tr("WORK_BOARD_WINDOW_TEXT")
	work.deed = &"repair"
	work.costs = {&"wooden_plank": 1, &"nails": 1}
	work.seconds = 4.0
	work.sound = &"build"
	work.finish = func() -> void:
		window.board_up()
		changed.emit()
	return work


func _mend_trap(trap: Trap) -> Work:
	var work := Work.new()
	work.id = "trap"
	var name_key := "UPGRADE_" + String(trap.kind).to_upper()
	work.title = tr("WORK_REPAIR") % tr(name_key)
	work.short_title = tr(name_key)
	work.icon = PICTURE_MEND_TRAP
	work.text = tr("WORK_REPAIR_TRAP")
	work.action_key = "ACTION_REPAIR"
	work.deed = &"repair"
	if trap.kind == &"nails":
		work.costs = {&"nails": 1}
	elif trap.kind == &"stakes":
		work.costs = {&"steel_pipe": 1}
	else:
		work.costs = {&"firewood": 2}
	work.seconds = 4.0
	work.sound = &"build"
	work.finish = func() -> void:
		trap.mend()
		changed.emit()
	return work


func _close_gap() -> Work:
	var work := Work.new()
	work.id = "gap"
	work.title = tr("WORK_CLOSE_GAP")
	work.icon = find_upgrade(&"shell").get_step(1).icon
	work.text = tr("WORK_CLOSE_GAP_TEXT")
	work.action_key = "ACTION_REPAIR"
	work.deed = &"repair"
	work.costs = {&"wooden_plank": 1}
	work.seconds = 6.0
	work.sound = &"build"
	work.finish = set_draught.bind(0.0)
	return work


func _make_do(entry: Array) -> Work:
	var work := Work.new()
	var key := "WORK_" + String(entry[0]).to_upper()
	work.id = entry[0]
	work.title = tr(key)
	work.icon = find_upgrade(entry[3]).get_step(1).icon
	work.text = tr(key + "_TEXT")
	work.action_key = "ACTION_BUILD"
	work.costs.assign(entry[1])
	work.seconds = entry[2]
	work.sound = &"rustle"
	work.finish = func() -> void:
		makeshift.append(entry[0])
		update_climate()
		changed.emit()
	return work


## She has finished a picture and hangs it up.
func add_drawing() -> void:
	drawings += 1
	_show_drawings()
	changed.emit()


func _show_drawings() -> void:
	for stage in range(1, 4):
		var sheets := building.get_node_or_null(NodePath("Hangings/DrawingsN%d" % stage)) as CanvasItem
		if sheets != null:
			sheets.visible = clampi(ceili(float(drawings) / DRAWINGS_PER_STAGE), 0, 3) == stage


func save_state() -> Dictionary:
	var state := {levels = levels.duplicate(), drawings = drawings, notebook = true}
	if has(HomePower.ID):
		state.power = power.save_state()
	if has(HomeWater.ID):
		state.water = water.save_state()
	if draught > 0.0:
		state.draught = snappedf(draught, 0.001)
	if not makeshift.is_empty():
		state.makeshift = makeshift.duplicate()
	return state


func load_state(state: Dictionary) -> void:
	var saved: Dictionary = state.get("levels", {})
	levels.clear()
	draught = clampf(float(state.get("draught", 0.0)), 0.0, 0.6)
	makeshift.clear()
	for id: String in state.get("makeshift", []):
		makeshift.append(StringName(id))
	for upgrade in get_upgrades():
		if int(saved.get(String(upgrade.id), 0)) > 0:
			levels[upgrade.id] = clampi(int(saved[String(upgrade.id)]), 0, upgrade.levels)
		apply(upgrade.id)
	power.load_state(state.get("power", {}))
	water.load_state(state.get("water", {}))
	if not state.has("notebook"):                 # from before 0.10.0: it was overlooked, and lies there after all
		_lay_out_notebook.call_deferred()
	drawings = maxi(int(state.get("drawings", 0)), 0)
	_show_drawings()
