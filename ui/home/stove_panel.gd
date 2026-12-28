class_name StovePanel
extends ListPanel
## Everything one does at the family's stove: wood, fire and food. Uses what is in the bag
## and in the cupboards.

const WARM := 14.0
const COLD := 6.0


func bind(player: Player) -> void:
	super(player)
	player.stove_opened.connect(_open_at)


func _get_title() -> String:
	return tr("HEAT_HOME_STOVE")


func _get_summary() -> Array[Condition.Line]:
	var stove := _thing as HomeStove
	var home := Home.find(self)
	var lines: Array[Condition.Line] = []
	if stove.is_burning:
		var hours := stove.get_minutes_left() / 60.0
		var end := GameClock.find(self).minutes + stove.get_minutes_left()
		lines.append(Condition.Line.new(tr("STOVE_BURNS") % [Condition.get_duration_text(hours), "%02d:%02d" % [int(end / 60.0) % 24, int(end) % 60]], Condition.Level.WARN if hours < 1.0 else Condition.Level.FINE))
	else:
		lines.append(Condition.Line.new(tr("STOVE_IS_OUT") if stove.fuel_minutes <= 0.0 else tr("STOVE_IS_LAID"), Condition.Level.COLD))
	if home != null:
		var degrees := home.get_temperature()
		lines.append(Condition.Line.new("%s %s" % [tr("STOVE_ROOM") % roundi(degrees), tr("STOVE_ROOM_WARM" if degrees >= WARM else "STOVE_ROOM_COOL" if degrees >= COLD else "STOVE_ROOM_COLD")],
				Condition.Level.FINE if degrees >= WARM else Condition.Level.COLD))
	lines.append(Condition.Line.new(tr("STOVE_WOOD_LEFT") % Stores.around(_player).count(&"firewood")))
	return lines


func _get_entries() -> Array[Entry]:
	var stove := _thing as HomeStove
	var stores := Stores.around(_player)
	var result: Array[Entry] = []
	if not stove.is_burning and stove.fuel_minutes > 0.0:
		result.append(Entry.new("light", tr("ACTION_LIGHT"), func() -> void:
			if not stove.light(Stores.around(_player), _player):
				Sounds.play_interface(&"ui_refuse")
				_player.noticed.emit("HEAT_NO_LIGHTER")))
	for stack in HomeStove.get_fuels(stores):
		var item := stack.item
		var entry := Entry.new("fuel_" + item.id, "%s  %d" % [tr("ACTION_ADD_FUEL") % tr(item.name_key), stores.count(item.id)], func() -> void:
			if not stove.feed(item, Stores.around(_player), _player):
				Sounds.play_interface(&"ui_refuse")
				_player.noticed.emit("STOVE_FULL"))
		entry.is_dim = not stove.has_room()
		if item.id == &"firewood" or item.find(WeaponProperties) == null:      # nobody burns planks by mistake
			result.append(entry)
	for work in stove.get_cooking(_player):
		var entry := Entry.new(work.id, work.title, func() -> void:
			if work.begin(_player, "TASK_COOK"):
				close())
		entry.icon = work.icon
		entry.is_dim = not work.is_possible(stores)
		entry.action = tr("ACTION_COOK")
		entry.lines = [Condition.Line.new(work.text)] as Array[Condition.Line] + get_cost_lines(work.costs, stores)
		if not work.problem.is_empty():
			entry.lines.append(Condition.Line.new(work.problem, Condition.Level.WARN))
		result.append(entry)
	result.append(Entry.new("close", tr("ACTION_STEP_BACK"), close))
	return result
