class_name SurvivorSounds
extends Node
## Sounds of the survivor that follow from what other components report.

@export var health: HealthComponent
@export var item_use: ItemUseComponent
@export var body_temperature: BodyTemperatureComponent
## Seconds between two shivers while cold.
@export var shiver_gap := 9.0

var _shiver_left := 0.0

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


func _process(delta: float) -> void:
	_shiver_left -= delta
	if _shiver_left <= 0.0 and body_temperature.stage >= BodyTemperatureComponent.Stage.COLD and not health.is_dead:
		_shiver_left = shiver_gap * randf_range(0.7, 1.3)
		_play(&"shiver")


func _play(id: StringName) -> void:
	Sounds.play(id, _body.global_position, _body)
