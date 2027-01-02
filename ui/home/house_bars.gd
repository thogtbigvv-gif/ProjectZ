class_name HouseBars
extends VBoxContainer
## How well the house does what a house is for: keeps the warmth, holds, hides who lives in it, and
## lets a child sleep. All numbers are those the rules reckon with.

const ROW_PC := 4.0
const ROW_TOUCH := 6.0
## What fills the bars.
const WARM_HOURS := 6.0
const STRONGEST := 5.0
const EASIEST_TO_FIND := 1.4
## Electricity below this is soon gone.
const LOW := 0.2


class Row extends VBoxContainer:
	var mark := Mark.create(&"")
	var title := Label.new()
	var number := Label.new()
	var bar := StatBar.new()

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_theme_constant_override(&"separation", 1)
		var words := HBoxContainer.new()
		words.mouse_filter = Control.MOUSE_FILTER_IGNORE
		words.add_theme_constant_override(&"separation", 5)
		mark.factor = 0.9
		title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		title.modulate = UiStyle.DIM
		bar.calm_color = UiStyle.GROWTH
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		for part: Control in [mark, title, number]:
			words.add_child(part)
		add_child(words)
		add_child(bar)


var _rows: Dictionary[StringName, Row] = {}


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override(&"separation", 3)
	for id: Array in [[&"warmth", &"warmth"], [&"door", &"shield"], [&"hidden", &"eye"], [&"calm", &"rest"], [&"power", &"bolt"], [&"built", &"tool"], [&"books", &"book"]]:
		var row := Row.new()
		row.mark.icon = id[1]
		_rows[id[0]] = row
		add_child(row)


func show_home(home: Home, width: float) -> void:
	var hours := get_warm_hours(home)
	_show(&"warmth", hours / WARM_HOURS, write(&"warmth", hours), width)
	var door := home.get_front_door()
	var strength := (1.0 + home.get_value(&"door")) * door.health.current / door.health.maximum
	_show(&"door", strength / STRONGEST, write(&"door", strength - 1.0), width, Condition.Level.DANGER if door.is_broken else Condition.Level.WARN if strength < Door.DAMAGED_BELOW else Condition.Level.FINE)
	var exposure := home.get_exposure()
	_show(&"hidden", 1.0 - exposure / EASIEST_TO_FIND, write(&"hidden", exposure), width, Condition.Level.WARN if exposure > 1.0 else Condition.Level.FINE)
	var worry := home.get_worry()
	_show(&"calm", 0.5 - worry / Home.MOST_CALM * 0.5, write(&"calm", -worry), width, Condition.Level.WARN if worry >= WorkPanel.UNSAFE_FROM else Condition.Level.FINE)
	_rows[&"power"].visible = home.has(HomePower.ID)
	if _rows[&"power"].visible:
		var balance := home.power.get_gain() - home.power.get_use()
		_show(&"power", home.power.get_share(), "%d %%%s" % [roundi(home.power.get_share() * 100.0), " ▲" if balance > 0.05 else " ▼" if balance < -0.05 else ""], width,
				Condition.Level.DANGER if not home.power.is_on else Condition.Level.WARN if home.power.get_share() < LOW else Condition.Level.FINE)
	var built := 0
	var all := 0
	for upgrade in Home.get_upgrades():
		built += home.get_level(upgrade.id)
		all += upgrade.levels
	_show(&"built", built / float(all), "%d/%d" % [built, all], width)
	var deeds := (home.get_tree().get_first_node_in_group(&"player") as Player).deeds
	var read := 0
	var chapters := 0
	for id in Home.get_books():
		var book := ItemDatabase.get_item(id)
		read += deeds.get_chapters(book)
		chapters += (book.find(LessonProperties) as LessonProperties).chapters
	_show(&"books", read / float(chapters), "%d/%d" % [read, chapters], width)


## How long the rooms keep two thirds of their warmth without a fire. `more` is added to what the
## walls have now.
static func get_warm_hours(home: Home, more := 0.0) -> float:
	var climate := home.building.get_climate()
	return climate.holds_warmth_for * (climate.insulation + more) / 60.0


## The value of an effect as one reads it.
static func write(effect: StringName, value: float) -> String:
	match effect:
		&"warmth":
			return TranslationServer.translate("HOUSE_HOURS") % (value + 0.001)   # 4.25 is 4.3, however it was added up
		&"door", &"boards":
			return "×%.1f" % (1.0 + value)
		&"watch":
			return TranslationServer.translate("HOUSE_METRES") % roundi(value)
		&"kitchen":
			return "%+d %%" % roundi(100.0 / (1.0 - value) - 100.0) if value > 0.0 else "0 %"
		&"current", &"water":
			return TranslationServer.translate("HOUSE_YES" if value > 0.0 else "HOUSE_NO")
		&"barrel", &"space":
			return str(roundi(value))
		&"hidden", &"share", &"rooms", &"portions":
			return "%d %%" % roundi(value * 100.0)
		&"bedding":
			return "+%d°" % roundi(value)
		&"quality", &"sleep", &"healing", &"reading", &"upkeep":
			return "+%d %%" % roundi(value * 100.0) if value > 0.0 else "0 %"
	return "%+d" % roundi(value) if value != 0.0 else "0"


func _show(id: StringName, share: float, number: String, width: float, level := Condition.Level.FINE) -> void:
	var row := _rows[id]
	row.mark.row_height = row.title.get_line_height()
	row.title.text = tr("HOUSE_" + String(id).to_upper())
	row.number.text = number
	row.number.modulate = UiStyle.TEXT if level == Condition.Level.FINE else UiStyle.color_of(level)
	row.bar.custom_minimum_size = Vector2(width, ROW_TOUCH if UiStyle.is_touch else ROW_PC)
	row.bar.level = level
	row.bar.set_value(clampf(share, 0.0, 1.0), 1.0)
