class_name NeedGauges
extends HBoxContainer
## Food, water, warmth and rest side by side, and health where nothing else shows it.

@export var shows_health := false

@onready var _health: StatBar = $Health
@onready var _satiety: StatBar = $Satiety
@onready var _hydration: StatBar = $Hydration
@onready var _warmth: StatBar = $Warmth
@onready var _rest: StatBar = $Rest


func _ready() -> void:
	_health.visible = shows_health


## Shows everything as it is, without what was just lost or gained.
func reset(player: Player) -> void:
	_health.reset(player.health.current / player.health.maximum)
	_satiety.reset(player.needs.satiety / NeedsComponent.MAXIMUM)
	_hydration.reset(player.needs.hydration / NeedsComponent.MAXIMUM)
	_warmth.reset(player.body_temperature.get_ratio())
	_rest.reset(player.rest.value / RestComponent.MAXIMUM)
	show_state(player)


func show_state(player: Player) -> void:
	var body := player.body_temperature
	_health.set_value(player.health.current, player.health.maximum)
	_health.level = Condition.of_health(player)
	_satiety.set_value(player.needs.satiety, NeedsComponent.MAXIMUM)
	_satiety.level = Condition.of_need(player, player.needs.satiety)
	_hydration.set_value(player.needs.hydration, NeedsComponent.MAXIMUM)
	_hydration.level = Condition.of_need(player, player.needs.hydration)
	_rest.set_value(player.rest.value, RestComponent.MAXIMUM)
	_rest.level = Condition.of_rest(player)
	# Turns blue as soon as the body loses warmth, long before that does any harm.
	_warmth.set_value(body.get_ratio(), 1.0)
	_warmth.level = maxi(Condition.of_warmth(player), Condition.Level.COLD if body.deficit > 0.0 else Condition.Level.FINE) as Condition.Level
	_warmth.trend = -1 if body.deficit > 0.0 else 1 if body.get_ratio() < 1.0 else 0


## Shows what eating, drinking or applying `item` would lead to. Null for nothing.
func preview(player: Player, item: ConsumableProperties) -> void:
	_health.preview = _after(player.health.current, player.health.maximum, item.health if item != null else 0.0)
	_satiety.preview = _after(player.needs.satiety, NeedsComponent.MAXIMUM, item.satiety if item != null else 0.0)
	_hydration.preview = _after(player.needs.hydration, NeedsComponent.MAXIMUM, item.hydration if item != null else 0.0)
	_warmth.preview = _after(player.body_temperature.get_ratio() * 100.0, 100.0, item.warmth if item != null else 0.0)
	_rest.preview = _after(player.rest.value, RestComponent.MAXIMUM, item.rest if item != null else 0.0)


func _after(value: float, maximum: float, change: float) -> float:
	return clampf((value + change) / maximum, 0.0, 1.0) if change != 0.0 else -1.0
