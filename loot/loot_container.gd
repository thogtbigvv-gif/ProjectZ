class_name LootContainer
extends Interactable
## Something with items in it: furniture, a corpse, a pile on the ground. The contents
## are decided when it is opened for the first time, from the world seed and its ID,
## so an untouched container costs nothing and need not be saved.

const NOISE_RADIUS := 2.5

@export var type: LootContainerType

var _grid: InventoryGrid


func _ready() -> void:
	add_to_group(&"containers")


func interact(by: Node2D) -> void:
	super(by)
	if enabled and by is Player:
		NoiseBus.emit_noise(global_position, NOISE_RADIUS, by)
		(by as Player).container_opened.emit(self)


func get_prompt() -> String:
	var title := tr(type.name_key)
	return "%s (%s)" % [title, tr("CONTAINER_EMPTY")] if _grid != null and _grid.is_empty() else title


func get_grid() -> InventoryGrid:
	if _grid == null:
		_grid = InventoryGrid.new(type.columns, type.rows, type.capacity_kg)
		if type.loot != null:
			_fill()
	return _grid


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
	for stack in type.loot.roll(rng, settings.loot_amount):
		_grid.add(stack)                # what does not fit was never there
