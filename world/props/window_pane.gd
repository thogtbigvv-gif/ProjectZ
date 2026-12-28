class_name WindowPane
extends StaticBody2D
## The glass of one ground-floor window. The wall around it is part of the building's
## tiles; when the glass breaks, those tiles are swapped for their broken version.
##
## Only blows meet this body (layer BREAKABLE). Walking into the wall is up to the tiles.

signal broken

const GLINT := Color("8199a3")

## Stable ID, written by the bakers. See EntityId.
@export var entity_id: StringName
## Where it is drawn: wall layer of the building, tile, and which edge of it ("n" or "w").
@export var layer_name: StringName
@export var cell := Vector2i.ZERO
@export var axis := "n"
## Row of the broken version in the wall atlas.
@export var broken_row := 0

var is_broken := false


func _init() -> void:
	collision_layer = CollisionLayers.BREAKABLE
	collision_mask = 0


func _ready() -> void:
	add_to_group(&"windows")


## Any blow is enough. `source` is who made the noise.
func receive_hit(_amount: float, source: Node2D) -> void:
	if is_broken:
		return
	_break()
	var towards := Iso.to_screen(Iso.direction(source.global_position, get_centre())).normalized() if source != null else Vector2.UP
	Burst.spawn(get_parent(), position + _middle(), towards, GLINT, 22)
	Sounds.play(&"glass_break", get_centre(), source)


func get_centre() -> Vector2:
	return global_position + _middle()


func save_state() -> Dictionary:
	return {broken = is_broken}


func load_state(state: Dictionary) -> void:
	if state.get("broken", false) and not is_broken:
		_break()


func _break() -> void:
	is_broken = true
	collision_layer = 0
	var building := get_parent().get_parent() as Building
	if building != null:
		Building.put_wall(building.get_node(NodePath(layer_name)) as TileMapLayer, axis, cell, broken_row)
	broken.emit()


func _middle() -> Vector2:
	return Vector2(16, 8) if axis == "n" else Vector2(-16, 8)
