class_name PowerBox
extends Interactable
## The batteries of the house in their rack. One sees how much is in them, and can put in another one.


func _init() -> void:
	super()
	gesture = &"take"
	label_height = 44.0


func get_action() -> String:
	return tr("ACTION_ADD_BATTERY" if not _find_spare().is_empty() else "ACTION_LOOK_AT")


func get_subject() -> String:
	var power := _find_power()
	return tr("POWER_SHARE") % roundi(power.get_share() * 100.0) if power != null else ""


func interact(by: Node2D) -> void:
	super(by)
	var player := by as Player
	var power := _find_power()
	if not enabled or player == null or power == null:
		return
	var spare := _find_spare()
	if not spare.is_empty() and Stores.around(player).take(spare):
		power.add_spare(spare)
		Sounds.play(&"switch", global_position, player, 0.0)
	player.spoke.emit("%s %s" % [tr("POWER_SHARE") % roundi(power.get_share() * 100.0) + ".", power.describe()])


func _find_spare() -> StringName:
	var power := _find_power()
	var player := get_tree().get_first_node_in_group(&"player") as Player
	return power.find_spare(Stores.around(player)) if power != null and player != null else &""


func _find_power() -> HomePower:
	var home := Home.find(self)
	return home.power if home != null else null
