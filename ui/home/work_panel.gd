class_name WorkPanel
extends ListPanel
## Everything he does with his hands. At father's workbench: the house itself, see Home.get_work(),
## and what is made, mended and taken apart, see Crafting. Away from it, out of the bag, the last
## three, with less to choose from.

const HOUSE := &"house"
const MAKE := &"make"
const MEND := &"mend"
const APART := &"apart"
## Home.get_worry() from which Nomin sleeps badly in it.
const UNSAFE_FROM := 6.0
## Home.get_exposure() below this: one has to know that somebody lives here.
const HIDDEN_BELOW := 0.55
## Widths of the list and of what stands at the right on the page of the house, and what the picture
## between them gets. On a phone it takes what is left.
const HOUSE_PC := Vector2(146, 184)
const HOUSE_TOUCH := Vector2(204, 232)
const VIEW_PC := 196.0
const VIEW_TOUCH := Vector2(130, 300)
const BETWEEN := 58.0
## Pictures of the groups of upgrades, see HomeUpgrade.GROUPS. The first shows everything.
const GROUP_ICONS: Dictionary[StringName, StringName] = {&"": &"house", &"walls": &"shield", &"heat": &"warmth", &"food": &"food", &"craft": &"tool", &"family": &"child", &"yard": &"eye"}
const CHIP_PC := 20.0
const CHIP_TOUCH := 32.0
## Within a group: what can be done, what lacks material, what lacks knowledge, what lies outside, what is done.
enum Rank { POSSIBLE, MISSING, LOCKED, OUTSIDE, DONE }

var _view: HouseView
var _bars: HouseBars
var _pips: LevelPips
## One button for each group. With one of them pressed the list only has that.
var _chips: HBoxContainer
var _group: StringName = &""
## The step of each part that one has seen here last, so that a new one lights up.
var _seen: Dictionary[StringName, int] = {}


func _ready() -> void:
	_chips = HBoxContainer.new()
	super()
	_view = HouseView.new()
	_bars = HouseBars.new()
	_pips = LevelPips.new()
	_chips.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_chips.add_theme_constant_override(&"separation", 2)
	for group in GROUP_ICONS:
		var chip := Button.new()
		chip.toggle_mode = true
		chip.focus_mode = Control.FOCUS_NONE
		chip.theme_type_variation = &"PageButton"
		chip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		chip.set_meta(&"group", group)
		chip.pressed.connect(show_group.bind(group))
		chip.pressed.connect(Sounds.play_interface.bind(&"ui_click"))
		var mark := Mark.create(GROUP_ICONS[group])
		mark.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
		chip.add_child(mark)
		_chips.add_child(chip)
	_left.add_child(_chips)
	_left.move_child(_chips, _scroll.get_index())
	var row := _left.get_parent()
	row.add_child(_view)
	row.move_child(_view, _left.get_index() + 1)
	_side.add_child(_bars)
	_side.move_child(_bars, 0)
	_side.add_child(_pips)
	_side.move_child(_pips, _shown.get_index() + 1)
	_pips.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN


func bind(player: Player) -> void:
	super(player)
	player.toolbox_opened.connect(func(toolbox: Toolbox) -> void:
		if not is_open():
			_tab = HOUSE
		_open_at(toolbox))


## Wherever he is: with what is in the bag. A second time closes it.
func open_in_hand() -> void:
	if not is_open():
		_tab = MAKE
	_open_at(_player)


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed(&"craft") or event.is_echo() or _player == null or not _player.is_alive() or get_tree().paused or _player.sleep.is_active():
		return
	open_in_hand()
	get_viewport().set_input_as_handled()


## Only the upgrades of this group, or all of them: empty, or the same once more.
func show_group(group: StringName) -> void:
	_group = group if group != _group else &""
	_chosen = ""
	_scroll.scroll_vertical = 0
	_refresh()


func get_group() -> StringName:
	return _group


func close() -> void:
	super()
	_view.leave()
	var home := Home.find(self) if is_inside_tree() else null
	if home != null and not home.site.is_revealing():
		home.site.clear()


func _begin(work: Work, verb_key: String) -> void:
	super(work, verb_key)
	if work.upgrade != null and _player.task.is_busy():
		Home.find(self).site.accompany(work.upgrade, _player.task)


func _see_result() -> bool:
	var home := Home.find(self)
	while home != null and is_instance_valid(home) and home.site.is_revealing():
		await get_tree().process_frame
		if not is_instance_valid(_player) or not _player.is_alive() or not _player.get_wanted_move().is_zero_approx():
			return false
	return true


func _get_widths() -> Vector2:
	return super() if _tab != HOUSE else HOUSE_TOUCH if _touch else HOUSE_PC


func _refresh() -> void:
	_chips.visible = _tab == HOUSE and _is_at_bench()
	for chip: Button in _chips.get_children():
		var is_shown: bool = chip.get_meta(&"group") == _group
		chip.custom_minimum_size.y = CHIP_TOUCH if _touch else CHIP_PC
		chip.tooltip_text = _get_group_title(chip.get_meta(&"group"))
		chip.set_pressed_no_signal(is_shown)
		(chip.get_child(0) as Mark).color = Color.WHITE if is_shown else UiStyle.DIM
	super()
	if not is_instance_valid(_thing):
		return
	_view.visible = _tab == HOUSE
	if not _view.visible:
		return
	_view.custom_minimum_size.x = clampf(_safe.size.x - _get_widths().x - _get_widths().y - BETWEEN, VIEW_TOUCH.x, VIEW_TOUCH.y) if _touch else VIEW_PC
	_look.call_deferred()                   # once it knows how large it is


## Shows what is chosen where it stands or will stand, or the whole house.
func _look() -> void:
	var home := Home.find(self)
	if home == null or not is_open() or not _view.visible:
		return
	var upgrade := _get_chosen_upgrade()
	if upgrade != null:
		home.site.preview(upgrade)
	else:
		home.site.clear()
	_view.look_at_area(home.site.get_area())


func _get_chosen_upgrade() -> HomeUpgrade:
	return Home.find_upgrade(StringName(_chosen.trim_prefix("build_"))) if _tab == HOUSE and _chosen.begins_with("build_") else null


func _show_side() -> void:
	super()
	var upgrade := _get_chosen_upgrade()
	_bars.visible = _tab == HOUSE and _find(_chosen) == null
	_pips.visible = upgrade != null and upgrade.levels > 1
	if _bars.visible:
		_bars.show_home(Home.find(self), _get_widths().y)
	if _pips.visible:
		var level := Home.find(self).get_level(upgrade.id)
		_pips.show_level(level, upgrade.levels, 0.0)
		if level > _seen.get(upgrade.id, level):
			_pips.celebrate(_seen[upgrade.id])
		_seen[upgrade.id] = level


func _is_at_bench() -> bool:
	return _thing is Toolbox


func _get_title() -> String:
	return tr("WORK_TITLE" if _tab == HOUSE else "CRAFT_TITLE")


func _get_pages() -> Dictionary[StringName, String]:
	var pages: Dictionary[StringName, String] = {}
	if _is_at_bench():
		pages[HOUSE] = tr("PAGE_HOUSE")
	pages[MAKE] = tr("PAGE_MAKE")
	pages[MEND] = tr("PAGE_MEND")
	pages[APART] = tr("PAGE_APART")
	return pages


func _get_summary() -> Array[Condition.Line]:
	match _tab:
		MAKE: return _get_craft()
		MEND: return [Condition.Line.new(tr("MEND_NOTHING" if _entries.is_empty() else "MEND_SUMMARY"))]
		APART: return [Condition.Line.new(tr("APART_NOTHING" if _entries.is_empty() else "APART_SUMMARY"))]
	var lines := _get_state(Home.find(self))
	lines.append(_get_material([&"wooden_plank", &"nails", &"felt", &"sheet_metal"]))
	return lines


## How good he is at it, and what there is to do it with.
func _get_craft() -> Array[Condition.Line]:
	var lines: Array[Condition.Line] = [Condition.Line.new(tr("CRAFT_LEVEL") % [_player.skills.get_level(&"craft"), Skill.POINTS.size()]),
		Condition.Line.new(tr("CRAFT_QUALITY") % roundi(Crafting.get_quality(_player) * 100.0)),
		_get_material([&"rag", &"wire", &"nails", &"felt", &"sheet_metal", &"firewood", &"hare_pelt"])]
	if not _is_at_bench():
		lines.append(Condition.Line.new(tr("CRAFT_AT_BENCH")))
	return lines


func _get_material(ids: Array[StringName]) -> Condition.Line:
	var stores := Stores.around(_player)
	var there := PackedStringArray()
	for id in ids:
		there.append("%s %d" % [tr(ItemDatabase.get_item(id).name_key), stores.count(id)])
	return Condition.Line.new("%s %s" % [tr("WORK_THERE_IS"), ", ".join(there)])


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
	var worry := home.get_worry()
	if home.has(HomePower.ID):
		lines.append(Condition.Line.new(home.power.describe(), Condition.Level.FINE if home.power.is_on else Condition.Level.WARN))
	if worry >= UNSAFE_FROM:
		lines.append(Condition.Line.new(tr("WORK_SHE_IS_AFRAID"), Condition.Level.WARN))
	elif worry < 0.0:
		lines.append(Condition.Line.new(tr("WORK_SHE_FEELS_SAFE")))
	return lines


## What it is good for, in one or two sentences.
func _get_use(work: Work) -> Array[Condition.Line]:
	var wanted := mini(Home.find(self).get_level(work.upgrade.id) + 1, work.upgrade.levels)
	return [Condition.Line.new(tr(work.upgrade.get_use_key(wanted)))]


## What else of the house it works together with, and whether that is there.
func _get_company(upgrade: HomeUpgrade) -> Array[Condition.Line]:
	var lines: Array[Condition.Line] = []
	var home := Home.find(self)
	if not upgrade.works_with.is_empty():
		lines.append(Condition.Line.new(tr("WORKS_WITH")))
	for id in upgrade.works_with:
		var other := Home.find_upgrade(id)
		var level := home.get_level(id)
		lines.append(Condition.Line.new(tr(other.get_name_key(maxi(level, 1))), Condition.Level.FINE, &"check" if level > 0 else &"missing"))
	return lines


## What the house has now of everything that changes, and what it will have.
func _get_gains(work: Work) -> Array[Condition.Line]:
	var lines: Array[Condition.Line] = []
	var home := Home.find(self)
	var level := home.get_level(work.upgrade.id)
	var step := work.upgrade.get_step(level + 1)
	if step.stove != null:
		var now := home.get_stove().type
		for pair: Array in [["HOUSE_HEAT", now.room_warmth, step.stove.room_warmth], ["HOUSE_WOOD", 1.0 / now.burn_rate, 1.0 / step.stove.burn_rate]]:
			var usual: float = Home.USUAL_STOVE.room_warmth if pair[0] == "HOUSE_HEAT" else 1.0 / Home.USUAL_STOVE.burn_rate
			lines.append(_make_gain(pair[0], HouseBars.write(&"share", pair[1] / usual), HouseBars.write(&"share", pair[2] / usual), work.is_done))
	for effect in step.effects:
		if effect == &"dim" or effect in [&"current", &"water"] and work.is_done:
			continue
		var all := home.get_value(effect)
		var after := all - home.get_effect(work.upgrade, effect) + step.effects[effect]
		if effect in [&"hidden", &"warmth", &"calm"]:
			all = _measure(home, effect, 0.0)
			after = _measure(home, effect, 0.0 if work.is_done else step.effects[effect], work.upgrade)
		if work.is_done or not is_equal_approx(all, after):
			lines.append(_make_gain("HOUSE_" + String(effect).to_upper(), HouseBars.write(effect, all), HouseBars.write(effect, after), work.is_done))
	return lines


## These are not simply added up, or not understood as what they are.
func _measure(home: Home, effect: StringName, new_value: float, upgrade: HomeUpgrade = null) -> float:
	var had := home.get_effect(upgrade, effect) if upgrade != null else 0.0
	if upgrade != null and new_value == 0.0:
		new_value = had
	if effect == &"warmth":
		return HouseBars.get_warm_hours(home, new_value - had)
	if effect == &"calm":
		return minf(new_value - had - home.get_worry(), Home.MOST_CALM)
	return home.get_exposure() * (1.0 - new_value) / (1.0 - had)


func _make_gain(key: String, now: String, after: String, is_done: bool) -> Condition.Line:
	var line := Condition.Line.new(tr(key), Condition.Level.FINE, &"", now if is_done else "%s › %s" % [now, after])
	line.is_gain = true
	return line


func _get_entries() -> Array[Entry]:
	var stores := Stores.around(_player)
	var works: Array[Work] = []
	var verb := "TASK_BUILD"
	match _tab:
		HOUSE:
			works = Home.find(self).get_work()
		MAKE:
			works = Crafting.get_making(_player, _is_at_bench())
			verb = "TASK_MAKE"
		MEND:
			works = Crafting.get_mending(_player)
			verb = "TASK_MEND"
		APART:
			works = Crafting.get_taking_apart(_player)
			verb = "TASK_TAKE_APART"
	var things: Array[Entry] = []
	for work in works:
		var entry := _make_entry(work, stores, verb)
		if work.upgrade != null:                # what it does, brings and costs, then how it looks
			var words: Condition.Line = entry.lines.pop_front()
			entry.lines = _get_use(work) + _get_gains(work) + entry.lines + _get_company(work.upgrade) + ([words] as Array[Condition.Line])
		things.append(entry)
	return _in_groups(works, things) if _tab == HOUSE else _in_sections(things)


## Repairs first, they do not wait. Then what belongs together, each with how much of it is there.
func _in_groups(works: Array[Work], entries: Array[Entry]) -> Array[Entry]:
	var result: Array[Entry] = []
	for i in works.size():
		if works[i].upgrade == null and _group.is_empty():
			entries[i].section = tr("GROUP_REPAIRS")
			result.append(entries[i])
	for group in HomeUpgrade.GROUPS:
		if not _group.is_empty() and group != _group:
			continue
		for rank: Rank in Rank.values():
			for i in works.size():
				if works[i].upgrade != null and works[i].upgrade.group == group and _get_rank(works[i], entries[i]) == rank:
					entries[i].section = _get_group_title(group)
					result.append(entries[i])
	return result


func _get_rank(work: Work, entry: Entry) -> Rank:
	if work.is_done:
		return Rank.DONE
	if work.is_out_of_reach:
		return Rank.OUTSIDE
	if not entry.is_dim:
		return Rank.POSSIBLE
	return Rank.LOCKED if work.needs.any(func(need: Work.Need) -> bool: return not need.is_met) else Rank.MISSING


## "Warmth and water  5/9"
func _get_group_title(group: StringName) -> String:
	var home := Home.find(self)
	var built := 0
	var all := 0
	for upgrade in Home.get_upgrades():
		if group.is_empty() or upgrade.group == group:
			built += home.get_level(upgrade.id) if home != null else 0
			all += upgrade.levels
	return "%s  %d/%d" % [tr("GROUP_" + String(group).to_upper() if not group.is_empty() else "GROUP_ALL"), built, all]
