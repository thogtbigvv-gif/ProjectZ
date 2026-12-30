class_name LoosePile
extends LootContainer
## The contents of a GroundPile. A single thing goes straight into the bag; only a heap, or
## something there is no room for, has to be looked through.


func get_action() -> String:
	return tr("ACTION_PICK_UP") if _get_single() != null else super()


## Nobody has to have searched what lies about for everybody to see.
func get_subject() -> String:
	var stack := _get_single()
	if stack == null:
		return super() if type.loot != null else tr(type.name_key)
	return tr(stack.item.name_key) + ("  x%d" % stack.count if stack.count > 1 else "")


func get_gesture(from: Vector2) -> StringName:
	return &"take" if _get_single() != null else super(from)


func get_label_point() -> Vector2:
	return global_position - Vector2(0, label_height)


func interact(by: Node2D) -> void:
	var stack := _get_single()
	if stack == null or not enabled or not by is Player:
		super(by)
		return
	interacted.emit(by)
	Sounds.play(&"pickup", global_position, by)
	get_grid().transfer(stack, (by as Player).inventory.grid)


## The only thing here, if there is room for all of it.
func _get_single() -> ItemStack:
	if type.loot != null and not is_opened():
		return null                              # a crate, still nailed up
	var stacks := get_grid().stacks
	var player := get_tree().get_first_node_in_group(&"player") as Player
	if stacks.size() != 1 or player == null or not player.inventory.grid.has_room_for(stacks[0]):
		return null
	return stacks[0]
