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
	if worry >= UNSAFE_FROM:
		lines.append(Condition.Line.new(tr("WORK_SHE_IS_AFRAID"), Condition.Level.WARN))
	elif worry < 0.0:
		lines.append(Condition.Line.new(tr("WORK_SHE_FEELS_SAFE")))
	return lines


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
		things.append(_make_entry(work, stores, verb))
	return _in_sections(things)
