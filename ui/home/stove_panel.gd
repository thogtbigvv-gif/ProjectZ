class_name StovePanel
extends ListPanel
## Everything one does at the family's stove: wood, fire and food. Uses what is in the bag
## and in the cupboards.

## Minutes: until morning means that there is still a fire when he gets up.
const STILL_BURNING := 15.0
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
	var night := _get_night_line(stove)
	if night != null:
		lines.insert(1, night)
	if stove.needs_sweeping():
		lines.append(Condition.Line.new(tr("STOVE_SOOTY"), Condition.Level.WARN))
	var stores := Stores.around(_player)
	lines.append(Condition.Line.new(tr("STOVE_WOOD_LEFT") % [stores.count(&"firewood"), Condition.get_duration_text(stove.get_fuel_hours(stores))]))
	return lines


## In the evening: whether they can sleep until morning, and what is missing. Null by day.
func _get_night_line(stove: HomeStove) -> Condition.Line:
	if not _player.sleep.is_night() or stove.fuel_minutes <= 0.0:
		return null
	var missing := (_player.sleep.get_minutes_until_morning() + STILL_BURNING - stove.get_minutes_left()) * stove.type.burn_rate
	if missing <= 0.0:
		return Condition.Line.new(tr("STOVE_UNTIL_MORNING"))
	var log_minutes := (ItemDatabase.get_item(&"firewood").find(FuelProperties) as FuelProperties).minutes
	return Condition.Line.new(tr("STOVE_NOT_UNTIL_MORNING") % ceili(missing / log_minutes), Condition.Level.WARN)


func _get_entries() -> Array[Entry]:
	var stove := _thing as HomeStove
	var stores := Stores.around(_player)
	var result: Array[Entry] = []
	if not stove.is_burning and stove.fuel_minutes > 0.0:
		var light := Entry.new("light", tr("ACTION_LIGHT"), func() -> void:
			if not stove.light(Stores.around(_player), _player):
				Sounds.play_interface(&"ui_refuse")
				_player.noticed.emit("HEAT_NO_LIGHTER"))
		light.section = tr("LIST_FIRE")
		result.append(light)
	for stack in HomeStove.get_fuels(stores):
		var item := stack.item
		var hours := (item.find(FuelProperties) as FuelProperties).minutes / stove.type.burn_rate / 60.0
		var entry := Entry.new("fuel_" + item.id, tr("ACTION_ADD_FUEL") % tr(item.name_key), func() -> void:
			if not stove.feed(item, Stores.around(_player), _player):
				Sounds.play_interface(&"ui_refuse")
				_player.noticed.emit("STOVE_FULL"))
		entry.is_dim = not stove.has_room()
		entry.aside = "+" + Condition.get_time_text(hours)
		entry.note = tr("STOVE_FULL") if entry.is_dim else tr("COST_THERE") % stores.count(item.id)
		entry.section = tr("LIST_FIRE")
		if item.id == &"firewood" or item.find(WeaponProperties) == null:      # nobody burns planks by mistake
			result.append(entry)
	var dishes: Array[Entry] = []
	for work in stove.get_heating(_player) + stove.get_cooking(_player):
		dishes.append(_make_entry(work, stores, "TASK_COOK"))
	result.append_array(_in_sections(dishes))
	return result
