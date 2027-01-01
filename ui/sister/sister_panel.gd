class_name SisterPanel
extends ListPanel
## Nomin: how she is, and what her brother can do for her. See SisterCare for what it does.

## He wants to play with her.
signal race_wanted(sister: Sister)

enum Page { MAIN, GIVE, TOGETHER, ASK }

const PICTURES := "res://assets/prototype/ui/together/%s.png"

const BARS: Array[Array] = [["satiety", "HER_NEED_FOOD", &"hungry"], ["warmth", "HER_NEED_WARMTH", &"cold"], ["energy", "HER_NEED_SLEEP", &"tired"],
	["joy", "HER_NEED_JOY", &"sad"], ["calm", "HER_NEED_CALM", &"afraid"], ["health", "HER_NEED_HEALTH", &"weak"], ["bond", "HER_NEED_TRUST", &""]]

var _page := Page.MAIN
var _care: SisterCare
var _bars: Array[StatBar] = []
var _most_lines := 3
var _labels: Array[Label] = []
var _grid: GridContainer
var _face: SisterFace


func _ready() -> void:
	super()
	_grid = GridContainer.new()
	_grid.columns = 2
	_grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_grid.add_theme_constant_override(&"h_separation", 8)
	_grid.add_theme_constant_override(&"v_separation", 4)
	for info in BARS:
		var label := Label.new()
		label.text = info[1]
		_grid.add_child(label)
		_labels.append(label)
		var bar := StatBar.new()
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_grid.add_child(bar)
		_bars.append(bar)
	_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var top := HBoxContainer.new()
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_theme_constant_override(&"separation", 8)
	_face = SisterFace.new()
	top.add_child(_face)
	top.add_child(_grid)
	_side.add_child(top)
	_side.move_child(top, 0)
	_head.went_back.connect(func() -> void:
		_turn_to(Page.MAIN)
		_refresh())


func bind(player: Player) -> void:
	super(player)
	player.sister_addressed.connect(func(sister: Sister) -> void: open(sister))


func open(sister: Sister) -> void:
	_care = SisterCare.new(sister, _player)
	_page = Page.MAIN
	sister.mind.hold()
	_open_at(sister)


func set_touch(enabled: bool) -> void:
	_most_lines = 2 if enabled else 3            # less room; the bars show all of it anyway
	_grid.add_theme_constant_override(&"v_separation", 3 if enabled else 4)
	for bar in _bars:
		bar.custom_minimum_size = Vector2(90, 7) if enabled else Vector2(60, 5)
	_face.set_size_factor(2 if enabled else 1)
	super(enabled)


func _get_title() -> String:
	return tr({Page.MAIN: "HER_NAME", Page.GIVE: "HER_GIVE", Page.TOGETHER: "HER_WITH", Page.ASK: "HER_ASK"}[_page])


func _get_summary() -> Array[Condition.Line]:
	var sister := _thing as Sister
	return [Condition.Line.new(SisterReport.get_doing(sister), Condition.Level.FINE)] as Array[Condition.Line] + SisterReport.get_lines(sister).slice(0, _most_lines)


func _refresh() -> void:
	super()
	_head.show_back(_page != Page.MAIN)
	var sister := _thing as Sister if is_instance_valid(_thing) else null
	if sister == null:
		return
	_face.expression = SisterReport.get_expression(sister)
	for i in BARS.size():
		_bars[i].level = sister.needs.get_level(BARS[i][2])
		_labels[i].modulate = UiStyle.DIM if _bars[i].level == Condition.Level.FINE else UiStyle.color_of(_bars[i].level)
		var value: float = 100.0 - sister.needs.fear if BARS[i][0] == "calm" else sister.needs.get(BARS[i][0])
		if is_open():
			_bars[i].set_value(value, SisterNeeds.MAXIMUM)
		else:
			_bars[i].reset(value / SisterNeeds.MAXIMUM)


func _get_entries() -> Array[Entry]:
	match _page:
		Page.GIVE:
			return _get_presents()
		Page.TOGETHER:
			return _with_pictures(_get_pastimes())
		Page.ASK:
			return _with_pictures(_get_requests())
	return _with_pictures(_get_main())


func _get_main() -> Array[Entry]:
	var sister := _thing as Sister
	var result: Array[Entry] = []
	if sister.needs.is_asleep:
		result.append(Entry.new("tuck_in", tr("HER_DO_TUCK_IN"), func() -> void:
			_care.tuck_in()
			close()))
		result.append(Entry.new("wake", tr("HER_DO_WAKE"), func() -> void:
			sister.mind.interrupt()
			sister.mind.hold()))
		result.append(Entry.new("close", tr("HER_DO_LET_SLEEP"), close))
		return result
	result.append(Entry.new("talk", tr("HER_DO_TALK"), func() -> void:
		close()
		_care.talk()))
	result.append(Entry.new("comfort", tr("HER_DO_COMFORT"), func() -> void:
		_care.comfort()
		close()))
	result.append(Entry.new("give", tr("HER_GIVE"), _turn_to.bind(Page.GIVE)))
	result.append(Entry.new("together", tr("HER_WITH"), _turn_to.bind(Page.TOGETHER)))
	result.append(Entry.new("ask", tr("HER_ASK"), _turn_to.bind(Page.ASK)))
	return result


func _get_pastimes() -> Array[Entry]:
	var sister := _thing as Sister
	var result: Array[Entry] = []
	result.append(Entry.new("sit", tr("HER_DO_TOGETHER"), func() -> void:
		_care.sit_together()
		close()))
	result.append(Entry.new("story", tr("HER_DO_STORY"), func() -> void:
		close()
		_care.read_story()))
	result.append(_needs_thing(Entry.new("draw", tr("HER_DO_DRAW_WITH"), func() -> void:
		_care.draw_together()
		close()), &"crayons", "HER_ABOUT_DRAW", "HER_NO_CRAYONS"))
	result.append(_needs_thing(Entry.new("race", tr("HER_DO_RACE"), func() -> void:
		close()
		race_wanted.emit(sister)), &"shagai", "HER_ABOUT_RACE", "HER_NO_SHAGAI"))
	return result


## Without `thing` it stays in the list and says what is missing.
func _needs_thing(entry: Entry, thing: StringName, about: String, refusal: String) -> Entry:
	if not _care.has_thing(thing):
		entry.is_dim = true
		entry.note = tr(refusal)
		entry.refusal = entry.note
		entry.action = entry.text
		entry.lines = [Condition.Line.new(tr(about))]
	return entry


## The picture is named after the entry.
func _with_pictures(entries: Array[Entry]) -> Array[Entry]:
	for entry in entries:
		var path := PICTURES % entry.id.trim_prefix("ask_")
		if ResourceLoader.exists(path):
			entry.icon = load(path)
	return entries


func _get_presents() -> Array[Entry]:
	var result: Array[Entry] = []
	var stores := Stores.around(_player)
	for stack in _care.get_presents():
		var item := stack.item
		var number := stores.count(item.id)
		var entry := Entry.new("give_" + item.id, tr(item.name_key) + ("  %d" % number if number > 1 else ""), func() -> void:
			_care.give(item)
			close())
		entry.icon = item.icon
		entry.action = tr("HER_DO_GIVE")
		entry.lines = _describe(item)
		result.append(entry)
	if result.is_empty():
		var nothing := Entry.new("nothing", tr("HER_GIVE_NOTHING"), func() -> void: pass)
		nothing.is_dim = true
		result.append(nothing)
	return result


func _describe(item: ItemDefinition) -> Array[Condition.Line]:
	var gift := item.find(GiftProperties) as GiftProperties
	if gift != null:
		return [Condition.Line.new(tr("HER_GIFT_" + String(gift.activity).to_upper()))]
	var lines: Array[Condition.Line] = []
	var food := item.find(ConsumableProperties) as ConsumableProperties
	if food.satiety > 0.0:
		lines.append(Condition.Line.new(tr("HER_FOOD_BIG" if food.satiety >= 22.0 else "HER_FOOD_SMALL")))
		if food.warmth > 0.0:
			lines.append(Condition.Line.new(tr("HER_FOOD_WARM")))
	else:
		lines.append(Condition.Line.new(tr("HER_FOOD_MEDICINE")))
	return lines


func _get_requests() -> Array[Entry]:
	var result: Array[Entry] = []
	for id in SisterActivity.get_all():
		var activity := SisterActivity.find(id)
		if activity.can_be_asked and (id != &"warm_up" or Home.find(self).get_stove().is_burning):
			result.append(Entry.new("ask_" + id, tr("ASK_" + String(id).to_upper()), func() -> void:
				var care := _care
				close()
				care.ask(id)))
	return result


func _turn_to(page: Page) -> void:
	_page = page
	_chosen = ""
	_scroll.scroll_vertical = 0
