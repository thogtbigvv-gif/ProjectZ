class_name Home
extends Node
## What makes a building the siblings' home: what has been built in it, what is in its
## cupboards, how warm it is and how well it holds. Child of the building.

signal changed
## A new part of the house is finished.
signal built(upgrade: HomeUpgrade)

const UPGRADES := "res://data/home/upgrades/"
const BETTER_STOVE := "res://data/heat/home_stove_better.tres"
## The room with the stove is the first in the blueprint.
const LIVING_ROOM := 0
const INSULATED := 1.4
const REINFORCED := 2.5
const WARMER_BEDS := 5.0
## In the story's first hours the stove still remembers the parents.
const WARMTH_AT_START := 15.0
const FUEL_AT_START := 70.0
## Blows that are left in it. Tape makes it last longer, as with any other tool.
const AXE_AT_START := 28.0
const PICTURE_MEND_DOOR := preload("res://assets/prototype/ui/works/mend_door.png")
const PICTURE_MEND_WINDOW := preload("res://assets/prototype/ui/works/mend_window.png")
const PICTURE_MEND_TRAP := preload("res://assets/prototype/ui/works/mend_trap.png")
## What doors, windows and nail boards are mended with.
const REPAIR_WITH: Array[StringName] = [&"wooden_plank", &"nails"]
## Pictures on her wall, see the props "drawings_n_<stage>".
const DRAWINGS_PER_STAGE := 2
## What lets her sleep better, see get_worry().
const SAFER: Dictionary[StringName, float] = {&"door": 4.0, &"windows": 3.0, &"tins": 2.0}

## Everything that is protected by the fence, in tiles from the building's position.
@export var yard := Rect2i(-1, -1, 12, 12)

## HomeUpgrade.id -> how often it was built.
var levels: Dictionary[StringName, int] = {}
## How many pictures she has drawn so far.
var drawings := 0

static var _upgrades: Array[HomeUpgrade] = []

@onready var building: Building = get_parent()


func _ready() -> void:
	for container: LootContainer in building.find_children("*", "LootContainer", true, false):
		container.is_familiar = true            # from the first moment, not only when somebody counts the food
	add_to_group(&"home")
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


## How bright it is behind the windows: 1 with the lamp lit, less with only a fire.
func get_light() -> float:
	for lamp: HomeLamp in get_tree().get_nodes_in_group(&"home_lamps"):
		if lamp.is_lit and building.is_ancestor_of(lamp):
			return 1.0
	var stove := get_stove()
	return WindowGlow.EMBERS if stove != null and stove.is_burning else 0.0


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
## windows gives it away, boards, a closed yard and a strong door help.
func get_exposure() -> float:
	var factor := 1.0
	var windows := get_windows()
	var bare := windows.filter(func(window: WindowPane) -> bool: return not window.is_boarded).size() / float(maxi(windows.size(), 1))
	factor *= lerpf(0.7, 1.0 + 0.4 * get_light(), bare)
	if is_yard_closed():
		factor *= 0.6
	if has(&"door"):
		factor *= 0.85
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
	for upgrade: StringName in SAFER:
		worry -= SAFER[upgrade] * float(has(upgrade))
	return clampf(worry, -9.0, 32.0)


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
	built.emit(upgrade)
	changed.emit()


## Makes the house what `levels` says. Also after loading, before its things get their state.
func apply(id: StringName) -> void:
	var level := get_level(id)
	for part: UpgradePart in get_tree().get_nodes_in_group(&"upgrade_parts"):
		if part.upgrade == id:
			part.show_level(level)
	if level <= 0:
		return
	match id:
		&"insulation":
			var climate := building.get_climate()
			climate.insulation = INSULATED
		&"door":
			for door in get_outer_doors():
				door.reinforce(REINFORCED)
		&"stove":
			get_stove().type = load(BETTER_STOVE) as HeatSourceType
		&"beds":
			for spot: RestSpot in building.find_children("*", "RestSpot", true, false):
				spot.extra_bedding = WARMER_BEDS


## Everything that can be done at the toolbox now: repairs first, then what is new.
func get_work() -> Array[Work]:
	var result: Array[Work] = []
	for door in get_doors():
		if door.is_damaged():
			result.append(_repair_door(door))
	var windows := get_windows().filter(func(window: WindowPane) -> bool: return window.is_broken or (window.is_boarded and window.can_be_boarded()))
	if not windows.is_empty():
		result.append(_repair_window(windows[0], windows.size()))
	var worn: Array[Trap] = []
	worn.assign(get_tree().get_nodes_in_group(&"traps").filter(func(trap: Trap) -> bool: return trap.is_worn_out()))
	if not worn.is_empty():
		result.append(_mend_trap(worn[0]))
	if get_stove().needs_sweeping():
		result.append(get_stove().get_sweeping())
	var finished: Array[Work] = []
	for upgrade in get_upgrades():
		var work := Work.new()
		var level := get_level(upgrade.id)
		work.id = "build_" + upgrade.id
		work.short_title = tr(upgrade.name_key)
		work.title = tr(upgrade.name_key) + ("  %d/%d" % [level, upgrade.levels] if upgrade.levels > 1 else "")
		work.text = tr(upgrade.text_key)
		work.icon = upgrade.icon
		work.costs = upgrade.costs
		work.seconds = upgrade.seconds
		work.sound = upgrade.sound
		work.is_done = level >= upgrade.levels
		work.finish = build.bind(upgrade)
		if upgrade.id == &"rack" or upgrade.id == &"jars":
			work.deed = &"make"
		(finished if work.is_done else result).append(work)
	return result + finished


## Names of what is still to be built with this item, and of the dishes it goes into.
func get_uses(id: StringName) -> PackedStringArray:
	var result := PackedStringArray()
	for upgrade in get_upgrades():
		if upgrade.costs.has(id) and get_level(upgrade.id) < upgrade.levels:
			result.append(tr(upgrade.name_key))
	for recipe in HomeStove.get_recipes():
		if recipe.costs.has(id):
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
	else:
		work.costs = {&"firewood": 2}
	work.seconds = 4.0
	work.sound = &"build"
	work.finish = func() -> void:
		trap.mend()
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
	return {levels = levels.duplicate(), drawings = drawings}


func load_state(state: Dictionary) -> void:
	var saved: Dictionary = state.get("levels", {})
	levels.clear()
	for upgrade in get_upgrades():
		if int(saved.get(String(upgrade.id), 0)) > 0:
			levels[upgrade.id] = clampi(int(saved[String(upgrade.id)]), 0, upgrade.levels)
		apply(upgrade.id)
	drawings = maxi(int(state.get("drawings", 0)), 0)
	_show_drawings()
