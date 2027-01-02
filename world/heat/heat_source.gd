class_name HeatSource
extends Interactable
## A stove or an open fire. Burns fuel in game time, warms the room it is in and whoever
## stands close, and gives light. Using it adds fuel, or lights what is already in there.

signal lit
signal went_out
## Somebody has to put something on soon.
signal burned_low

## Game minutes that are left then.
const LOW_MINUTES := 40.0

@export var type: HeatSourceType

## Game minutes of fuel left.
var fuel_minutes := 0.0
var is_burning := false

@onready var _flame: AnimatedSprite2D = $Flame
@onready var _light: WorldLight = $Light


func _ready() -> void:
	add_to_group(&"heat_sources")
	_light.radius_m = type.light_radius_m
	_light.strength = type.light_strength
	_light.color = type.light_color
	_light.flicker = 0.2
	var clock := GameClock.find(self)
	if clock != null:
		clock.ticked.connect(_on_ticked)
	_apply()


## The closest burning fire within `reach_m` that no wall separates from `who`, or null.
static func find_burning(who: Node2D, reach_m: float) -> HeatSource:
	var best: HeatSource = null
	var here := District.building_at(who)
	for fire: HeatSource in who.get_tree().get_nodes_in_group(&"heat_sources"):
		var distance := Iso.distance(fire.global_position, who.global_position)
		if fire.is_burning and distance <= reach_m and District.building_at(fire) == here:
			reach_m = distance
			best = fire
	return best


## Degrees per game minute for a room of nine tiles.
func get_warmth() -> float:
	return get_warmth_when_lit() if is_burning else 0.0


func get_warmth_when_lit() -> float:
	return type.room_warmth


## Degrees somebody at `point` feels directly from the flames.
func get_radiance_at(point: Vector2) -> float:
	if not is_burning:
		return 0.0
	return type.radiance * clampf(1.25 * (1.0 - Iso.distance(global_position, point) / type.reach_m), 0.0, 1.0)


func get_action() -> String:
	var player := get_tree().get_first_node_in_group(&"player") as Player
	if player == null:
		return ""
	if not is_burning and fuel_minutes > 0.0:
		return tr("ACTION_LIGHT") if _find_igniter(player.inventory.grid) != null else ""
	var fuel := _find_fuel(player.inventory.grid)
	return tr("ACTION_ADD_FUEL") % tr(fuel.item.name_key) if fuel != null and has_room() else ""


func get_refusal() -> String:
	if not is_burning and fuel_minutes > 0.0:
		return "NOTICE_NO_LIGHTER"
	return "NOTICE_NO_FUEL" if has_room() else "STOVE_FULL"


## Its name, how long it will burn, and what is missing if nothing can be done.
func get_subject() -> String:
	var text := tr(type.name_key)
	if fuel_minutes > 0.0:
		text += "  %s" % _get_time_text()
	if is_burning or not get_action().is_empty():
		return text
	return "%s: %s" % [text, tr("HEAT_NO_LIGHTER" if fuel_minutes > 0.0 else "HEAT_NO_FUEL")]


func interact(by: Node2D) -> void:
	super(by)
	if not by is Player:
		return
	var grid := (by as Player).inventory.grid
	if not is_burning and fuel_minutes > 0.0:
		var igniter := _find_igniter(grid)
		if igniter != null:
			_use_igniter(igniter, grid)
			ignite(by)
		return
	var fuel := _find_fuel(grid)
	if fuel != null and has_room():
		add_fuel((fuel.item.find(FuelProperties) as FuelProperties).minutes)
		grid.consume(fuel)
		Sounds.play(&"fire_feed", global_position, by)


## Game minutes until it goes out, if it burns.
func get_minutes_left() -> float:
	return fuel_minutes / type.burn_rate


func has_room() -> bool:
	return fuel_minutes < type.capacity_minutes


func add_fuel(minutes: float) -> void:
	fuel_minutes += minutes


## Melting and cooking use up fuel faster.
func draw_heat(minutes: float) -> void:
	fuel_minutes = maxf(fuel_minutes - minutes, 0.0)       # goes out with the next tick


func ignite(by: Node = null) -> void:
	if is_burning or fuel_minutes <= 0.0:
		return
	is_burning = true
	Sounds.play(&"fire_light", global_position, by)
	_apply()
	lit.emit()


func save_state() -> Dictionary:
	return {fuel = snappedf(fuel_minutes, 0.01), is_burning = is_burning}


func load_state(state: Dictionary) -> void:
	fuel_minutes = maxf(state.get("fuel", 0.0), 0.0)
	is_burning = bool(state.get("is_burning", false)) and fuel_minutes > 0.0
	_apply()


## Nobody was there meanwhile, and nobody hears it go out.
func pass_time(minutes: float) -> void:
	if not is_burning or minutes <= 0.0:
		return
	fuel_minutes = maxf(fuel_minutes - minutes * type.burn_rate, 0.0)
	is_burning = fuel_minutes > 0.0
	_apply()


func _on_ticked() -> void:
	if not is_burning:
		return
	var before := get_minutes_left()
	fuel_minutes -= GameClock.TICK_MINUTES * type.burn_rate
	if before >= LOW_MINUTES and get_minutes_left() < LOW_MINUTES and fuel_minutes > 0.0:
		burned_low.emit()
	if fuel_minutes <= 0.0:
		fuel_minutes = 0.0
		is_burning = false
		Sounds.play(&"fire_out", global_position, self)
		_apply()
		went_out.emit()


func _apply() -> void:
	_flame.visible = is_burning
	_light.is_lit = is_burning
	if is_burning:
		_flame.play()
		Sounds.start_loop(&"fire_loop", self)
	else:
		_flame.stop()
		Sounds.stop_loop(self)


func _get_time_text() -> String:
	var minutes := ceili(get_minutes_left())
	return "%d:%02d" % [minutes / 60, minutes % 60]


## What is good for nothing else goes into the fire first.
func _find_fuel(grid: InventoryGrid) -> ItemStack:
	var best: ItemStack = null
	for stack in grid.stacks:
		if stack.item.find(FuelProperties) != null and (best == null or stack.item.properties.size() < best.item.properties.size()):
			best = stack
	return best


func _use_igniter(igniter: ItemStack, grid: InventoryGrid) -> void:
	igniter.durability -= 1.0
	if igniter.durability <= 0.0:
		grid.remove(igniter)
	else:
		grid.changed.emit()


func _find_igniter(grid: InventoryGrid) -> ItemStack:
	for stack in grid.stacks:
		if stack.item.find(IgniterProperties) != null:
			return stack
	return null
