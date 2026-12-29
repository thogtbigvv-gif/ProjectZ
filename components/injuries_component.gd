class_name InjuriesComponent
extends Node
## What can be seen of the survivor's wounds. It only watches: blows open them, looking after
## them puts a dressing on, and whoever is well again has none. How much he can take, and what
## heals him, is decided elsewhere.

signal changed

@export var health: HealthComponent
@export var item_use: ItemUseComponent

## Hit since he last looked after himself.
var is_open := false
## Wears a dressing. It stays on until he is well.
var is_dressed := false

var _is_treating := false

@onready var _player: Player = get_parent()


func _ready() -> void:
	health.damaged.connect(func(_amount: float, source: Node2D) -> void:
		if source != null:                  # hunger and cold leave no wounds
			restore(true, is_dressed))
	health.changed.connect(func(current: float, maximum: float) -> void:
		if current >= maximum:
			restore(false, false)
		else:
			changed.emit())
	item_use.started.connect(func(_stack: ItemStack) -> void: _is_treating = item_use.get_posture() == &"treat")
	item_use.ended.connect(func(is_completed: bool) -> void:
		if is_completed and _is_treating and health.current < health.maximum:
			restore(false, true))


func restore(open: bool, dressed: bool) -> void:
	is_open = open
	is_dressed = dressed
	changed.emit()


## The marks he bears, as sheets for OverlaySprite. Empty for none.
func get_arm_look() -> StringName:
	if is_dressed:
		return &"bandage_soaked" if is_open else &"bandage"
	return &"wound_arm" if is_open and health.current < Condition.HURT_BELOW else &""


## The leg he limps on.
func get_leg_look() -> StringName:
	return &"wound_leg" if (is_open or is_dressed) and _player.is_limping() else &""
