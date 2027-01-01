class_name Breakable
extends Node
## Furniture that gives firewood when it is smashed, or metal if it is a machine or a shelf of steel.
## Costs strength and the edge of
## the weapon, makes noise with every blow, and the bed or the cupboard is gone for good.
## Child of the prop it belongs to; blows find it through MeleeComponent.

signal broken

## Tools that do less than this to a door are not up to it: nobody ruins a knife on a table.
const LEAST_DAMAGE := 5.0
## What an axe does to a door.
const AXE_DAMAGE := 40.0
const SPLINTERS := Color("8a6d52")
const SPARKS := Color("c9b98a")

## Same scale as the health of doors and the `door_damage` of weapons.
@export var toughness := 80.0
## Item ID -> number of pieces.
@export var yields: Dictionary[StringName, int] = {}
## Steel: louder, and sparks instead of splinters.
@export var is_metal := false
## A living tree: everything else than an edge only takes off bark.
@export var needs_axe := false

var damage := 0.0
var is_broken := false

@onready var _prop: Prop = get_parent()


func _ready() -> void:
	add_to_group(&"furniture")


func receive_hit(amount: float, source: Node2D) -> void:
	if is_broken:
		return
	damage += amount
	var towards := Iso.to_screen(Iso.direction(_prop.global_position, source.global_position)).normalized()
	Burst.spawn(_prop.get_parent(), _prop.position, towards, SPARKS if is_metal else SPLINTERS, 18 if damage >= toughness else 7)
	if damage >= toughness:
		_spill(source.global_position)
		_break()
		Sounds.play(&"door_break_steel" if is_metal else &"door_break_wood", _prop.global_position, source)
		broken.emit()
		return
	Sounds.play(&"door_hit_steel" if is_metal else &"door_hit_wood", _prop.global_position, source)
	var visual := _prop.get_node(^"Visual") as Node2D
	var shake := create_tween()
	for x: float in [1.5, -1.0, 0.0]:
		shake.tween_property(visual, "position:x", x, 0.04)


func save_state() -> Dictionary:
	return {broken = is_broken, damage = snappedf(damage, 0.01)}


func load_state(state: Dictionary) -> void:
	damage = state.get("damage", 0.0)
	if state.get("broken", false) and not is_broken:
		_break()


## The wood, and whatever was inside, ends up at the feet of whoever did it.
func _spill(at: Vector2) -> void:
	var drops := ItemDrops.find(self)
	if drops == null:
		return
	var container := _prop.get_node_or_null(^"Container") as LootContainer
	if container != null:
		var grid := container.get_grid()
		for stack: ItemStack in grid.stacks.duplicate():
			grid.remove(stack)
			drops.drop(stack, at)
	for id in yields:
		for _i in yields[id]:                    # one by one: planks do not stack
			drops.drop(ItemDatabase.make(id), at)


func _break() -> void:
	is_broken = true
	_prop.collision_layer = 0
	_prop.set_physics_process(false)             # nothing left that could hide the player
	(_prop.get_node(^"Visual") as CanvasItem).hide()
	var shadow := _prop.get_node_or_null(^"Shadow") as CanvasItem
	if shadow != null:
		shadow.hide()
	(_prop.get_node(^"Debris") as CanvasItem).show()
	for child in _prop.get_children():
		if child is Interactable:
			(child as Interactable).enabled = false
