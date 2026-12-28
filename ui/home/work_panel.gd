class_name WorkPanel
extends ListPanel
## What can be done about the house with father's tools. See Home.get_work().


func bind(player: Player) -> void:
	super(player)
	player.toolbox_opened.connect(_open_at)


func _get_title() -> String:
	return tr("WORK_TITLE")


func _get_summary() -> Array[Condition.Line]:
	var home := Home.find(self)
	var stores := Stores.around(_player)
	var lines: Array[Condition.Line] = [Condition.Line.new(tr("WORK_INTRO"))]
	for door in home.get_outer_doors():
		if door.is_damaged():
			lines.append(Condition.Line.new(tr("WORK_BROKEN" if door.is_broken else "WORK_DAMAGED") % tr(home.get_door_name(door)), Condition.Level.DANGER if door.is_broken else Condition.Level.WARN))
	var there := PackedStringArray()
	for id: StringName in [&"wooden_plank", &"nails", &"felt", &"sheet_metal"]:
		there.append("%s %d" % [tr(ItemDatabase.get_item(id).name_key), stores.count(id)])
	lines.append(Condition.Line.new("%s %s" % [tr("WORK_THERE_IS"), ", ".join(there)]))
	return lines


func _get_entries() -> Array[Entry]:
	var stores := Stores.around(_player)
	var result: Array[Entry] = []
	for work in Home.find(self).get_work():
		var entry := Entry.new(work.id, work.title, func() -> void:
			if work.begin(_player, "TASK_BUILD"):
				close())
		entry.is_dim = not work.is_possible(stores)
		entry.action = tr("ACTION_BUILD")
		entry.lines = [Condition.Line.new(work.text)]
		if work.is_done:
			entry.lines.append(Condition.Line.new(tr("WORK_DONE")))
			entry.action = tr("WORK_DONE")
		else:
			entry.lines.append_array(get_cost_lines(work.costs, stores))
		result.append(entry)
	result.append(Entry.new("close", tr("ACTION_STEP_BACK"), close))
	return result
