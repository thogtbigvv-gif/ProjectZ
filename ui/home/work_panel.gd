class_name WorkPanel
extends ListPanel
## What can be done about the house with father's tools. See Home.get_work().

## Home.get_exposure() below this: one has to know that somebody lives here.
const HIDDEN_BELOW := 0.55


func bind(player: Player) -> void:
	super(player)
	player.toolbox_opened.connect(_open_at)


func _get_title() -> String:
	return tr("WORK_TITLE")


func _get_summary() -> Array[Condition.Line]:
	var home := Home.find(self)
	var stores := Stores.around(_player)
	var lines := _get_state(home)
	var there := PackedStringArray()
	for id: StringName in [&"wooden_plank", &"nails", &"felt", &"sheet_metal"]:
		there.append("%s %d" % [tr(ItemDatabase.get_item(id).name_key), stores.count(id)])
	lines.append(Condition.Line.new("%s %s" % [tr("WORK_THERE_IS"), ", ".join(there)]))
	return lines


## How well the house holds, and how easily it is found.
func _get_state(home: Home) -> Array[Condition.Line]:
	var lines: Array[Condition.Line] = []
	for door in home.get_outer_doors():
		if door.is_damaged():
			var share := roundi(door.health.current / door.health.maximum * 100.0)
			lines.append(Condition.Line.new(tr("WORK_BROKEN") % tr(home.get_door_name(door)) if door.is_broken else tr("WORK_DAMAGED") % [tr(home.get_door_name(door)), maxi(share, 1)], Condition.Level.DANGER if door.is_broken else Condition.Level.WARN))
	if lines.is_empty():
		lines.append(Condition.Line.new(tr("WORK_DOORS_HOLD")))
	var windows := home.get_windows()
	var broken := windows.filter(func(window: WindowPane) -> bool: return window.is_broken).size()
	var boarded := windows.filter(func(window: WindowPane) -> bool: return window.is_boarded).size()
	lines.append(Condition.Line.new(tr("WORK_WINDOWS") % [windows.size(), boarded, broken], Condition.Level.WARN if broken > 0 else Condition.Level.FINE))
	var exposure := home.get_exposure()
	lines.append(Condition.Line.new(tr("WORK_EASY_TO_FIND" if exposure > 1.0 else "WORK_HARD_TO_FIND" if exposure < HIDDEN_BELOW else "WORK_LIKE_OTHERS"), Condition.Level.WARN if exposure > 1.0 else Condition.Level.FINE))
	return lines


func _get_entries() -> Array[Entry]:
	var stores := Stores.around(_player)
	var result: Array[Entry] = []
	for work in Home.find(self).get_work():
		var entry := Entry.new(work.id, work.title, _begin.bind(work, "TASK_BUILD"))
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
