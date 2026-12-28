class_name SurvivorSounds
extends Node
## Sounds of the survivor that follow from what other components report.

@export var health: HealthComponent
@export var item_use: ItemUseComponent

@onready var _body: Node2D = get_parent()


func _ready() -> void:
	health.damaged.connect(func(_amount: float, source: Node2D) -> void:
		if source != null and not health.is_dead:       # hunger hurts in silence
			_play(&"player_hurt"))
	health.died.connect(_play.bind(&"player_death"))
	item_use.started.connect(func(stack: ItemStack) -> void:
		var food := stack.item.find(ConsumableProperties) as ConsumableProperties
		var repair := stack.item.find(RepairProperties) as RepairProperties
		_play(food.use_sound if food != null else repair.use_sound))


func _play(id: StringName) -> void:
	Sounds.play(id, _body.global_position, _body)
