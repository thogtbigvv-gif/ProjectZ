class_name WaterBarrel
extends Interactable
## The barrel or the tank in the kitchen. One thing at a time, whatever makes sense now: pour in the
## snow one has brought, fill the empty bottles, or drink. See HomeWater.

## Whoever has less than this drinks before he does anything else here.
const THIRSTY_BELOW := 60.0
const ITEM := &"water_bottle"

enum Chore { NONE, POUR, FILL, DRINK }


func _init() -> void:
	super()
	gesture = &"take"
	label_height = 40.0


func get_chore(player: Player) -> Chore:
	var tank := _find_water()
	if tank == null or player == null:
		return Chore.NONE
	var stores := Stores.around(player)
	var is_thirsty := player.needs.hydration < THIRSTY_BELOW
	if is_thirsty and tank.get_bottles() > 0:
		return Chore.DRINK
	if stores.count(&"snow_bottle") > 0 and tank.get_free() >= 1.0:
		return Chore.POUR
	if stores.count(&"empty_bottle") > 0 and tank.get_bottles() > 0:
		return Chore.FILL
	return Chore.NONE


func get_action() -> String:
	match get_chore(get_tree().get_first_node_in_group(&"player") as Player):
		Chore.POUR: return tr("ACTION_POUR_SNOW")
		Chore.FILL: return tr("ACTION_FILL_BOTTLES")
		Chore.DRINK: return tr("ACTION_DRINK")
	return ""


func get_subject() -> String:
	var tank := _find_water()
	if tank == null:
		return ""
	var text := tr("WATER_THERE") % [tank.get_bottles(), roundi(tank.get_room())]
	if tank.snow >= 0.5:
		text += "  " + tr("WATER_MELTING" if tank.get_pace() > 0.0 else "WATER_FROZEN") % roundi(tank.snow)
	return text


func get_refusal() -> String:
	var tank := _find_water()
	return "NOTICE_WATER_NO_BOTTLES" if tank != null and tank.get_bottles() > 0 else "NOTICE_WATER_EMPTY"


func interact(by: Node2D) -> void:
	super(by)
	var player := by as Player
	if not enabled or player == null:
		return
	var tank := _find_water()
	var stores := Stores.around(player)
	match get_chore(player):
		Chore.POUR:
			for _i in mini(stores.count(&"snow_bottle"), floori(tank.get_free() + 0.001)):
				stores.take(&"snow_bottle")
				tank.add_snow(1.0)
				_hand_over(&"empty_bottle", player)
			Sounds.play(&"step_snow", global_position, player)
		Chore.FILL:
			for _i in mini(stores.count(&"empty_bottle"), tank.get_bottles()):
				tank.draw(1.0)
				stores.take(&"empty_bottle")
				_hand_over(ITEM, player)
			Sounds.play(&"drink", global_position, player)
		Chore.DRINK:
			tank.draw(1.0)
			player.needs.consume(ItemDatabase.get_item(ITEM).find(ConsumableProperties) as ConsumableProperties)
			Sounds.play(&"drink", global_position, player)


func _hand_over(id: StringName, player: Player) -> void:
	var stack := ItemDatabase.make(id)
	if not Stores.around(player).put(stack):
		player.item_use.left_over.emit(stack)


func _find_water() -> HomeWater:
	var home := Home.find(self)
	return home.water if home != null else null
