class_name HeldLight
extends WorldLight
## The beam of a flashlight in the survivor's hand. It is on whenever it is dark and the
## flashlight is held; putting it away is how to hide.

const BEAM := "res://assets/prototype/fx/light_beam_%s.png"

@export var player: Player
@export var inventory: InventoryComponent

var _facing := -1


func _ready() -> void:
	is_lit = false
	super()
	inventory.equipment_changed.connect(func(slot: ItemDefinition.Slot) -> void:
		if slot == ItemDefinition.Slot.HAND:
			_update())
	_update()


func _process(delta: float) -> void:
	if is_lit and player.facing != _facing:
		_facing = player.facing
		texture = load(BEAM % Facing.SUFFIXES[_facing]) as Texture2D
		_fit()
	super(delta)


func _update() -> void:
	var stack := inventory.get_equipped(ItemDefinition.Slot.HAND)
	var light := stack.item.find(LightProperties) as LightProperties if stack != null else null
	is_lit = light != null
	if light != null:
		strength = light.strength
		radius_m = light.reach
		color = light.color
