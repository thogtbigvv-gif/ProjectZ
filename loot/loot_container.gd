class_name LootContainer
extends Interactable
## Something with items in it: furniture, a corpse, a pile on the ground. The contents
## are decided when it is opened for the first time, from the world seed and its ID,
## so an untouched container costs nothing and need not be saved.

@export var type: LootContainerType
## What is in this one, if the place it stands in matters more than what kind it is: a
## kitchen in a looted flat, the drinks shelf of a shop. Null for the usual contents.
@export var loot: LootTable
## How much is left of it. 1 = nobody has been here, 0.3 = others came first.
@export_range(0, 2) var stock := 1.0

## The family's own: nobody searches it, one knows what is in it.
var is_familiar := false

var _grid: InventoryGrid


func _ready() -> void:
	add_to_group(&"containers")


func interact(by: Node2D) -> void:
	super(by)
	if enabled and by is Player:
		Sounds.play(type.open_sound, global_position, by)
		(by as Player).container_opened.emit(self)


## One searches what is new and opens what one knows.
func get_action() -> String:
	return tr("ACTION_OPEN" if is_opened() else "ACTION_SEARCH")


func get_subject() -> String:
	var title := tr(type.name_key)
	if is_familiar and not is_spent():
		return title
	return "%s (%s)" % [title, tr("CONTAINER_EMPTY" if is_spent() else "CONTAINER_SEARCHED")] if is_opened() else title


func is_spent() -> bool:
	return is_opened() and _grid.is_empty()


func get_grid() -> InventoryGrid:
	if _grid == null:
		_grid = InventoryGrid.new(type.columns, type.rows, type.capacity_kg)
		if get_loot() != null:
			_fill()
	return _grid


func get_loot() -> LootTable:
	return loot if loot != null else type.loot


## False as long as nobody looked inside.
func is_opened() -> bool:
	return _grid != null


func save_state() -> Dictionary:
	return {items = _grid.to_array()} if _grid != null else {}


func load_state(state: Dictionary) -> void:
	_grid = InventoryGrid.new(type.columns, type.rows, type.capacity_kg)
	_grid.load_array(state.get("items", []))


func _fill() -> void:
	var settings := SandboxSettings.active
	var rng := RandomNumberGenerator.new()
	rng.seed = settings.seed_for(EntityId.of(self))
	for stack in get_loot().roll(rng, settings.loot_amount * stock):
		_grid.add(stack)                # what does not fit was never there
